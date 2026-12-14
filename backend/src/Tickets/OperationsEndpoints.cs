// Expone la ficha, las relaciones y el mantenimiento de catálogos con permisos independientes.
internal static class TicketPermissions
{
    public static bool Can(Account account, string permission) =>
        account.Role == "admin" || account.Permissions?.Contains(permission) == true;
}

internal static class OperationsEndpoints
{
    private static readonly HashSet<string> Kinds = ["service", "queue", "area", "collaborator", "status"];

    public static void MapTicketOperations(this RouteGroupBuilder tickets)
    {
        tickets.MapGet("/lookups", async (OperationsStore store) =>
            Results.Ok(new { catalog = await store.CatalogAsync(null, true, false), assignees = await store.AssigneesAsync() }));
        tickets.MapGet("/{id:guid}/operations", async (Guid id, OperationsStore store, TicketClosureStore closures) =>
        {
            var detail = await store.DetailAsync(id);
            return detail is null ? Results.NotFound() :
                Results.Ok(new { detail.Fields, detail.Area, detail.Related, Closure = await closures.ReadAsync(id) });
        });
        tickets.MapPost("/{id:guid}/closure", async (Guid id, CloseTicketInput input, HttpContext http,
            TicketClosureStore store) =>
        {
            var result = await store.SaveAsync(id, input, Actor(http));
            return result.Reason is null ? Results.StatusCode(result.Status) :
                Results.Json(new { error = result.Reason }, statusCode: result.Status);
        });
        tickets.MapPost("/{id:guid}/operations", async (Guid id, TicketOperations fields, HttpContext http,
            OperationsStore store) =>
        {
            if (fields.Status is not ("open" or "pending" or "in_progress") ||
                fields.Title is not { Length: <= 1000 } || fields.Notes is not { Length: <= 10000 } ||
                fields.Requirements is not { Length: <= 4_000_000 } || fields.BreakNote?.Length > 1000)
                return Results.BadRequest();
            return Results.StatusCode(await store.SaveTicketAsync(id, fields, Actor(http)));
        });
        tickets.MapPost("/{id:guid}/links", async (Guid id, Relation request, HttpContext http, OperationsStore store) =>
            TicketPermissions.Can(Actor(http), "tickets.edit")
                ? Results.StatusCode(await store.LinkAsync(id, request.Other, request.Add, Actor(http).Id))
                : Results.StatusCode(403));
        tickets.MapGet("/{id:guid}/audit", async (Guid id, HttpContext http, OperationsStore store) =>
            Actor(http).Role == "admin" ? Results.Ok(await store.AuditListAsync("ticket", id)) : Results.StatusCode(403));
    }

    public static void MapCatalogAdmin(this RouteGroupBuilder admin)
    {
        admin.MapGet("/assignees", async (OperationsStore store) => Results.Ok(await store.AssigneesAsync()));
        admin.MapPost("/assignees/{id:guid}", async (Guid id, AssigneeInput input, HttpContext http, OperationsStore store) =>
            Results.StatusCode(await store.SetAssignableAsync(id, input.Assignable, Actor(http).Id)));
        admin.MapGet("/assignees/{id:guid}/audit", async (Guid id, OperationsStore store) =>
            Results.Ok(await store.AuditListAsync("assignee", id)));
        admin.MapGet("/catalog", async (string? kind, OperationsStore store) =>
            kind is null || Kinds.Contains(kind)
                ? Results.Ok(await store.CatalogAsync(kind, true, true)) : Results.BadRequest());
        admin.MapPost("/catalog", (CatalogInput input, HttpContext http, OperationsStore store) =>
            WriteCatalogAsync(Guid.NewGuid(), input, http, store, true));
        admin.MapPost("/catalog/{id:guid}", (Guid id, CatalogInput input, HttpContext http, OperationsStore store) =>
            WriteCatalogAsync(id, input, http, store, false));
        admin.MapGet("/catalog/{id:guid}/audit", async (Guid id, OperationsStore store) =>
            Results.Ok(await store.AuditListAsync("catalog", id)));
    }

    private static async Task<IResult> WriteCatalogAsync(Guid id, CatalogInput input, HttpContext http,
        OperationsStore store, bool create)
    {
        var name = input.Name?.Trim();
        var email = input.Email?.Trim().ToLowerInvariant();
        if (input.Kind is not { } kind || !Kinds.Contains(kind) || string.IsNullOrWhiteSpace(name)
            || name.Length > 240 || input.Detail?.Length > 4000 || input.Category?.Length > 160
            || input.Surname?.Length > 160 || input.Rut?.Length > 30)
            return Results.BadRequest();
        if (kind == "service" && (input.ContactMinutes is not (>= 0 and <= 100000)
            || input.DiagnosisMinutes is not (>= 0 and <= 100000)
            || input.SolutionMinutes is not (> 0 and <= 100000) || input.SlaDays is not (>= 0 and <= 365)))
            return Results.BadRequest();
        if (kind == "collaborator" && (email is null || email.Length > 254 ||
            !System.Net.Mail.MailAddress.TryCreate(email, out var address) || address.Address != email))
            return Results.BadRequest();
        var service = kind == "service";
        var collaborator = kind == "collaborator";
        var entry = new CatalogEntry(id, kind, name, input.Active, input.Detail?.Trim() ?? "", service ? input.Category?.Trim() ?? "" : "",
            service ? input.ContactMinutes : null, service ? input.DiagnosisMinutes : null,
            service ? input.SolutionMinutes : null, service ? input.SlaDays : null,
            collaborator ? input.Surname?.Trim() ?? "" : "", collaborator ? input.Rut?.Trim() ?? "" : "",
            collaborator ? email : null, collaborator ? input.AreaId : null);
        var result = await store.SaveCatalogAsync(entry, Actor(http).Id, create);
        return result is 200 or 201 ? Results.Json(entry, statusCode: result) : Results.StatusCode(result);
    }

    private static Account Actor(HttpContext http) => (Account)http.Items[typeof(Account)]!;
    internal sealed record AssigneeInput(bool Assignable);
    internal sealed record Relation(Guid Other, bool Add);
    internal sealed record CatalogInput(string? Kind, string? Name, bool Active, string? Detail, string? Category,
        int? ContactMinutes, int? DiagnosisMinutes, int? SolutionMinutes, int? SlaDays, string? Surname, string? Rut,
        string? Email, Guid? AreaId);
}
