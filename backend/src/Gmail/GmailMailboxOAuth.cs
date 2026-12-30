// Solicita consentimiento local y protege el token de renovación con Windows DPAPI.
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text.Json;
using Google.Apis.Auth.OAuth2;
using Google.Apis.Auth.OAuth2.Flows;
using Google.Apis.Auth.OAuth2.Responses;
using Google.Apis.Util.Store;

internal static class GmailMailboxOAuth
{
    public const string ReadOnlyScope = "https://www.googleapis.com/auth/gmail.readonly";

    public static async Task AuthorizeAsync(GmailSettings settings, CancellationToken ct)
    {
        if (!OperatingSystem.IsWindows())
            throw new PlatformNotSupportedException("La autorización local por buzón requiere Windows.");
        var path = TokenPath(settings);
        var flow = Initializer(settings);
        Console.WriteLine("Abriendo Google para consentir únicamente la lectura de Gmail.");
        var credential = await GoogleWebAuthorizationBroker.AuthorizeAsync(
            flow, [ReadOnlyScope], settings.Mailbox, true, ct, new NullDataStore());

        using var http = new HttpClient();
        using var request = new HttpRequestMessage(HttpMethod.Get, "https://gmail.googleapis.com/gmail/v1/users/me/profile");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", credential.Token.AccessToken);
        using var response = await http.SendAsync(request, ct);
        response.EnsureSuccessStatusCode();
        var profile = await response.Content.ReadFromJsonAsync<GmailMailboxProfile>(ct);
        if (profile?.Matches(settings.Mailbox) != true)
            throw new InvalidOperationException("La cuenta consentida es distinta al buzón configurado. No se guardó la autorización.");
        if (string.IsNullOrWhiteSpace(credential.Token.RefreshToken))
            throw new InvalidOperationException("Google no entregó un token de renovación. No se guardó la autorización.");

        var bytes = JsonSerializer.SerializeToUtf8Bytes(new SavedGrant(
            settings.Mailbox, flow.ClientSecrets.ClientId, credential.Token.RefreshToken));
        try
        {
            var encrypted = ProtectedData.Protect(bytes, null, DataProtectionScope.CurrentUser);
            var temporary = Path.Combine(Path.GetDirectoryName(path)!, Path.GetRandomFileName());
            try
            {
                await File.WriteAllBytesAsync(temporary, encrypted, ct);
                File.Move(temporary, path, overwrite: true);
            }
            finally
            {
                File.Delete(temporary);
            }
        }
        finally
        {
            CryptographicOperations.ZeroMemory(bytes);
        }
        Console.WriteLine("Autorización guardada con protección del usuario actual de Windows.");
    }

    public static ITokenAccess Load(GmailSettings settings)
    {
        if (!OperatingSystem.IsWindows())
            throw new PlatformNotSupportedException("La autorización local por buzón requiere Windows.");
        var path = TokenPath(settings);
        if (!File.Exists(path))
            throw new InvalidOperationException("Falta la autorización del buzón. Ejecuta authorize-gmail antes de iniciar la API.");
        var flow = Initializer(settings);
        var bytes = ProtectedData.Unprotect(File.ReadAllBytes(path), null, DataProtectionScope.CurrentUser);
        try
        {
            var grant = JsonSerializer.Deserialize<SavedGrant>(bytes);
            if (grant is null || grant.Mailbox != settings.Mailbox || grant.ClientId != flow.ClientSecrets.ClientId ||
                string.IsNullOrWhiteSpace(grant.RefreshToken))
                throw new InvalidOperationException("La autorización guardada no corresponde al buzón o cliente configurado.");
            return new UserCredential(new GoogleAuthorizationCodeFlow(flow), settings.Mailbox,
                new TokenResponse { RefreshToken = grant.RefreshToken });
        }
        finally
        {
            CryptographicOperations.ZeroMemory(bytes);
        }
    }

    private static GoogleAuthorizationCodeFlow.Initializer Initializer(GmailSettings settings)
    {
        using var json = JsonDocument.Parse(File.ReadAllBytes(PrivatePath(settings.KeyFile, "Gmail:KeyFile")));
        if (!json.RootElement.TryGetProperty("installed", out var installed) ||
            !installed.TryGetProperty("client_id", out var id) ||
            !installed.TryGetProperty("client_secret", out var secret) ||
            id.ValueKind != JsonValueKind.String || secret.ValueKind != JsonValueKind.String ||
            string.IsNullOrWhiteSpace(id.GetString()) || string.IsNullOrWhiteSpace(secret.GetString()))
            throw new InvalidOperationException("Usa el JSON de un cliente OAuth de tipo Aplicación de escritorio.");
        return new GoogleAuthorizationCodeFlow.Initializer
        {
            ClientSecrets = new ClientSecrets { ClientId = id.GetString(), ClientSecret = secret.GetString() },
            Scopes = [ReadOnlyScope],
            LoginHint = settings.Mailbox,
            Prompt = "consent",
            IncludeGrantedScopes = false,
            DataStore = new NullDataStore()
        };
    }

    private static string TokenPath(GmailSettings settings)
    {
        var path = PrivatePath(settings.TokenFile, "Gmail:TokenFile");
        var key = PrivatePath(settings.KeyFile, "Gmail:KeyFile");
        if (string.Equals(path, key, StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException("El token debe usar un archivo distinto al JSON.");
        return path;
    }

    private static string PrivatePath(string? configured, string name)
    {
        if (configured is null || !Path.IsPathFullyQualified(configured))
            throw new InvalidOperationException($"Indica una ruta absoluta privada en {name}.");
        var path = Path.GetFullPath(configured);
        var folder = new DirectoryInfo(Path.GetDirectoryName(path)!);
        if (!folder.Exists)
            throw new InvalidOperationException("La carpeta privada de Gmail debe existir.");
        for (DirectoryInfo? parent = folder; parent is not null; parent = parent.Parent)
        {
            var git = Path.Combine(parent.FullName, ".git");
            if (Directory.Exists(git) || File.Exists(git))
                throw new InvalidOperationException("Guarda las credenciales de Gmail fuera del repositorio.");
        }
        return path;
    }

    private sealed record SavedGrant(string Mailbox, string ClientId, string RefreshToken);
}


internal sealed record GmailMailboxProfile(string EmailAddress)
{
    public bool Matches(string mailbox) =>
        string.Equals(EmailAddress, mailbox, StringComparison.OrdinalIgnoreCase);
}
