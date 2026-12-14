// Resume los tickets recibidos y su resultado SLA para el tablero administrativo.
using Npgsql;

internal sealed record TicketCountByState(string Name, long Count, bool Closed);
internal sealed record TicketDashboardResult(long Total, long Open, long Closed, long MetSla, long MissedSla,
    IReadOnlyList<TicketCountByState> ByState);

internal sealed class TicketDashboard(NpgsqlDataSource database)
{
    public async Task<TicketDashboardResult> ReadAsync(ReportPeriod period, CancellationToken ct)
    {
        await using var command = database.CreateCommand("""
            SELECT CASE
                WHEN c.ticket_id IS NOT NULL THEN 'Cerrado'
                WHEN s.name IS NOT NULL THEN s.name
                WHEN t.status = 'pending' THEN 'Pendiente'
                WHEN t.status = 'in_progress' THEN 'En atención'
                ELSE 'Sin asignar'
            END AS state,
                c.ticket_id IS NOT NULL AS closed,
                count(*) AS total,
                count(*) FILTER (WHERE c.met_sla) AS met,
                count(*) FILTER (WHERE NOT c.met_sla) AS missed
            FROM gmail_tickets t
            LEFT JOIN ticket_closures c ON c.ticket_id=t.id
            LEFT JOIN ticket_catalog s ON s.id=t.status_id
            WHERE t.received_at >= (CAST(@from AS timestamp) AT TIME ZONE 'America/Santiago')
              AND t.received_at < (CAST(@until AS timestamp) AT TIME ZONE 'America/Santiago')
            GROUP BY state, closed
            ORDER BY total DESC, state, closed DESC
            """);
        command.Parameters.AddWithValue("from", period.From);
        command.Parameters.AddWithValue("until", period.Until.AddDays(1));

        await using var reader = await command.ExecuteReaderAsync(ct);
        List<TicketCountByState> states = [];
        long total = 0, closed = 0, met = 0, missed = 0;

        while (await reader.ReadAsync(ct))
        {
            var count = reader.GetInt64(2);
            var isClosed = reader.GetBoolean(1);
            states.Add(new TicketCountByState(reader.GetString(0), count, isClosed));
            total += count;
            if (isClosed)
                closed += count;
            met += reader.GetInt64(3);
            missed += reader.GetInt64(4);
        }
        return new TicketDashboardResult(total, total - closed, closed, met, missed, states);
    }
}
