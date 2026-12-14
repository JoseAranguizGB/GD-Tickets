// Comparte el criterio de período y el estado visible entre tablero y exportación.
internal static class ReportingQueries
{
    public const string ReceiptFilter = """
        t.received_at >= (CAST(@from AS timestamp) AT TIME ZONE 'America/Santiago')
        AND t.received_at < (CAST(@until AS timestamp) AT TIME ZONE 'America/Santiago')
        """;

    public const string State = """
        CASE
            WHEN c.ticket_id IS NOT NULL THEN 'Cerrado'
            WHEN s.name IS NOT NULL THEN s.name
            WHEN t.status = 'pending' THEN 'Pendiente'
            WHEN t.status = 'in_progress' THEN 'En atención'
            ELSE 'Sin asignar'
        END
        """;
}
