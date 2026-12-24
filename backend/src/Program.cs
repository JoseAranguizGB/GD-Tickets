// Configura el servidor web y activa los comandos de acceso.
using Npgsql;

var builder = WebApplication.CreateBuilder(args);
if (args is ["authorize-gmail"])
{
    try
    {
        var settings = GmailSettings.Read(builder.Configuration);
        if (!settings.UsesMailboxOAuth)
            throw new InvalidOperationException("Selecciona Gmail:AuthMode=PersonalOAuth o WorkspaceOAuth para este comando.");
        using var timeout = new CancellationTokenSource(TimeSpan.FromMinutes(5));
        await GmailMailboxOAuth.AuthorizeAsync(settings, timeout.Token);
        return 0;
    }
    catch (InvalidOperationException error)
    {
        Console.Error.WriteLine(error.Message);
        return 1;
    }
    catch (Exception error)
    {
        Console.Error.WriteLine($"No se pudo completar la autorización de Gmail ({error.GetType().Name}).");
        return 1;
    }
}
var connectionString = builder.Configuration.GetConnectionString("GdTickets");
if (string.IsNullOrWhiteSpace(connectionString))
{
    Console.Error.WriteLine("Configura ConnectionStrings__GdTickets para iniciar GD-Tickets.");
    return 1;
}

builder.Services.AddSingleton(_ => NpgsqlDataSource.Create(connectionString));
builder.Services.AddSingleton<AccessStore>();
builder.Services.AddSingleton<TicketStore>();
builder.Services.AddSingleton<OperationsStore>();
builder.Services.AddSingleton<WorkCalendar>();
builder.Services.AddSingleton<TicketClosureStore>();
builder.Services.AddSingleton<TicketDashboard>();
builder.Services.AddSingleton<TicketExport>();
var gmailEnabled = builder.Configuration.GetValue<bool>("Gmail:Enabled") && args is not ["bootstrap-admin"];
builder.Services.AddSingleton(new GmailSyncMonitor(gmailEnabled));
if (gmailEnabled)
{
    var settings = GmailSettings.Read(builder.Configuration);
    settings.ValidateDevelopmentDestination(connectionString);
    builder.Services.AddSingleton(settings);
    builder.Services.AddHttpClient("GmailReadOnly", http =>
        http.BaseAddress = new Uri("https://gmail.googleapis.com/gmail/v1/users/me/")).RemoveAllLoggers();
    builder.Services.AddSingleton(services => GmailIntake.Create(services.GetRequiredService<GmailSettings>(),
        services.GetRequiredService<TicketStore>(), services.GetRequiredService<IHttpClientFactory>().CreateClient("GmailReadOnly")));
    builder.Services.AddHostedService<GmailPolling>();
}
await using var app = builder.Build();

if (args is ["bootstrap-admin"])
{
    return await AdminBootstrap.RunAsync(app.Services.GetRequiredService<AccessStore>());
}

app.UseDefaultFiles();
app.UseStaticFiles();
app.MapGet("/api/health", () => Results.Ok(new { status = "ok" }));
app.MapAccess();
await app.RunAsync();
return 0;
