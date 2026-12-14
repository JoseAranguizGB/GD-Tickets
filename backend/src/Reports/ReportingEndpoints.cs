// Expone el tablero y la exportación al grupo administrador.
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
    public static void MapReporting(this RouteGroupBuilder admin)
    {
        admin.MapGet("/export/columns", () =>
            Results.Ok(TicketExport.Columns.Select(column => new { column.Key, column.Label })));
        admin.MapPost("/export", ExportAsync);
        admin.MapGet("/dashboard", async (DateOnly? from, DateOnly? until, TicketDashboard dashboard, CancellationToken ct) =>
            ReportPeriod.Read(from, until) is { } period
                ? Results.Ok(await dashboard.ReadAsync(period, ct))
                : Results.BadRequest(new { error = "invalid_period" }));
    }

    private static async Task<IResult> ExportAsync(ExportRequest input, TicketExport exporter, CancellationToken ct)
    {
        const string contentType = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
        if (ReportPeriod.Read(input.From, input.Until) is not { } period)
            return Results.BadRequest(new { error = "invalid_period" });
        if (TicketExport.Select(input.Columns) is not { } selection)
            return Results.BadRequest(new { error = "invalid_columns" });

        var file = await exporter.BuildAsync(period, selection, ct);
        var name = FormattableString.Invariant($"GD-Tickets_{period.From:yyyy-MM-dd}_{period.Until:yyyy-MM-dd}.xlsx");
        return Results.File(file, contentType, name);
    }

    internal sealed record ExportRequest(DateOnly? From, DateOnly? Until, string?[]? Columns);
}
