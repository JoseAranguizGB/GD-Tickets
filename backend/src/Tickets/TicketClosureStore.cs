// Cierra tickets y recalcula correcciones sin cambiar el calendario ni el objetivo históricos.
using System.Text.Json;
using Npgsql;
using NpgsqlTypes;

internal sealed record TicketClosure(DateTime ClosedAt, DateTime ConfirmedAt, string ServiceName,
    int TargetMinutes, decimal ElapsedSeconds, bool MetSla);
internal sealed record CloseTicketInput(int? Revision, DateTimeOffset? ClosedAt);

internal sealed class TicketClosureStore(NpgsqlDataSource database, WorkCalendar calendar)
{
    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web);

    public async Task<TicketClosure?> ReadAsync(Guid id)
    {
        await using var query = database.CreateCommand("""
            SELECT closed_at, confirmed_at, service_name, target_minutes, elapsed_seconds, met_sla
            FROM ticket_closures WHERE ticket_id=@id
            """);
        query.Parameters.AddWithValue("id", id);
        await using var reader = await query.ExecuteReaderAsync();
        return await reader.ReadAsync() ? ReadClosure(reader) : null;
    }

    public async Task<(int Status, string? Reason)> SaveAsync(Guid id, CloseTicketInput input, Account actor)
    {
        if (input.Revision is not { } revision || revision < 0 || input.ClosedAt is not { } closed ||
            closed.Year is < 1900 or > 2200 || closed > DateTimeOffset.UtcNow)
            return (400, "invalid_close");
        await using var connection = await database.OpenConnectionAsync();
        await using var transaction = await connection.BeginTransactionAsync();
        await using var select = new NpgsqlCommand("""
            SELECT ticket.revision,ticket.received_at,ticket.portfolio_id,
                greatest(ticket.contacted_at,ticket.started_at,ticket.solved_at,ticket.break_end)
            FROM gmail_tickets AS ticket WHERE ticket.id=@id FOR UPDATE
            """, connection, transaction);
        select.Parameters.AddWithValue("id", id);
        await using var reader = await select.ExecuteReaderAsync();
        if (!await reader.ReadAsync())
            return (404, null);
        var currentRevision = reader.GetInt32(0);
        var received = reader.GetDateTime(1);
        var serviceId = reader.IsDBNull(2) ? (Guid?)null : reader.GetGuid(2);
        var latestRecorded = reader.IsDBNull(3) ? received : reader.GetDateTime(3);
        await reader.DisposeAsync();

        TicketClosure? before = null;
        string? snapshot = null;
        await using (var findClosure = new NpgsqlCommand("""
            SELECT closed_at, confirmed_at, service_name, target_minutes, elapsed_seconds, met_sla, calendar_snapshot
            FROM ticket_closures WHERE ticket_id=@id
            """, connection, transaction))
        {
            findClosure.Parameters.AddWithValue("id", id);
            await using var saved = await findClosure.ExecuteReaderAsync();
            if (await saved.ReadAsync())
            {
                before = ReadClosure(saved);
                snapshot = saved.GetString(6);
            }
        }

        if (!TicketPermissions.Can(actor, before is null ? "tickets.close" : "tickets.edit_close_time"))
            return (403, null);
        if (currentRevision != revision)
            return (409, "stale_ticket");
        if (closed < received || closed < latestRecorded || closed - received > TimeSpan.FromDays(3660))
            return (400, "invalid_close");
        if (before?.ClosedAt == closed.UtcDateTime)
            return (204, null);

        List<CalendarRule> rules;
        string serviceName;
        int target;
        if (before is null)
        {
            if (serviceId is null)
                return (422, "missing_service");
            await using var service = new NpgsqlCommand("""
                SELECT name, solution_minutes FROM ticket_catalog WHERE id=@id AND kind='service' FOR SHARE
                """, connection, transaction);
            service.Parameters.AddWithValue("id", serviceId.Value);
            await using var serviceReader = await service.ExecuteReaderAsync();
            if (!await serviceReader.ReadAsync() || serviceReader.IsDBNull(1))
                return (422, "missing_service");
            serviceName = serviceReader.GetString(0);
            target = serviceReader.GetInt32(1);
            await serviceReader.DisposeAsync();
            rules = await calendar.ReadRulesAsync();
            if (!rules.Any(rule => rule.Active && !rule.Closed))
                return (422, "missing_calendar");
            snapshot = JsonSerializer.Serialize(rules, Json);
        }
        else
        {
            serviceName = before.ServiceName;
            target = before.TargetMinutes;
            rules = JsonSerializer.Deserialize<List<CalendarRule>>(snapshot!, Json)!;
        }

        var elapsed = (decimal)WorkCalendar.Elapsed(received, closed, rules).Ticks / TimeSpan.TicksPerSecond;
        var met = elapsed <= (decimal)target * 60;
        await using var write = new NpgsqlCommand(before is null ? """
            INSERT INTO ticket_closures(ticket_id,closed_at,confirmed_by,service_id,service_name,target_minutes,
                elapsed_seconds,met_sla,calendar_snapshot)
            VALUES(@id,@closed,@actor,@service,@name,@target,@elapsed,@met,@snapshot)
            RETURNING confirmed_at
            """ : """
            UPDATE ticket_closures SET closed_at=@closed, elapsed_seconds=@elapsed, met_sla=@met
            WHERE ticket_id=@id RETURNING confirmed_at
            """, connection, transaction);
        write.Parameters.AddWithValue("id", id);
        write.Parameters.AddWithValue("closed", closed.UtcDateTime);
        write.Parameters.AddWithValue("elapsed", elapsed);
        write.Parameters.AddWithValue("met", met);
        if (before is null)
        {
            write.Parameters.AddWithValue("actor", actor.Id);
            write.Parameters.AddWithValue("service", serviceId!.Value);
            write.Parameters.AddWithValue("name", serviceName);
            write.Parameters.AddWithValue("target", target);
            write.Parameters.AddWithValue("snapshot", NpgsqlDbType.Jsonb, snapshot!);
        }
        var confirmed = (DateTime)(await write.ExecuteScalarAsync())!;
        await using var update = new NpgsqlCommand("UPDATE gmail_tickets SET revision=revision+1 WHERE id=@id",
            connection, transaction);
        update.Parameters.AddWithValue("id", id);
        await update.ExecuteNonQueryAsync();
        var after = new TicketClosure(closed.UtcDateTime, confirmed, serviceName, target, elapsed, met);
        await OperationsStore.AuditAsync(connection, transaction, actor.Id, "ticket", id,
            before is null ? "closed" : "close_corrected", before, after);
        await transaction.CommitAsync();
        return (204, null);
    }

    private static TicketClosure ReadClosure(NpgsqlDataReader reader) =>
        new(reader.GetDateTime(0), reader.GetDateTime(1), reader.GetString(2), reader.GetInt32(3),
            reader.GetDecimal(4), reader.GetBoolean(5));
}
