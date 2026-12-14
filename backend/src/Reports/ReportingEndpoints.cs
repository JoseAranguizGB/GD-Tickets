// Recibe períodos por fecha de recepción y restringe el tablero al grupo administrador.
internal sealed record ReportPeriod(DateOnly From, DateOnly Until)
{
    public static ReportPeriod? Read(DateOnly? from, DateOnly? until) =>
        from is { Year: >= 1900 } start && until is { Year: <= 2200 } end &&
        start <= end && end.DayNumber - start.DayNumber < 3660
            ? new ReportPeriod(start, end)
            : null;
}

internal static class ReportingEndpoints
{
    public static void MapTicketDashboard(this RouteGroupBuilder admin)
    {
        admin.MapGet("/dashboard", async (DateOnly? from, DateOnly? until, TicketDashboard dashboard, CancellationToken ct) =>
            ReportPeriod.Read(from, until) is { } period
                ? Results.Ok(await dashboard.ReadAsync(period, ct))
                : Results.BadRequest(new { error = "invalid_period" }));
    }
}
