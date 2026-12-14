// Permite al administrador configurar jornadas, excepciones y consultar su efecto.
internal static class CalendarEndpoints
{
    public static void MapWorkCalendar(this RouteGroupBuilder admin)
    {
        var calendar = admin.MapGroup("/calendar");
        calendar.MapGet("/", async (WorkCalendar store) => Results.Ok(await store.ReadRulesAsync()));
        calendar.MapPost("/", (CalendarInput input, HttpContext http, WorkCalendar store) =>
            SaveAsync(Guid.NewGuid(), input, http, store, true));
        calendar.MapPost("/{id:guid}", (Guid id, CalendarInput input, HttpContext http, WorkCalendar store) =>
            SaveAsync(id, input, http, store, false));
        calendar.MapGet("/{id:guid}/audit", async (Guid id, OperationsStore store) =>
            Results.Ok(await store.AuditListAsync("calendar", id)));
        calendar.MapPost("/preview", async (PreviewInput input, WorkCalendar store) =>
        {
            if (input.From is not { } from || input.Until is not { } until || until < from ||
                until - from > TimeSpan.FromDays(3660) || from.Year < 1900 || until.Year > 2200)
                return Results.BadRequest();
            var rules = await store.ReadRulesAsync();
            return Results.Ok(new { minutes = WorkCalendar.Elapsed(from, until, rules).TotalMinutes });
        });
    }

    private static async Task<IResult> SaveAsync(Guid id, CalendarInput input, HttpContext http,
        WorkCalendar store, bool create)
    {
        if ((input.Weekday is null) == (input.LocalDate is null) ||
            (input.Weekday is not null && input.Weekday is not (>= 1 and <= 7)) ||
            input.LocalDate is { Year: < 1900 or > 2200 } || input.Description?.Length > 240 ||
            (!input.Closed && (input.OpensAt is null || input.ClosesAt is null || input.OpensAt >= input.ClosesAt)))
            return Results.BadRequest();
        var actor = (Account)http.Items[typeof(Account)]!;
        var rule = new CalendarRule(id, input.Weekday, input.LocalDate, input.Active, input.Closed,
            input.Closed ? null : input.OpensAt, input.Closed ? null : input.ClosesAt, input.Description?.Trim() ?? "");
        var result = await store.SaveRuleAsync(rule, actor.Id, create);
        return result is 200 or 201 ? Results.Json(rule, statusCode: result) : Results.StatusCode(result);
    }

    internal sealed record CalendarInput(int? Weekday, DateOnly? LocalDate, bool Active, bool Closed,
        TimeOnly? OpensAt, TimeOnly? ClosesAt, string? Description);
    internal sealed record PreviewInput(DateTimeOffset? From, DateTimeOffset? Until);
}
