// Administra cuentas, permisos y cambios de credenciales en transacciones auditadas.
using System.Security.Cryptography;
using System.Text.Json;
using Microsoft.AspNetCore.Identity;
using Npgsql;
using NpgsqlTypes;

internal sealed record OperatorAccount(Guid Id, string Email, bool IsActive, string[] Permissions);
internal sealed record TemporaryCredential(OperatorAccount Operator, string Password);
internal sealed record AccessEvent(DateTime OccurredAt, string Actor, string Action, string? Target,
    JsonElement? Before, JsonElement? After)
{
    public long Id { get; init; }
}

internal sealed partial class AccessStore
{
    private static readonly JsonSerializerOptions AuditJson = new(JsonSerializerDefaults.Web);

    public async Task<List<OperatorAccount>> ListOperatorsAsync()
    {
        await using var command = database.CreateCommand("""
            SELECT id, email, is_active, permissions FROM app_users
            WHERE role = 'operator' ORDER BY email
            """);
        await using var reader = await command.ExecuteReaderAsync();
        List<OperatorAccount> accounts = [];
        while (await reader.ReadAsync())
            accounts.Add(ReadOperator(reader));
        return accounts;
    }

    public async Task<TemporaryCredential?> CreateOperatorAsync(Account actor, string email)
    {
        var account = new OperatorAccount(Guid.NewGuid(), email, true, []);
        var password = GenerateTemporaryPassword();
        var hash = passwords.HashPassword(new Account(account.Id, email, "operator"), password);
        await using var connection = await database.OpenConnectionAsync();
        await using var transaction = await connection.BeginTransactionAsync();
        await using var command = new NpgsqlCommand("""
            INSERT INTO app_users (id, email, password_hash, role, temporary_password_until)
            VALUES (@id, @email, @hash, 'operator', now() + interval '24 hours')
            ON CONFLICT (email) DO NOTHING
            """, connection, transaction);
        command.Parameters.AddWithValue("id", account.Id);
        command.Parameters.AddWithValue("email", email);
        command.Parameters.AddWithValue("hash", hash);
        if (await command.ExecuteNonQueryAsync() == 0)
            return null;
        await RecordManagementAsync(connection, transaction, actor.Id, account.Id, "operator_created", null, account);
        await transaction.CommitAsync();
        return new TemporaryCredential(account, password);
    }

    public async Task<OperatorAccount?> UpdateOperatorAsync(Account actor, Guid id, bool active, string[] permissions)
    {
        await using var connection = await database.OpenConnectionAsync();
        await using var transaction = await connection.BeginTransactionAsync();
        var before = await LockOperatorAsync(connection, transaction, id);
        if (before is null)
            return null;

        if (before.IsActive == active && before.Permissions.SequenceEqual(permissions))
            return before;

        await using var command = new NpgsqlCommand("""
            UPDATE app_users SET is_active = @active, permissions = @permissions WHERE id = @id
            """, connection, transaction);
        command.Parameters.AddWithValue("active", active);
        command.Parameters.AddWithValue("permissions", permissions);
        command.Parameters.AddWithValue("id", id);
        await command.ExecuteNonQueryAsync();
        if (!active)
            await RemoveSessionsAsync(connection, transaction, id);

        var after = before with { IsActive = active, Permissions = permissions };
        await RecordManagementAsync(connection, transaction, actor.Id, id, "operator_updated", before, after);
        await transaction.CommitAsync();
        return after;
    }

    public async Task<TemporaryCredential?> ResetOperatorAsync(Account actor, Guid id)
    {
        await using var connection = await database.OpenConnectionAsync();
        await using var transaction = await connection.BeginTransactionAsync();
        var account = await LockOperatorAsync(connection, transaction, id);
        if (account is null)
            return null;

        var password = GenerateTemporaryPassword();
        var hash = passwords.HashPassword(new Account(id, account.Email, "operator"), password);
        await using var command = new NpgsqlCommand("""
            UPDATE app_users SET password_hash = @hash, failed_attempts = 0, locked_until = NULL,
                temporary_password_until = now() + interval '24 hours'
            WHERE id = @id
            """, connection, transaction);
        command.Parameters.AddWithValue("id", id);
        command.Parameters.AddWithValue("hash", hash);
        await command.ExecuteNonQueryAsync();
        await RemoveSessionsAsync(connection, transaction, id);
        await RecordManagementAsync(connection, transaction, actor.Id, id, "operator_password_reset", null, null);
        await transaction.CommitAsync();
        return new TemporaryCredential(account, password);
    }

    public async Task<bool> ChangePasswordAsync(Account account, string token, string current, string replacement)
    {
        await using var connection = await database.OpenConnectionAsync();
        await using var transaction = await connection.BeginTransactionAsync();
        await using var lookup = new NpgsqlCommand("""
            SELECT password_hash FROM app_users WHERE id = @id AND is_active
                AND (temporary_password_until IS NULL OR temporary_password_until > now())
            FOR UPDATE
            """, connection, transaction);
        lookup.Parameters.AddWithValue("id", account.Id);
        var hash = await lookup.ExecuteScalarAsync() as string;
        if (hash is null || passwords.VerifyHashedPassword(account, hash, current) == PasswordVerificationResult.Failed)
            return false;

        await using var checkSession = new NpgsqlCommand("""
            SELECT EXISTS (
                SELECT 1 FROM app_sessions WHERE user_id = @id AND token_hash = @token_hash
                    AND created_at > now() - interval '12 hours'
                    AND last_seen_at > now() - interval '30 minutes')
            """, connection, transaction);
        checkSession.Parameters.AddWithValue("id", account.Id);
        checkSession.Parameters.AddWithValue("token_hash", HashToken(token));
        if (await checkSession.ExecuteScalarAsync() is not true)
            return false;

        await using var update = new NpgsqlCommand("""
            UPDATE app_users SET password_hash = @hash, temporary_password_until = NULL,
                failed_attempts = 0, locked_until = NULL
            WHERE id = @id
            """, connection, transaction);
        update.Parameters.AddWithValue("id", account.Id);
        update.Parameters.AddWithValue("hash", passwords.HashPassword(account, replacement));
        await update.ExecuteNonQueryAsync();
        await RemoveSessionsAsync(connection, transaction, account.Id);
        await RecordAsync(connection, transaction, account.Id, "password_changed");
        await transaction.CommitAsync();
        return true;
    }

    public async Task<List<AccessEvent>> ListAccessEventsAsync(long? beforeId)
    {
        await using var command = database.CreateCommand("""
            SELECT event.id, event.occurred_at, actor.email, event.action,
                target.email, event.before_value, event.after_value
            FROM access_events AS event
            JOIN app_users AS actor ON actor.id = event.user_id
            LEFT JOIN app_users AS target ON target.id = event.target_user_id
            WHERE @before_id IS NULL OR event.id < @before_id
            ORDER BY event.id DESC LIMIT 50
            """);
        command.Parameters.AddWithValue("before_id", NpgsqlDbType.Bigint, (object?)beforeId ?? DBNull.Value);
        await using var reader = await command.ExecuteReaderAsync();
        List<AccessEvent> events = [];
        while (await reader.ReadAsync())
        {
            events.Add(new AccessEvent(reader.GetDateTime(1), reader.GetString(2), reader.GetString(3),
                reader.IsDBNull(4) ? null : reader.GetString(4), ReadJson(reader, 5), ReadJson(reader, 6))
                { Id = reader.GetInt64(0) });
        }
        return events;
    }

    private static JsonElement? ReadJson(NpgsqlDataReader reader, int column) =>
        reader.IsDBNull(column) ? null : JsonSerializer.Deserialize<JsonElement>(reader.GetString(column));

    private static OperatorAccount ReadOperator(NpgsqlDataReader reader) =>
        new(reader.GetGuid(0), reader.GetString(1), reader.GetBoolean(2), reader.GetFieldValue<string[]>(3));

    private static async Task<OperatorAccount?> LockOperatorAsync(NpgsqlConnection connection,
        NpgsqlTransaction transaction, Guid id)
    {
        await using var command = new NpgsqlCommand("""
            SELECT id, email, is_active, permissions FROM app_users WHERE id = @id AND role = 'operator' FOR UPDATE
            """, connection, transaction);
        command.Parameters.AddWithValue("id", id);
        await using var reader = await command.ExecuteReaderAsync();
        return await reader.ReadAsync() ? ReadOperator(reader) : null;
    }

    private static async Task RemoveSessionsAsync(NpgsqlConnection connection, NpgsqlTransaction transaction, Guid id)
    {
        await using var command = new NpgsqlCommand("DELETE FROM app_sessions WHERE user_id = @id", connection, transaction);
        command.Parameters.AddWithValue("id", id);
        await command.ExecuteNonQueryAsync();
    }

    private static async Task RecordManagementAsync(NpgsqlConnection connection, NpgsqlTransaction transaction,
        Guid actor, Guid target, string action, OperatorAccount? before, OperatorAccount? after)
    {
        await using var command = new NpgsqlCommand("""
            INSERT INTO access_events (user_id, target_user_id, action, before_value, after_value)
            VALUES (@actor, @target, @action, @before_value, @after_value)
            """, connection, transaction);
        command.Parameters.AddWithValue("actor", actor);
        command.Parameters.AddWithValue("target", target);
        command.Parameters.AddWithValue("action", action);
        command.Parameters.AddWithValue("before_value", NpgsqlDbType.Jsonb,
            before is null ? DBNull.Value : JsonSerializer.Serialize(before, AuditJson));
        command.Parameters.AddWithValue("after_value", NpgsqlDbType.Jsonb,
            after is null ? DBNull.Value : JsonSerializer.Serialize(after, AuditJson));
        await command.ExecuteNonQueryAsync();
    }

    private static string GenerateTemporaryPassword() =>
        "Aa!" + Convert.ToHexString(RandomNumberGenerator.GetBytes(8));
}
