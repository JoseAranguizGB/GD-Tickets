// Mantiene la ficha operativa, los catálogos y sus cambios auditados.
using System.Text.Json;
using Npgsql;
using NpgsqlTypes;

internal sealed record CatalogEntry(Guid Id, string Kind, string Name, bool Active, string Detail,
    string Category, int? ContactMinutes, int? DiagnosisMinutes, int? SolutionMinutes, int? SlaDays,
    string Surname, string Rut, string? Email, Guid? AreaId);
internal sealed record Assignee(Guid Id, string Email, bool Active, bool Assignable);
internal sealed record TicketOperations(int Revision, string Title, string Requirements, string Notes, string Status,
    Guid? PortfolioId, Guid? QueueId, Guid? AssigneeId, DateTime? ContactedAt, DateTime? StartedAt, Guid? StatusId,
    DateTime? SolvedAt, DateTime? BreakStart, DateTime? BreakEnd, string? BreakNote);
internal sealed record RelatedTicket(Guid Id, string Subject, long AnnualNumber, DateTime ReceivedAt);
internal sealed record OperationalDetail(TicketOperations Fields, string? Area, List<RelatedTicket> Related);
internal sealed record OperationAudit(DateTime Date, string Actor, string Action, JsonElement? Before, JsonElement? After);

internal sealed class OperationsStore(NpgsqlDataSource database)
{
    private const string CatalogColumns = """
        id, kind, name, active, detail, category, contact_minutes, diagnosis_minutes, solution_minutes, sla_days,
        surname, rut, email, area_id
        """;
    private const string OpsFields = """
        revision, COALESCE(title, subject), COALESCE(requirements, body_text), notes, status,
        portfolio_id, queue_id, assignee_id, contacted_at, started_at, status_id, solved_at, break_start, break_end, break_note
        """;
    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web);

    public async Task<List<CatalogEntry>> CatalogAsync(string? kind, bool includeInactive, bool includePrivate)
    {
        await using var command = database.CreateCommand(
            $"SELECT {CatalogColumns} FROM ticket_catalog WHERE (@kind IS NULL OR kind = @kind) " +
            "AND (@inactive OR active) AND (@private OR kind <> 'collaborator') ORDER BY name, id");
        Add(command, "kind", NpgsqlDbType.Text, kind);
        command.Parameters.AddWithValue("inactive", includeInactive);
        command.Parameters.AddWithValue("private", includePrivate);
        await using var reader = await command.ExecuteReaderAsync();
        List<CatalogEntry> entries = [];
        while (await reader.ReadAsync())
            entries.Add(ReadCatalog(reader));
        return entries;
    }

    public async Task<List<Assignee>> AssigneesAsync()
    {
        await using var command = database.CreateCommand("SELECT id, email, is_active, can_be_assigned FROM app_users ORDER BY email");
        await using var reader = await command.ExecuteReaderAsync();
        List<Assignee> entries = [];
        while (await reader.ReadAsync())
            entries.Add(new Assignee(reader.GetGuid(0), reader.GetString(1), reader.GetBoolean(2), reader.GetBoolean(3)));
        return entries;
    }

    public async Task<int> SetAssignableAsync(Guid id, bool assignable, Guid actor)
    {
        await using var connection = await database.OpenConnectionAsync();
        await using var transaction = await connection.BeginTransactionAsync();
        await using var lookup = new NpgsqlCommand("SELECT can_be_assigned FROM app_users WHERE id=@id FOR UPDATE",
            connection, transaction);
        lookup.Parameters.AddWithValue("id", id);
        if (await lookup.ExecuteScalarAsync() is not bool before)
            return 404;
        if (before == assignable)
            return 204;
        await using var update = new NpgsqlCommand("UPDATE app_users SET can_be_assigned=@assignable WHERE id=@id",
            connection, transaction);
        update.Parameters.AddWithValue("id", id);
        update.Parameters.AddWithValue("assignable", assignable);
        await update.ExecuteNonQueryAsync();
        await AuditAsync(connection, transaction, actor, "assignee", id, "update",
            new { assignable = before }, new { assignable });
        await transaction.CommitAsync();
        return 204;
    }

    public async Task<int> SaveCatalogAsync(CatalogEntry entry, Guid actor, bool create)
    {
        await using var connection = await database.OpenConnectionAsync();
        await using var transaction = await connection.BeginTransactionAsync();
        CatalogEntry? before = null;
        if (!create)
        {
            await using var find = new NpgsqlCommand(
                $"SELECT {CatalogColumns} FROM ticket_catalog WHERE id = @id AND kind = @kind FOR UPDATE",
                connection, transaction);
            find.Parameters.AddWithValue("id", entry.Id);
            find.Parameters.AddWithValue("kind", entry.Kind);
            await using var reader = await find.ExecuteReaderAsync();
            if (!await reader.ReadAsync())
                return 404;
            before = ReadCatalog(reader);
        }
        if (entry.AreaId.HasValue && entry.AreaId != before?.AreaId &&
            !await ActiveCatalogAsync(connection, transaction, entry.AreaId, "area"))
            return 400;

        await using var write = new NpgsqlCommand(create ? """
            INSERT INTO ticket_catalog (id, kind, name, active, detail, category, contact_minutes, diagnosis_minutes,
                solution_minutes, sla_days, surname, rut, email, area_id)
            VALUES (@id,@kind,@name,@active,@detail,@category,@contact,@diagnosis,@solution,@days,@surname,@rut,@email,@area)
            """ : """
            UPDATE ticket_catalog SET name=@name, active=@active, detail=@detail, category=@category,
                contact_minutes=@contact, diagnosis_minutes=@diagnosis, solution_minutes=@solution, sla_days=@days,
                surname=@surname, rut=@rut, email=@email, area_id=@area WHERE id=@id
            """, connection, transaction);
        write.Parameters.AddWithValue("id", entry.Id);
        if (create)
            write.Parameters.AddWithValue("kind", entry.Kind);
        write.Parameters.AddWithValue("name", entry.Name);
        write.Parameters.AddWithValue("active", entry.Active);
        write.Parameters.AddWithValue("detail", entry.Detail);
        write.Parameters.AddWithValue("category", entry.Category);
        Add(write, "contact", NpgsqlDbType.Integer, entry.ContactMinutes);
        Add(write, "diagnosis", NpgsqlDbType.Integer, entry.DiagnosisMinutes);
        Add(write, "solution", NpgsqlDbType.Integer, entry.SolutionMinutes);
        Add(write, "days", NpgsqlDbType.Integer, entry.SlaDays);
        write.Parameters.AddWithValue("surname", entry.Surname);
        write.Parameters.AddWithValue("rut", entry.Rut);
        Add(write, "email", NpgsqlDbType.Text, entry.Email);
        Add(write, "area", NpgsqlDbType.Uuid, entry.AreaId);
        try
        {
            await write.ExecuteNonQueryAsync();
        }
        catch (PostgresException error) when (error.SqlState == PostgresErrorCodes.UniqueViolation)
        {
            return 409;
        }

        // El RUT queda en la ficha del colaborador y se omite de las copias de auditoría.
        await AuditAsync(connection, transaction, actor, "catalog", entry.Id, create ? "create" : "update",
            before is null ? null : before with { Rut = "" }, entry with { Rut = "" });
        await transaction.CommitAsync();
        return create ? 201 : 200;
    }

    public async Task<OperationalDetail?> DetailAsync(Guid id)
    {
        await using var command = database.CreateCommand($"""
            SELECT {OpsFields}, (
                SELECT area.name FROM ticket_catalog AS person
                JOIN ticket_catalog AS area ON area.id=person.area_id
                WHERE person.kind='collaborator' AND person.active AND lower(person.email)=lower(gmail_tickets.sender_email)
            )
            FROM gmail_tickets WHERE id=@id;
            SELECT other.id, COALESCE(other.title,other.subject), numbering.annual_number, other.received_at
            FROM ticket_links AS link
            JOIN gmail_tickets AS other ON other.id=CASE WHEN link.ticket_a=@id THEN link.ticket_b ELSE link.ticket_a END
            JOIN ticket_numbering AS numbering ON numbering.id=other.id
            WHERE link.ticket_a=@id OR link.ticket_b=@id ORDER BY other.received_at,other.id
            """);
        command.Parameters.AddWithValue("id", id);
        await using var reader = await command.ExecuteReaderAsync();
        if (!await reader.ReadAsync())
            return null;
        var detail = new OperationalDetail(ReadFields(reader), reader.IsDBNull(15) ? null : reader.GetString(15), []);
        await reader.NextResultAsync();
        while (await reader.ReadAsync())
            detail.Related.Add(new RelatedTicket(reader.GetGuid(0), reader.GetString(1), reader.GetInt64(2), reader.GetDateTime(3)));
        return detail;
    }

    public async Task<int> SaveTicketAsync(Guid id, TicketOperations requested, Account actor)
    {
        await using var connection = await database.OpenConnectionAsync();
        await using var transaction = await connection.BeginTransactionAsync();
        await using var find = new NpgsqlCommand(
            $"SELECT {OpsFields}, received_at FROM gmail_tickets WHERE id=@id FOR UPDATE", connection, transaction);
        find.Parameters.AddWithValue("id", id);
        await using var reader = await find.ExecuteReaderAsync();
        if (!await reader.ReadAsync())
            return 404;
        var before = ReadFields(reader);
        var received = reader.GetDateTime(15);
        await reader.DisposeAsync();
        if (before.Revision != requested.Revision)
            return 409;

        if (requested.Status != before.Status)
            return 400;
        var after = requested with
        {

            ContactedAt = requested.ContactedAt?.ToUniversalTime(),
            StartedAt = requested.StartedAt?.ToUniversalTime(),
            SolvedAt = requested.SolvedAt?.ToUniversalTime(),
            BreakStart = requested.BreakStart?.ToUniversalTime(),
            BreakEnd = requested.BreakEnd?.ToUniversalTime(),
            BreakNote = requested.BreakNote ?? ""
        };
        if ((after with { ContactedAt = before.ContactedAt, StartedAt = before.StartedAt, SolvedAt = before.SolvedAt }) != before &&
            !TicketPermissions.Can(actor, "tickets.edit"))
            return 403;
        if ((after.ContactedAt != before.ContactedAt && !TicketPermissions.Can(actor, "tickets.edit_contact_time")) ||
            (after.StartedAt != before.StartedAt && !TicketPermissions.Can(actor, "tickets.edit_diagnosis_time")) ||
            (after.SolvedAt != before.SolvedAt && !TicketPermissions.Can(actor, "tickets.edit_solution_time")))
            return 403;
        if (after.ContactedAt < received || after.StartedAt < received || after.SolvedAt < received ||
            after.StartedAt < after.ContactedAt || after.SolvedAt < after.ContactedAt || after.SolvedAt < after.StartedAt ||
            (after.BreakStart.HasValue != after.BreakEnd.HasValue) ||
            after.BreakStart < received || after.BreakEnd <= after.BreakStart)
            return 400;
        await using (var closure = new NpgsqlCommand("SELECT closed_at FROM ticket_closures WHERE ticket_id=@id",
            connection, transaction))
        {
            closure.Parameters.AddWithValue("id", id);
            if (await closure.ExecuteScalarAsync() is DateTime closedAt &&
                (after.ContactedAt > closedAt || after.StartedAt > closedAt || after.SolvedAt > closedAt ||
                 after.BreakEnd > closedAt || after.PortfolioId != before.PortfolioId || after.StatusId != before.StatusId))
                return 400;
        }
        if (after.StatusId != before.StatusId &&
            !await ActiveCatalogAsync(connection, transaction, after.StatusId, "status"))
            return 400;
        if (after.PortfolioId != before.PortfolioId &&
            !await ActiveCatalogAsync(connection, transaction, after.PortfolioId, "service") ||
            after.QueueId != before.QueueId &&
            !await ActiveCatalogAsync(connection, transaction, after.QueueId, "queue"))
            return 400;
        if (after.AssigneeId.HasValue && after.AssigneeId != before.AssigneeId)
        {
            await using var assignee = new NpgsqlCommand(
                "SELECT id FROM app_users WHERE id=@id AND is_active AND can_be_assigned FOR SHARE", connection, transaction);
            assignee.Parameters.AddWithValue("id", after.AssigneeId.Value);
            if (await assignee.ExecuteScalarAsync() is null)
                return 400;
        }
        if (after == before)
            return 204;

        await using var update = new NpgsqlCommand("""
            UPDATE gmail_tickets SET title=@title, requirements=@requirements, notes=@notes, status=@status,
                portfolio_id=@portfolio,queue_id=@queue,assignee_id=@assignee,
                contacted_at=@contacted,started_at=@started,status_id=@status_id,solved_at=@solved,
                break_start=@break_start,break_end=@break_end,break_note=@break_note,revision=revision+1 WHERE id=@id
            """, connection, transaction);
        update.Parameters.AddWithValue("id", id);
        update.Parameters.AddWithValue("title", after.Title);
        update.Parameters.AddWithValue("requirements", after.Requirements);
        update.Parameters.AddWithValue("notes", after.Notes);
        update.Parameters.AddWithValue("status", after.Status);
        Add(update, "portfolio", NpgsqlDbType.Uuid, after.PortfolioId);
        Add(update, "queue", NpgsqlDbType.Uuid, after.QueueId);
        Add(update, "assignee", NpgsqlDbType.Uuid, after.AssigneeId);
        Add(update, "status_id", NpgsqlDbType.Uuid, after.StatusId);
        Add(update, "contacted", NpgsqlDbType.TimestampTz, after.ContactedAt);
        Add(update, "started", NpgsqlDbType.TimestampTz, after.StartedAt);
        Add(update, "solved", NpgsqlDbType.TimestampTz, after.SolvedAt);
        Add(update, "break_start", NpgsqlDbType.TimestampTz, after.BreakStart);
        Add(update, "break_end", NpgsqlDbType.TimestampTz, after.BreakEnd);
        update.Parameters.AddWithValue("break_note", after.BreakNote!);
        await update.ExecuteNonQueryAsync();
        await AuditAsync(connection, transaction, actor.Id, "ticket", id, "update", before,
            after with { Revision = before.Revision + 1 });
        await transaction.CommitAsync();
        return 204;
    }

    public async Task<int> LinkAsync(Guid id, Guid other, bool add, Guid actor)
    {
        if (id == other)
            return 400;
        await using var connection = await database.OpenConnectionAsync();
        await using var transaction = await connection.BeginTransactionAsync();
        await using var command = new NpgsqlCommand(add ? """
            INSERT INTO ticket_links (ticket_a,ticket_b)
            VALUES (least(@id,@other),greatest(@id,@other)) ON CONFLICT DO NOTHING
            """ : """
            DELETE FROM ticket_links WHERE ticket_a=least(@id,@other) AND ticket_b=greatest(@id,@other)
            """, connection, transaction);
        command.Parameters.AddWithValue("id", id);
        command.Parameters.AddWithValue("other", other);
        int changed;
        try
        {
            changed = await command.ExecuteNonQueryAsync();
        }
        catch (PostgresException error) when (error.SqlState == PostgresErrorCodes.ForeignKeyViolation)
        {
            return 404;
        }
        if (changed > 0)
        {
            await AuditAsync(connection, transaction, actor, "ticket", id, add ? "link" : "unlink",
                add ? null : new { related = other }, add ? new { related = other } : null);
            await AuditAsync(connection, transaction, actor, "ticket", other, add ? "link" : "unlink",
                add ? null : new { related = id }, add ? new { related = id } : null);
        }
        await transaction.CommitAsync();
        return 204;
    }

    public async Task<List<OperationAudit>> AuditListAsync(string entity, Guid id)
    {
        await using var command = database.CreateCommand("""
            SELECT audit.occurred_at, actor.email, audit.action, audit.before_value, audit.after_value
            FROM ticket_operations_audit AS audit JOIN app_users AS actor ON actor.id=audit.actor_id
            WHERE entity=@entity AND entity_id=@id ORDER BY audit.id DESC LIMIT 50
            """);
        command.Parameters.AddWithValue("entity", entity);
        command.Parameters.AddWithValue("id", id);
        await using var reader = await command.ExecuteReaderAsync();
        List<OperationAudit> entries = [];
        while (await reader.ReadAsync())
            entries.Add(new OperationAudit(reader.GetDateTime(0), reader.GetString(1), reader.GetString(2),
                ReadJson(reader, 3), ReadJson(reader, 4)));
        return entries;
    }

    private static async Task<bool> ActiveCatalogAsync(NpgsqlConnection connection, NpgsqlTransaction transaction,
        Guid? id, string kind)
    {
        if (id is null)
            return true;
        await using var command = new NpgsqlCommand(
            "SELECT id FROM ticket_catalog WHERE id=@id AND kind=@kind AND active FOR SHARE", connection, transaction);
        command.Parameters.AddWithValue("id", id.Value);
        command.Parameters.AddWithValue("kind", kind);
        return await command.ExecuteScalarAsync() is not null;
    }

    internal static async Task AuditAsync(NpgsqlConnection connection, NpgsqlTransaction transaction, Guid actor,
        string entity, Guid id, string action, object? before, object? after)
    {
        await using var command = new NpgsqlCommand("""
            INSERT INTO ticket_operations_audit(actor_id,entity,entity_id,action,before_value,after_value)
            VALUES (@actor,@entity,@id,@action,@before,@after)
            """, connection, transaction);
        command.Parameters.AddWithValue("actor", actor);
        command.Parameters.AddWithValue("entity", entity);
        command.Parameters.AddWithValue("id", id);
        command.Parameters.AddWithValue("action", action);
        Add(command, "before", NpgsqlDbType.Jsonb, before is null ? null : JsonSerializer.Serialize(before, Json));
        Add(command, "after", NpgsqlDbType.Jsonb, after is null ? null : JsonSerializer.Serialize(after, Json));
        await command.ExecuteNonQueryAsync();
    }

    private static void Add(NpgsqlCommand command, string name, NpgsqlDbType type, object? value) =>
        command.Parameters.AddWithValue(name, type, value ?? DBNull.Value);
    private static T? NullableValue<T>(NpgsqlDataReader reader, int index) where T : struct =>
        reader.IsDBNull(index) ? null : reader.GetFieldValue<T>(index);
    private static JsonElement? ReadJson(NpgsqlDataReader reader, int index) =>
        reader.IsDBNull(index) ? null : JsonSerializer.Deserialize<JsonElement>(reader.GetString(index));
    private static TicketOperations ReadFields(NpgsqlDataReader r) =>
        new(r.GetInt32(0), r.GetString(1), r.GetString(2), r.GetString(3), r.GetString(4),
            NullableValue<Guid>(r, 5), NullableValue<Guid>(r, 6), NullableValue<Guid>(r, 7),
            NullableValue<DateTime>(r, 8), NullableValue<DateTime>(r, 9), NullableValue<Guid>(r, 10),
            NullableValue<DateTime>(r, 11), NullableValue<DateTime>(r, 12), NullableValue<DateTime>(r, 13), r.GetString(14));
    private static CatalogEntry ReadCatalog(NpgsqlDataReader r) =>
        new(r.GetGuid(0), r.GetString(1), r.GetString(2), r.GetBoolean(3), r.GetString(4), r.GetString(5),
            NullableValue<int>(r, 6), NullableValue<int>(r, 7), NullableValue<int>(r, 8), NullableValue<int>(r, 9),
            r.GetString(10), r.GetString(11), r.IsDBNull(12) ? null : r.GetString(12), NullableValue<Guid>(r, 13));
}
