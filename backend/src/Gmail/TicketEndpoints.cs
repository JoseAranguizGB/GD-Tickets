// Permite consultar correos y descargar adjuntos solo con permiso de tickets.
internal static class TicketEndpoints
{
    public static void MapTicketInbox(this RouteGroupBuilder access)
    {
        var tickets = access.MapGroup("/tickets").AddEndpointFilter(async (context, next) =>
        {
            var http = context.HttpContext;
            var token = AccessEndpoints.ReadToken(http);
            var sessions = http.RequestServices.GetRequiredService<AccessStore>();
            var account = token is null ? null : await sessions.ReadSessionAsync(token);
            if (account is null)
                return Results.Unauthorized();
            if (account.MustChangePassword || (account.Role != "admin" &&
                account.Permissions?.Contains("tickets.read") != true))
                return Results.StatusCode(StatusCodes.Status403Forbidden);
            http.Items[typeof(Account)] = account;
            return await next(context);
        });

        tickets.MapTicketOperations();
        tickets.MapGet("/sync-status", (GmailSyncMonitor monitor) => Results.Ok(monitor.Snapshot));
        tickets.MapGet("/", async (int? offset, string? query, TicketStore store, CancellationToken ct) =>
            query?.Length > 256 ? Results.BadRequest() :
            Results.Ok(await store.ListAsync(Math.Max(offset ?? 0, 0), ct, query?.Trim() ?? "")));

        tickets.MapGet("/{id:guid}", async (Guid id, TicketStore store, CancellationToken ct) =>
            await store.GetAsync(id, ct) is { } ticket ? Results.Ok(ticket) : Results.NotFound());

        tickets.MapGet("/{id:guid}/files/{file:guid}", async (Guid id, Guid file, HttpContext http,
            TicketStore store, CancellationToken ct) =>
        {
            var result = await store.GetFileAsync(id, file, ct);
            if (result is null)
                return Results.NotFound();
            http.Response.Headers.XContentTypeOptions = "nosniff";
            return Results.File(result.Bytes, "application/octet-stream", result.Name);
        });
    }
}
