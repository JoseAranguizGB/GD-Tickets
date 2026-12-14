// Lee Gmail en modo de solo lectura y conserva el primer correo de cada hilo.
using System.Globalization;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using Google.Apis.Auth.OAuth2;
using Microsoft.AspNetCore.WebUtilities;
using MimeKit;

internal sealed record IncomingMail(string MessageId, string ThreadId, DateTime ReceivedAt,
    string SenderName, string SenderEmail, string Subject, string Text, byte[] Raw, List<MailFile> Files);
internal sealed record MailFile(string Name, byte[] Bytes);

internal sealed record GmailSettings(string Mailbox, string KeyFile, DateTimeOffset Since, int PollMinutes,
    bool PersonalOAuth = false, string? RequiredLabel = null, string? TokenFile = null)
{
    public static GmailSettings Read(IConfiguration config)
    {
        var mailbox = config["Gmail:Mailbox"]?.Trim().ToLowerInvariant();
        var keyFile = config["Gmail:KeyFile"];
        if (string.IsNullOrWhiteSpace(mailbox) || string.IsNullOrWhiteSpace(keyFile) ||
            !DateTimeOffset.TryParseExact(config["Gmail:Since"], "yyyy-MM-dd'T'HH:mm:sszzz",
                CultureInfo.InvariantCulture, DateTimeStyles.None, out var since) ||
            config.GetValue("Gmail:PollMinutes", 5) is not (>= 1 and <= 60))
            throw new InvalidOperationException("Revisa Gmail:Mailbox, Gmail:KeyFile, Gmail:Since y Gmail:PollMinutes.");

        var mode = config["Gmail:AuthMode"] ?? "ServiceAccount";
        if (mode is not ("ServiceAccount" or "PersonalOAuth"))
            throw new InvalidOperationException("Gmail:AuthMode debe ser ServiceAccount o PersonalOAuth.");
        var personal = mode == "PersonalOAuth";
        var label = config["Gmail:RequiredLabel"]?.Trim();
        var tokenFile = config["Gmail:TokenFile"];
        if (personal && (string.IsNullOrWhiteSpace(label) || string.IsNullOrWhiteSpace(tokenFile)
            || !mailbox.EndsWith("@gmail.com", StringComparison.OrdinalIgnoreCase) || mailbox.Contains('+')))
            throw new InvalidOperationException("Para Gmail personal configura la dirección principal @gmail.com, una etiqueta de prueba y Gmail:TokenFile.");
        return new GmailSettings(mailbox, keyFile, since, config.GetValue("Gmail:PollMinutes", 5), personal,
            string.IsNullOrEmpty(label) ? null : label, tokenFile);
    }
}

internal sealed class GmailIntake(HttpClient client, Func<CancellationToken, Task<string>> getToken,
    GmailSettings settings, TicketStore store)
{
    public static GmailIntake Create(GmailSettings settings, TicketStore store, HttpClient client)
    {
        var credential = settings.PersonalOAuth
            ? GmailPersonalOAuth.Load(settings)
            : (ITokenAccess)CredentialFactory.FromFile<ServiceAccountCredential>(settings.KeyFile)
                .ToGoogleCredential().CreateScoped(GmailPersonalOAuth.ReadOnlyScope).CreateWithUser(settings.Mailbox);
        return new GmailIntake(client, ct => credential.GetAccessTokenForRequestAsync(cancellationToken: ct),
            settings, store);
    }

    public async Task<int> SyncAsync(CancellationToken ct)
    {
        string? requiredLabelId = null;
        if (settings.RequiredLabel is { } labelName)
        {
            var labels = await GetAsync<LabelList>("labels?fields=labels(id,name,type)", ct);
            requiredLabelId = labels?.Labels?.FirstOrDefault(label => label.Type == "user" &&
                string.Equals(label.Name, labelName, StringComparison.Ordinal))?.Id;
            if (string.IsNullOrWhiteSpace(requiredLabelId))
                throw new InvalidOperationException("La etiqueta requerida no existe. No se importó correo.");
        }
        else if (settings.PersonalOAuth)
        {
            throw new InvalidOperationException("La prueba personal requiere una etiqueta.");
        }

        var inserted = 0;
        string? pageToken = null;
        var visited = new HashSet<string>(StringComparer.Ordinal);
        do
        {
            var query = new List<KeyValuePair<string, string?>>
            {
                new("labelIds", "INBOX"),
                new("maxResults", "100"),
                new("q", FormattableString.Invariant($"after:{settings.Since.ToUnixTimeSeconds() - 1}")),
                new("pageToken", pageToken)
            };
            if (requiredLabelId is not null)
                query.Add(new("labelIds", requiredLabelId));
            var page = await GetAsync<MessagePage>(QueryHelpers.AddQueryString("messages", query), ct)
                ?? throw new InvalidOperationException("Gmail devolvió una lista vacía de respuesta.");
            foreach (var item in page.Messages ?? [])
            {
                if (!visited.Add(item.ThreadId) || await store.ExistsAsync(settings.Mailbox, item.ThreadId, ct))
                    continue;

                var thread = await GetAsync<ThreadResult>(
                    $"threads/{Uri.EscapeDataString(item.ThreadId)}?format=full&fields=messages(id,internalDate,labelIds)", ct);
                var first = thread?.Messages?.OrderBy(x => ParseDate(x.InternalDate))
                    .ThenBy(x => x.Id, StringComparer.Ordinal).FirstOrDefault();
                if (first is null || first.LabelIds?.Contains("INBOX") != true ||
                    (requiredLabelId is not null && !first.LabelIds.Contains(requiredLabelId)) ||
                    ParseDate(first.InternalDate) < settings.Since.UtcDateTime)
                    continue;

                var raw = await GetAsync<RawResult>(
                    $"messages/{Uri.EscapeDataString(first.Id)}?format=raw&fields=raw", ct);
                if (raw?.Raw is null)
                    continue;

                var mail = await DecodeAsync(first.Id, item.ThreadId, ParseDate(first.InternalDate), raw.Raw, ct);
                if (await store.SaveAsync(settings.Mailbox, mail, ct))
                    inserted++;
            }
            pageToken = page.NextPageToken;
        } while (!string.IsNullOrEmpty(pageToken));
        return inserted;
    }

    private async Task<T?> GetAsync<T>(string path, CancellationToken ct)
    {
        using var request = new HttpRequestMessage(HttpMethod.Get, path);
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", await getToken(ct));
        using var response = await client.SendAsync(request, ct);
        if (response.StatusCode == HttpStatusCode.NotFound && !path.StartsWith("messages?", StringComparison.Ordinal))
            return default;
        response.EnsureSuccessStatusCode();
        return await response.Content.ReadFromJsonAsync<T>(ct);
    }

    private static DateTime ParseDate(string millis) =>
        DateTimeOffset.FromUnixTimeMilliseconds(long.Parse(millis, CultureInfo.InvariantCulture)).UtcDateTime;

    internal static async Task<IncomingMail> DecodeAsync(string id, string thread, DateTime date, string raw,
        CancellationToken ct)
    {
        var bytes = WebEncoders.Base64UrlDecode(raw);
        using var source = new MemoryStream(bytes);
        var message = await MimeMessage.LoadAsync(source, ct);
        var sender = message.From.Mailboxes.FirstOrDefault();
        List<MailFile> files = [];
        foreach (var attachment in message.Attachments)
        {
            using var content = new MemoryStream();
            string name;
            switch (attachment)
            {
                case MimePart part when part.Content is not null:
                    await part.Content.DecodeToAsync(content, ct);
                    name = part.FileName ?? "adjunto";
                    break;
                case MessagePart forwarded when forwarded.Message is not null:
                    await forwarded.Message.WriteToAsync(content, ct);
                    name = forwarded.ContentDisposition?.FileName ?? "correo.eml";
                    break;
                default:
                    continue;
            }
            name = Path.GetFileName(name.Replace('\\', '/'));
            files.Add(new MailFile(string.IsNullOrWhiteSpace(name) ? "adjunto" : name, content.ToArray()));
        }

        return new IncomingMail(id, thread, date, Clean(sender?.Name), Clean(sender?.Address),
            Clean(message.Subject), Clean(message.TextBody ?? message.HtmlBody), bytes, files);
    }

    private static string Clean(string? value) => value?.Replace("\0", "") ?? "";
    private sealed record LabelList(GmailLabel[]? Labels);
    private sealed record GmailLabel(string Id, string Name, string Type);
    private sealed record MessagePage(MessageReference[]? Messages, string? NextPageToken);
    private sealed record MessageReference(string Id, string ThreadId);
    private sealed record ThreadResult(ThreadMessage[]? Messages);
    private sealed record ThreadMessage(string Id, string InternalDate, string[]? LabelIds);
    private sealed record RawResult(string? Raw);
}

internal sealed class GmailPolling(GmailIntake intake, GmailSettings settings, ILogger<GmailPolling> logger)
    : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromMinutes(settings.PollMinutes));
        do
        {
            try
            {
                var inserted = await intake.SyncAsync(stoppingToken);
                logger.LogInformation("Sincronización Gmail: {Inserted} tickets nuevos.", inserted);
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
            {
                return;
            }
            catch (Exception error)
            {
                logger.LogWarning("Sincronización Gmail interrumpida ({ErrorType}, HTTP {Status}). Reintento en el siguiente ciclo.",
                    error.GetType().Name, (error as HttpRequestException)?.StatusCode);
            }
        } while (await timer.WaitForNextTickAsync(stoppingToken));
    }
}
