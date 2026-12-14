// Restringe la administración de operadores y la lectura de auditoría al administrador.
internal static class OperatorEndpoints
{
    private static readonly HashSet<string> SupportedPermissions =
    [
        "tickets.read", "tickets.edit", "tickets.close",
        "tickets.edit_contact_time", "tickets.edit_diagnosis_time",
        "tickets.edit_solution_time", "tickets.edit_close_time"
    ];

    public static void MapOperators(this RouteGroupBuilder access)
    {
        var admin = access.MapGroup("/admin").AddEndpointFilter(async (context, next) =>
        {
            var http = context.HttpContext;
            var token = AccessEndpoints.ReadToken(http);
            if (token is null)
                return Results.Unauthorized();

            var store = http.RequestServices.GetRequiredService<AccessStore>();
            var account = await store.ReadSessionAsync(token);
            if (account is null)
                return Results.Unauthorized();
            if (account.Role != "admin" || account.MustChangePassword)
                return Results.StatusCode(StatusCodes.Status403Forbidden);

            http.Items[typeof(Account)] = account;
            return await next(context);
        });

        admin.MapCatalogAdmin();
        admin.MapWorkCalendar();
        admin.MapTicketDashboard();
        admin.MapGet("/operators", async (AccessStore store) => Results.Ok(await store.ListOperatorsAsync()));
        admin.MapPost("/operators", CreateAsync);
        admin.MapPost("/operators/{id:guid}", UpdateAsync);
        admin.MapPost("/operators/{id:guid}/reset", ResetAsync);
        admin.MapGet("/audit", async (long? beforeId, AccessStore store) =>
            Results.Ok(await store.ListAccessEventsAsync(beforeId)));
    }

    private static async Task<IResult> CreateAsync(CreateOperatorRequest request, HttpContext http, AccessStore store)
    {
        var email = request.Email?.Trim().ToLowerInvariant();
        if (email is null || email.Length > 254 ||
            !System.Net.Mail.MailAddress.TryCreate(email, out var address) || address.Address != email)
            return Results.BadRequest();

        var result = await store.CreateOperatorAsync((Account)http.Items[typeof(Account)]!, email);
        return result is null ? Results.Conflict() : Results.Json(result, statusCode: StatusCodes.Status201Created);
    }

    private static async Task<IResult> UpdateAsync(Guid id, UpdateOperatorRequest request, HttpContext http,
        AccessStore store)
    {
        if (request.IsActive is null || request.Permissions is not { Length: <= 7 } permissions ||
            permissions.Any(permission => permission is null || !SupportedPermissions.Contains(permission)))
            return Results.BadRequest();

        var result = await store.UpdateOperatorAsync((Account)http.Items[typeof(Account)]!, id,
            request.IsActive.Value, permissions.Distinct().Order(StringComparer.Ordinal).ToArray());
        return result is null ? Results.NotFound() : Results.Ok(result);
    }

    private static async Task<IResult> ResetAsync(Guid id, HttpContext http, AccessStore store)
    {
        var result = await store.ResetOperatorAsync((Account)http.Items[typeof(Account)]!, id);
        return result is null ? Results.NotFound() : Results.Ok(result);
    }

    internal sealed record CreateOperatorRequest(string? Email);
    internal sealed record UpdateOperatorRequest(bool? IsActive, string[]? Permissions);
}
