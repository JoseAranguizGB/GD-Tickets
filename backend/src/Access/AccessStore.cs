// Persiste las cuentas, las sesiones y los eventos de acceso en PostgreSQL.
using System.Security.Cryptography;
using System.Text;
using Microsoft.AspNetCore.Identity;
using Npgsql;

internal sealed record Account(Guid Id, string Email, string Role, bool MustChangePassword = false, string[]? Permissions = null);
internal sealed record SignedIn(Account Account, string Token);

internal sealed partial class AccessStore(NpgsqlDataSource database)
{
    private readonly PasswordHasher<Account> passwords = new();
    private readonly string dummyHash = new PasswordHasher<Account>()
        .HashPassword(new Account(Guid.Empty, "", ""), Guid.NewGuid().ToString());

    public async Task<string> GetDatabaseNameAsync()
    {
        await using var connection = await database.OpenConnectionAsync();
        return connection.Database;
    }

    public async Task<bool> BootstrapAsync(string email, string password)
    {
        var account = new Account(Guid.NewGuid(), email, "admin");
        var hash = passwords.HashPassword(account, password);
        await using var connection = await database.OpenConnectionAsync();
        await using var transaction = await connection.BeginTransactionAsync();
        await using var claim = new NpgsqlCommand("""
            INSERT INTO admin_bootstrap (singleton) VALUES (true)
            ON CONFLICT DO NOTHING
            """, connection, transaction);
        if (await claim.ExecuteNonQueryAsync() == 0)
            return false;

        await using var insert = new NpgsqlCommand("""
            INSERT INTO app_users (id, email, password_hash, role)
            VALUES (@id, @email, @hash, 'admin')
            """, connection, transaction);
        insert.Parameters.AddWithValue("id", account.Id);
        insert.Parameters.AddWithValue("email", email);
        insert.Parameters.AddWithValue("hash", hash);
        await insert.ExecuteNonQueryAsync();
        await RecordAsync(connection, transaction, account.Id, "admin_bootstrapped");
        await transaction.CommitAsync();
        return true;
    }

    public async Task<SignedIn?> SignInAsync(string email, string password)
    {
        await using var connection = await database.OpenConnectionAsync();
        await using var transaction = await connection.BeginTransactionAsync();
        await using var lookup = new NpgsqlCommand("""
            SELECT id, email, role, password_hash, is_active,
                   locked_until > now() AS is_locked,
                   CASE WHEN locked_until <= now() THEN 0 ELSE failed_attempts END, temporary_password_until IS NOT NULL, temporary_password_until <= now(), permissions
            FROM app_users WHERE email = @email FOR UPDATE
            """, connection, transaction);
        lookup.Parameters.AddWithValue("email", email);
        await using var reader = await lookup.ExecuteReaderAsync();
        if (!await reader.ReadAsync())
        {
            passwords.VerifyHashedPassword(new Account(Guid.Empty, "", ""), dummyHash, password);
            return null;
        }

        var account = new Account(reader.GetGuid(0), reader.GetString(1), reader.GetString(2), reader.GetBoolean(7), reader.GetFieldValue<string[]>(9));
        var hash = reader.GetString(3);
        var active = reader.GetBoolean(4);
        var locked = !reader.IsDBNull(5) && reader.GetBoolean(5);
        var attempts = reader.GetInt32(6);
        var temporaryPasswordExpired = !reader.IsDBNull(8) && reader.GetBoolean(8);
        await reader.DisposeAsync();

        var verified = passwords.VerifyHashedPassword(account, hash, password);
        if (!active || locked || temporaryPasswordExpired)
            return null;

        if (verified == PasswordVerificationResult.Failed)
        {
            await using var failure = new NpgsqlCommand("""
                UPDATE app_users
                SET failed_attempts = @attempts,
                    locked_until = CASE WHEN @attempts >= 5 THEN now() + interval '15 minutes' END
                WHERE id = @id
                """, connection, transaction);
            failure.Parameters.AddWithValue("attempts", attempts + 1);
            failure.Parameters.AddWithValue("id", account.Id);
            await failure.ExecuteNonQueryAsync();
            await RecordAsync(connection, transaction, account.Id, attempts + 1 >= 5 ? "access_locked" : "login_failed");
            await transaction.CommitAsync();
            return null;
        }

        var token = Convert.ToHexString(RandomNumberGenerator.GetBytes(32));
        await using var success = new NpgsqlCommand("""
            UPDATE app_users SET failed_attempts = 0, locked_until = NULL, password_hash = @hash
            WHERE id = @id;
            INSERT INTO app_sessions (token_hash, user_id) VALUES (@token_hash, @id)
            """, connection, transaction);
        success.Parameters.AddWithValue("id", account.Id);
        success.Parameters.AddWithValue("hash", verified == PasswordVerificationResult.SuccessRehashNeeded
            ? passwords.HashPassword(account, password) : hash);
        success.Parameters.AddWithValue("token_hash", HashToken(token));
        await success.ExecuteNonQueryAsync();
        await RecordAsync(connection, transaction, account.Id, "login_succeeded");
        await transaction.CommitAsync();
        return new SignedIn(account, token);
    }

    public async Task<Account?> ReadSessionAsync(string token)
    {
        await using var command = database.CreateCommand("""
            UPDATE app_sessions AS session SET last_seen_at = now()
            FROM app_users AS account
            WHERE session.token_hash = @token_hash AND session.user_id = account.id
              AND account.is_active AND session.created_at > now() - interval '12 hours'
              AND session.last_seen_at > now() - interval '30 minutes'
                          AND (account.temporary_password_until IS NULL OR account.temporary_password_until > now())
            RETURNING account.id, account.email, account.role, account.temporary_password_until IS NOT NULL,
                account.permissions
            """);
        command.Parameters.AddWithValue("token_hash", HashToken(token));
        await using var reader = await command.ExecuteReaderAsync();
        if (!await reader.ReadAsync())
            return null;
        return new Account(reader.GetGuid(0), reader.GetString(1), reader.GetString(2), reader.GetBoolean(3), reader.GetFieldValue<string[]>(4));
    }

    public async Task SignOutAsync(string token)
    {
        await using var command = database.CreateCommand("""
            WITH removed AS (
                DELETE FROM app_sessions WHERE token_hash = @token_hash RETURNING user_id
            )
            INSERT INTO access_events (user_id, action) SELECT user_id, 'logout' FROM removed
            """);
        command.Parameters.AddWithValue("token_hash", HashToken(token));
        await command.ExecuteNonQueryAsync();
    }

    private static async Task RecordAsync(NpgsqlConnection connection, NpgsqlTransaction transaction,
        Guid userId, string action)
    {
        await using var command = new NpgsqlCommand("""
            INSERT INTO access_events (user_id, action) VALUES (@user_id, @action)
            """, connection, transaction);
        command.Parameters.AddWithValue("user_id", userId);
        command.Parameters.AddWithValue("action", action);
        await command.ExecuteNonQueryAsync();
    }

    private static string HashToken(string token) =>
        Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(token)));
}
