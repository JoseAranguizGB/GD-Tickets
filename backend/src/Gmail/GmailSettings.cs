// Valida los modos de acceso a Gmail y limita las pruebas OAuth a desarrollo.
using System.Globalization;
using System.Net.Mail;
using Npgsql;

internal enum GmailAuthMode { ServiceAccount, PersonalOAuth, WorkspaceOAuth }

internal sealed record GmailSettings(string Mailbox, string KeyFile, DateTimeOffset Since, int PollMinutes,
    GmailAuthMode AuthMode, string? RequiredLabel, string? TokenFile)
{
    public bool UsesMailboxOAuth => AuthMode != GmailAuthMode.ServiceAccount;

    public static GmailSettings Read(IConfiguration config)
    {
        var mailbox = config["Gmail:Mailbox"]?.Trim().ToLowerInvariant();
        var keyFile = config["Gmail:KeyFile"];
        var poll = config.GetValue("Gmail:PollMinutes", 5);
        if (string.IsNullOrWhiteSpace(mailbox) || !MailAddress.TryCreate(mailbox, out var address) ||
            address.Address != mailbox || string.IsNullOrWhiteSpace(keyFile) ||
            !DateTimeOffset.TryParseExact(config["Gmail:Since"], "yyyy-MM-dd'T'HH:mm:sszzz",
                CultureInfo.InvariantCulture, DateTimeStyles.None, out var since) ||
            poll is not (>= 1 and <= 60))
            throw new InvalidOperationException("Revisa Gmail:Mailbox, Gmail:KeyFile, Gmail:Since y Gmail:PollMinutes.");

        var mode = (config["Gmail:AuthMode"] ?? "ServiceAccount") switch
        {
            "ServiceAccount" => GmailAuthMode.ServiceAccount,
            "PersonalOAuth" => GmailAuthMode.PersonalOAuth,
            "WorkspaceOAuth" => GmailAuthMode.WorkspaceOAuth,
            _ => throw new InvalidOperationException("Gmail:AuthMode debe ser ServiceAccount, PersonalOAuth o WorkspaceOAuth.")
        };
        var label = config["Gmail:RequiredLabel"]?.Trim();
        var tokenFile = config["Gmail:TokenFile"];
        if (mode != GmailAuthMode.ServiceAccount)
        {
            var personalDomain = address.Host is "gmail.com" or "googlemail.com";
            if (mailbox.Contains('+') || string.IsNullOrWhiteSpace(label) ||
                string.IsNullOrWhiteSpace(tokenFile) ||
                (mode == GmailAuthMode.PersonalOAuth && address.Host != "gmail.com") ||
                (mode == GmailAuthMode.WorkspaceOAuth && personalDomain))
                throw new InvalidOperationException("Configura el buzón principal del modo OAuth elegido, una etiqueta de prueba y Gmail:TokenFile.");
        }
        return new GmailSettings(mailbox, keyFile, since, poll, mode,
            string.IsNullOrEmpty(label) ? null : label, tokenFile);
    }

    public void ValidateDevelopmentDestination(string connectionString)
    {
        if (!UsesMailboxOAuth)
            return;
        var destination = new NpgsqlConnectionStringBuilder(connectionString);
        if (destination.Host is not ("127.0.0.1" or "localhost") ||
            destination.Database?.EndsWith("_dev", StringComparison.Ordinal) != true)
            throw new InvalidOperationException("La prueba OAuth requiere una base local de desarrollo con nombre terminado en _dev.");
    }
}
