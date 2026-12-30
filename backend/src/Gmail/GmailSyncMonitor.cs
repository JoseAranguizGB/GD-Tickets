// Publica el resultado del ciclo en memoria sin exponer datos de Gmail ni credenciales.
internal sealed record GmailSyncStatus(string State, DateTimeOffset? LastSuccessfulAt = null, int? LastInserted = null);

internal sealed class GmailSyncMonitor(bool enabled)
{
    private GmailSyncStatus _snapshot = new(enabled ? "waiting" : "disabled");

    public GmailSyncStatus Snapshot => Volatile.Read(ref _snapshot);
    public void Begin() => Volatile.Write(ref _snapshot, Snapshot with { State = "running" });
    public void Succeed(int inserted) => Volatile.Write(ref _snapshot, new("succeeded", DateTimeOffset.UtcNow, inserted));
    public void Fail() => Volatile.Write(ref _snapshot, Snapshot with { State = "interrupted" });
}
