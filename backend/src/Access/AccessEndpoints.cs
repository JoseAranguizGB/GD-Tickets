// Expone el inicio, la consulta y el cierre de sesión para el cliente web.
using System.Net;

internal static class AccessEndpoints
{
    private const string CookieName = "gd_tickets_session";

    public static void MapAccess(this WebApplication app)
    {
        var access = app.MapGroup("/api/access").AddEndpointFilter(async (context, next) =>
        {
            var http = context.HttpContext;
            http.Response.Headers.CacheControl = "no-store";
            var localHost = http.Request.Host.Host;
            var localTransport = http.Connection.RemoteIpAddress is { } ip && IPAddress.IsLoopback(ip)
                && (localHost is "localhost" or "127.0.0.1" or "[::1]");
            if (!http.Request.IsHttps && !localTransport)
                return Results.StatusCode(StatusCodes.Status403Forbidden);
            if (HttpMethods.IsPost(http.Request.Method) && http.Request.Headers["X-GD-Tickets"] != "web")
                return Results.StatusCode(StatusCodes.Status403Forbidden);
            return await next(context);
        });

        access.MapPost("/login", LoginAsync);
        access.MapGet("/session", SessionAsync);
        access.MapPost("/logout", LogoutAsync);
        access.MapPost("/password", ChangePasswordAsync);
        access.MapOperators();
        access.MapTicketInbox();
    }

    private static async Task<IResult> LoginAsync(LoginRequest request, HttpContext http, AccessStore store)
    {
        var email = request.Email?.Trim().ToLowerInvariant();
        if (string.IsNullOrWhiteSpace(email) || email.Length > 254 ||
            string.IsNullOrEmpty(request.Password) || request.Password.Length > 128)
            return Results.Unauthorized();

        var login = await store.SignInAsync(email, request.Password);
        if (login is null)
            return Results.Unauthorized();

        if (http.Request.Cookies.TryGetValue(CookieName, out var previous))
            await store.SignOutAsync(previous);

        http.Response.Cookies.Append(CookieName, login.Token, CookieSettings(http));
        return Results.Ok(login.Account);
    }

    private static async Task<IResult> SessionAsync(HttpContext http, AccessStore store)
    {
        if (!http.Request.Cookies.TryGetValue(CookieName, out var token))
            return Results.Unauthorized();

        var account = await store.ReadSessionAsync(token);
        if (account is null)
        {
            http.Response.Cookies.Delete(CookieName, CookieSettings(http));
            return Results.Unauthorized();
        }

        return Results.Ok(account);
    }

    private static async Task<IResult> LogoutAsync(HttpContext http, AccessStore store)
    {
        if (http.Request.Cookies.TryGetValue(CookieName, out var token))
            await store.SignOutAsync(token);

        http.Response.Cookies.Delete(CookieName, CookieSettings(http));
        return Results.NoContent();
    }

    public static string? ReadToken(HttpContext http) =>
        http.Request.Cookies.TryGetValue(CookieName, out var token) ? token : null;

    private static async Task<IResult> ChangePasswordAsync(PasswordChangeRequest request, HttpContext http,
        AccessStore store)
    {
        var token = ReadToken(http);
        if (token is null || await store.ReadSessionAsync(token) is not { } account)
            return Results.Unauthorized();

        if (request.Current is not { Length: > 0 and <= 128 } current ||
            request.Replacement is not { } replacement || !PasswordPolicy.IsValid(replacement) || replacement == current)
            return Results.BadRequest();

        if (!await store.ChangePasswordAsync(account, token, current, replacement))
            return Results.Unauthorized();

        http.Response.Cookies.Delete(CookieName, CookieSettings(http));
        return Results.NoContent();
    }

    private static CookieOptions CookieSettings(HttpContext http) => new()
    {
        HttpOnly = true,
        Secure = http.Request.IsHttps,
        SameSite = SameSiteMode.Strict,
        Path = "/api/access"
    };

    internal sealed record PasswordChangeRequest(string? Current, string? Replacement);
    internal sealed record LoginRequest(string? Email, string? Password);
}
