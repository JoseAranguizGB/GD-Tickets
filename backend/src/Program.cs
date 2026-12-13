// Configura el servidor web y activa los comandos de acceso.
using Npgsql;

var builder = WebApplication.CreateBuilder(args);
var connectionString = builder.Configuration.GetConnectionString("GdTickets");
if (string.IsNullOrWhiteSpace(connectionString))
{
    Console.Error.WriteLine("Configura ConnectionStrings__GdTickets para iniciar GD-Tickets.");
    return 1;
}

builder.Services.AddSingleton(_ => NpgsqlDataSource.Create(connectionString));
builder.Services.AddSingleton<AccessStore>();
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
