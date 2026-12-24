// Ejercita los filtros, el MIME, la deduplicación y el estado con respuestas ficticias.
using System.Globalization;
using System.Net;
using System.Net.Http.Json;
using System.Text;
using Microsoft.AspNetCore.WebUtilities;
using Microsoft.Extensions.Configuration;

static void Check(bool ok, string message)
{
    if (!ok) throw new Exception(message);
}
static async Task RejectAsync(Func<Task> action, string message)
{
    try { await action(); }
    catch (InvalidOperationException) { return; }
    throw new Exception(message);
}

var values = new Dictionary<string, string?>
{
    ["Gmail:AuthMode"] = "WorkspaceOAuth",
    ["Gmail:Mailbox"] = "soporte@example.test",
    ["Gmail:KeyFile"] = "cliente.json",
    ["Gmail:TokenFile"] = "token.bin",
    ["Gmail:RequiredLabel"] = "GD-Tickets prueba",
    ["Gmail:Since"] = "2026-12-24T10:00:00-03:00",
    ["Gmail:PollMinutes"] = "1"
};
GmailSettings Read() => GmailSettings.Read(new ConfigurationBuilder().AddInMemoryCollection(values).Build());
var settings = Read();
Check(settings.UsesMailboxOAuth && settings.AuthMode == GmailAuthMode.WorkspaceOAuth, "Modo Workspace");
settings.ValidateDevelopmentDestination("Host=localhost;Database=gd_tickets_dev;Username=test");
await RejectAsync(() => { settings.ValidateDevelopmentDestination("Host=localhost;Database=production"); return Task.CompletedTask; }, "Base no dev aceptada");
await RejectAsync(() => { settings.ValidateDevelopmentDestination("Host=server;Database=gd_tickets_dev"); return Task.CompletedTask; }, "Base remota aceptada");
values["Gmail:Mailbox"] = "personal@gmail.com";
await RejectAsync(() => Task.FromResult(Read()), "Gmail personal aceptado en Workspace");
values["Gmail:AuthMode"] = "PersonalOAuth";
Check(Read().AuthMode == GmailAuthMode.PersonalOAuth, "Regresión personal");
values["Gmail:AuthMode"] = "WorkspaceOAuth";
values["Gmail:Mailbox"] = settings.Mailbox;
values["Gmail:RequiredLabel"] = null;
await RejectAsync(() => Task.FromResult(Read()), "Etiqueta ausente aceptada");
values["Gmail:RequiredLabel"] = settings.RequiredLabel;
values["Gmail:AuthMode"] = "1";
await RejectAsync(() => Task.FromResult(Read()), "Modo inválido aceptado");
values["Gmail:AuthMode"] = "WorkspaceOAuth";
values["Gmail:Since"] = "2026-12-24";
await RejectAsync(() => Task.FromResult(Read()), "Fecha sin offset aceptada");
Console.WriteLine("OK: configuración, aislamiento local, modos OAuth y filtros obligatorios.");

var transport = new FakeGmail(settings);
using var http = new HttpClient(transport) { BaseAddress = new Uri("https://example.test/") };
var store = new MemoryStore();
var intake = new GmailIntake(http, _ => Task.FromResult("ficticio"), settings, store);
Check(await intake.SyncAsync(default) == 1, "Primer ciclo debe guardar un único hilo");
Check(transport.ListReads == 2, "Primer ciclo debe consultar ambas páginas");
Check(store.Mails.Single().MessageId == "original", "No seleccionó el original");
var mail = store.Mails.Single();
Check(mail.Subject == "GD-Tickets prueba" && mail.Text.Contains("Cuerpo ficticio"), "MIME inválido");
Check(mail.Files.Single().Name == "prueba.txt" &&
    Encoding.UTF8.GetString(mail.Files.Single().Bytes) == "Prueba", "Adjunto inválido");
Check(transport.RawReads == 1, "Se descargó un correo excluido");
Check(await intake.SyncAsync(default) == 0 && store.Mails.Count == 1 && transport.RawReads == 1,
    "Duplicación o descarga redundante");
Check(transport.ListReads == 4, "Segundo ciclo debe volver a consultar ambas páginas");
Console.WriteLine("OK: original de hilo, corte, etiqueta, paginación, contenido, adjunto y deduplicación.");

transport.WrongMailbox = true;
var before = transport.ListReads;
await RejectAsync(() => intake.SyncAsync(default), "Aceptó un buzón diferente");
Check(transport.ListReads == before, "Consultó mensajes del buzón equivocado");
transport.WrongMailbox = false;
transport.MissingLabel = true;
await RejectAsync(() => intake.SyncAsync(default), "Aceptó etiqueta inexistente");
Check(transport.ListReads == before, "Consultó mensajes sin etiqueta");
Console.WriteLine("OK: rechazo del buzón equivocado y etiqueta inexistente antes de listar mensajes.");

var monitor = new GmailSyncMonitor(true);
Check(new GmailSyncMonitor(false).Snapshot.State == "disabled", "Estado desactivado");
Check(monitor.Snapshot.State == "waiting", "Estado inicial");
monitor.Begin();
Check(monitor.Snapshot.State == "running", "Estado en curso");
monitor.Succeed(1);
var successful = monitor.Snapshot;
monitor.Begin();
monitor.Fail();
Check(monitor.Snapshot.State == "interrupted" && monitor.Snapshot.LastSuccessfulAt == successful.LastSuccessfulAt &&
    monitor.Snapshot.LastInserted == 1, "Se perdió el último resultado válido");
Console.WriteLine("OK: estados de sincronización.");
Console.WriteLine("Todas las comprobaciones Gmail pasaron.");

internal sealed class MemoryStore : IGmailIntakeStore
{
    public List<IncomingMail> Mails { get; } = [];
    public Task<bool> ExistsAsync(string mailbox, string threadId, CancellationToken ct) =>
        Task.FromResult(Mails.Any(x => x.ThreadId == threadId));
    public Task<bool> SaveAsync(string mailbox, IncomingMail mail, CancellationToken ct)
    {
        Mails.Add(mail);
        return Task.FromResult(true);
    }
}

internal sealed class FakeGmail(GmailSettings settings) : HttpMessageHandler
{
    public bool WrongMailbox { get; set; }
    public bool MissingLabel { get; set; }
    public int RawReads { get; private set; }
    public int ListReads { get; private set; }

    protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken ct)
    {
        var uri = request.RequestUri!;
        var query = QueryHelpers.ParseQuery(uri.Query);
        object Data(string id, long delta, bool tagged = true) => new
        {
            id,
            internalDate = (settings.Since.ToUnixTimeMilliseconds() + delta).ToString(CultureInfo.InvariantCulture),
            labelIds = tagged ? new[] { "INBOX", "label" } : new[] { "INBOX" }
        };
        object response;
        switch (uri.AbsolutePath)
        {
            case "/profile":
                response = new { emailAddress = WrongMailbox ? "otro@example.test" : settings.Mailbox };
                break;
            case "/labels":
                response = new { labels = MissingLabel ? Array.Empty<object>() : new object[]
                    { new { id = "label", name = settings.RequiredLabel, type = "user" } } };
                break;
            case "/messages":
                ListReads++;
                if (!query["labelIds"].Contains("INBOX") || !query["labelIds"].Contains("label") ||
                    query["q"].ToString() != FormattableString.Invariant($"after:{settings.Since.ToUnixTimeSeconds() - 1}"))
                    throw new Exception("Consulta sin filtros");
                var secondPage = query.TryGetValue("pageToken", out var token);
                if (secondPage && token.ToString() != "next")
                    throw new Exception("Token de página inesperado");
                response = secondPage
                    ? new { messages = new[] { new { id = "reply", threadId = "good" },
                        new { id = "late", threadId = "old" }, new { id = "tagged", threadId = "wrong" } }, nextPageToken = (string?)null }
                    : new { messages = new[] { new { id = "original", threadId = "good" } }, nextPageToken = (string?)"next" };
                break;
            case "/threads/good":
                response = new { messages = new[] { Data("reply", 2000), Data("original", 1000) } };
                break;
            case "/threads/old":
                response = new { messages = new[] { Data("old", -1000), Data("late", 1000) } };
                break;
            case "/threads/wrong":
                response = new { messages = new[] { Data("untagged", 1000, false), Data("tagged", 2000) } };
                break;
            case "/messages/original":
                RawReads++;
                var mime = string.Join("\r\n", new[]
                {
                    "From: Prueba <remitente@example.test>", "Subject: GD-Tickets prueba",
                    "MIME-Version: 1.0", "Content-Type: multipart/mixed; boundary=demo", "",
                    "--demo", "Content-Type: text/plain; charset=utf-8", "", "Cuerpo ficticio",
                    "--demo", "Content-Type: text/plain", "Content-Disposition: attachment; filename=prueba.txt",
                    "Content-Transfer-Encoding: base64", "", "UHJ1ZWJh", "--demo--", ""
                });
                response = new { raw = WebEncoders.Base64UrlEncode(Encoding.UTF8.GetBytes(mime)) };
                break;
            default:
                throw new Exception($"Solicitud ficticia inesperada: {uri.AbsolutePath}");
        }
        return Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK) { Content = JsonContent.Create(response) });
    }
}
