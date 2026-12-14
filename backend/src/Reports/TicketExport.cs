// Genera el respaldo XLSX con el período y el orden de columnas elegidos.
using System.Globalization;
using System.Text;
using ClosedXML.Excel;
using Npgsql;

internal enum ExportFormat { Text, Date, Duration, MonthlyNumber, AnnualNumber }

internal sealed record ExportColumn(string Key, string Label, int Width,
    ExportFormat Format = ExportFormat.Text, bool Hours = false);

internal sealed class TicketExport(NpgsqlDataSource database)
{
    private const int CellTextLimit = 32767;
    private const int CellLineBreakLimit = 253;
    private const int SheetRowLimit = 1048576;
    private static readonly string[] Months =
        ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"];

    internal static IReadOnlyList<ExportColumn> Columns { get; } =
    [
        new("number", "Número", 13, ExportFormat.MonthlyNumber),
        new("ticket", "Ticket", 12, ExportFormat.AnnualNumber),
        new("portfolio", "Portafolio", 35),
        new("title", "Título", 40),
        new("requirements", "Requerimientos", 55),
        new("notes", "Observaciones", 40),
        new("received", "Creado en cuenta Soporte TI", 30, ExportFormat.Date),
        new("contact", "Fecha de contacto", 23, ExportFormat.Date),
        new("start", "Fecha de inicio", 23, ExportFormat.Date),
        new("close", "Fecha de cierre", 23, ExportFormat.Date),
        new("elapsed", "Tiempo de atención", 22, ExportFormat.Duration, Hours: true),
        new("sla", "SLA", 14, ExportFormat.Duration, Hours: true),
        new("compliance", "Cumplimiento", 17, Hours: true),
        new("assignee", "Responsable", 31),
        new("queue", "Cola", 24),
        new("state", "Estado", 22),
        new("client", "Cliente", 31),
        new("area", "Área", 24)
    ];

    private static readonly Dictionary<string, int> IndexByKey = Columns
        .Select((column, index) => (column.Key, index))
        .ToDictionary(pair => pair.Key, pair => pair.index, StringComparer.Ordinal);

    public static int[]? Select(string?[]? keys)
    {
        if (keys is null || keys.Length == 0 || keys.Length > Columns.Count)
            return null;
        int[] indices = new int[keys.Length];
        HashSet<int> used = [];
        for (var i = 0; i < keys.Length; i++)
        {
            if (keys[i] is not { } key || !IndexByKey.TryGetValue(key, out var index) || !used.Add(index))
                return null;
            indices[i] = index;
        }
        return indices;
    }

    public async Task<MemoryStream> BuildAsync(ReportPeriod period, int[] selection, CancellationToken ct)
    {
        using var workbook = new XLWorkbook();
        var columns = selection.Select(index => Columns[index]).ToArray();
        var header = columns.Any(column => column.Hours) ? 2 : 1;
        var page = 1;
        var sheet = AddSheet(workbook, page, columns, header);
        var row = header + 1;

        await using var command = database.CreateCommand($"""
            SELECT numbering.monthly_number, numbering.annual_number, COALESCE(c.service_name,p.name),
                COALESCE(t.title,t.subject),
                CASE WHEN @requirements THEN COALESCE(t.requirements,t.body_text) END, t.notes,
                t.received_at AT TIME ZONE 'America/Santiago',
                t.contacted_at AT TIME ZONE 'America/Santiago',
                t.started_at AT TIME ZONE 'America/Santiago',
                c.closed_at AT TIME ZONE 'America/Santiago',
                c.elapsed_seconds / 86400,
                COALESCE(c.target_minutes,p.solution_minutes)::numeric / 1440,
                CASE WHEN c.met_sla THEN 'Cumple' WHEN NOT c.met_sla THEN 'No cumple' END,
                u.email, q.name, {ReportingQueries.State}, t.sender_email, a.name, numbering.received_month
            FROM gmail_tickets t
            JOIN ticket_numbering numbering ON numbering.id=t.id
            LEFT JOIN ticket_closures c ON c.ticket_id=t.id
            LEFT JOIN ticket_catalog p ON p.id=t.portfolio_id
            LEFT JOIN ticket_catalog q ON q.id=t.queue_id
            LEFT JOIN ticket_catalog s ON s.id=t.status_id
            LEFT JOIN app_users u ON u.id=t.assignee_id
            LEFT JOIN ticket_catalog person ON person.kind='collaborator' AND person.active
                AND lower(person.email)=lower(t.sender_email)
            LEFT JOIN ticket_catalog a ON a.id=person.area_id
            WHERE {ReportingQueries.ReceiptFilter}
            ORDER BY t.received_at, t.gmail_message_id, t.id
            """);
        command.Parameters.AddWithValue("from", period.From);
        command.Parameters.AddWithValue("until", period.Until.AddDays(1));
        command.Parameters.AddWithValue("requirements", selection.Contains(IndexByKey["requirements"]));
        await using (var reader = await command.ExecuteReaderAsync(ct))
        {
            while (await reader.ReadAsync(ct))
            {
                if (row > SheetRowLimit)
                {
                    FinishSheet(sheet, header, row - 1, columns.Length);
                    sheet = AddSheet(workbook, ++page, columns, header);
                    row = header + 1;
                }
                for (var i = 0; i < selection.Length; i++)
                    WriteCell(sheet.Cell(row, i + 1), reader, selection[i], columns[i].Format);
                row++;
            }
        }
        FinishSheet(sheet, header, row - 1, columns.Length);
        ct.ThrowIfCancellationRequested();
        var result = new MemoryStream();
        try
        {
            workbook.SaveAs(result);
            result.Position = 0;
            return result;
        }
        catch
        {
            result.Dispose();
            throw;
        }
    }

    private static IXLWorksheet AddSheet(XLWorkbook workbook, int page, ExportColumn[] columns, int header)
    {
        var sheet = workbook.Worksheets.Add(page == 1 ? "Tickets" : $"Tickets {page}");
        sheet.Style.Font.FontName = "Calibri";
        sheet.Style.Font.FontSize = 10;
        sheet.Style.Alignment.Vertical = XLAlignmentVerticalValues.Center;

        for (var i = 0; i < columns.Length; i++)
        {
            var column = columns[i];
            var xlColumn = sheet.Column(i + 1);
            xlColumn.Width = column.Width;
            if (column.Format == ExportFormat.Date)
                xlColumn.Style.NumberFormat.Format = "dd/mm/yyyy hh:mm";
            if (column.Format == ExportFormat.Duration)
                xlColumn.Style.NumberFormat.Format = "[h]:mm:ss";
            if (column.Key is "requirements" or "notes")
                xlColumn.Style.Alignment.WrapText = true;
            sheet.Cell(header, i + 1).SetValue(column.Label);
        }
        var headings = sheet.Range(header, 1, header, columns.Length);
        headings.Style.Font.Bold = true;
        headings.Style.Fill.BackgroundColor = XLColor.FromHtml("#E1EBF1");
        headings.Style.Alignment.WrapText = true;
        sheet.Row(header).Height = 24;
        sheet.SheetView.FreezeRows(header);

        if (header == 2)
            AddHoursBands(sheet, columns);
        return sheet;
    }

    private static void AddHoursBands(IXLWorksheet sheet, ExportColumn[] columns)
    {
        for (var start = 0; start < columns.Length; start++)
        {
            if (!columns[start].Hours)
                continue;
            var end = start;
            while (end + 1 < columns.Length && columns[end + 1].Hours)
                end++;
            var band = sheet.Range(1, start + 1, 1, end + 1);
            if (end > start)
                band.Merge();
            band.FirstCell().SetValue("HORAS");
            band.Style.Font.Bold = true;
            band.Style.Fill.BackgroundColor = XLColor.FromHtml("#C6DAE7");
            band.Style.Alignment.Horizontal = XLAlignmentHorizontalValues.Center;
            start = end;
        }
    }

    private static void FinishSheet(IXLWorksheet sheet, int header, int lastRow, int columns)
    {
        sheet.Range(header, 1, lastRow, columns).SetAutoFilter();
        sheet.PageSetup.PageOrientation = XLPageOrientation.Landscape;
        sheet.PageSetup.PrintAreas.Add(sheet.Range(1, 1, lastRow, columns).RangeAddress.ToStringRelative());
        sheet.PageSetup.SetRowsToRepeatAtTop(1, header);
    }

    private static void WriteCell(IXLCell cell, NpgsqlDataReader reader, int ordinal, ExportFormat format)
    {
        if (reader.IsDBNull(ordinal))
            return;
        switch (format)
        {
            case ExportFormat.Date:
                cell.SetValue(reader.GetDateTime(ordinal));
                break;
            case ExportFormat.Duration:
                cell.SetValue((double)reader.GetDecimal(ordinal));
                break;
            case ExportFormat.MonthlyNumber:
                cell.SetValue(Months[reader.GetInt32(Columns.Count) - 1] +
                    reader.GetInt64(ordinal).ToString("D3", CultureInfo.InvariantCulture));
                break;
            case ExportFormat.AnnualNumber:
                cell.SetValue(reader.GetInt64(ordinal).ToString("D5", CultureInfo.InvariantCulture));
                break;
            default:
                cell.SetValue(CleanText(reader.GetString(ordinal)));
                break;
        }
    }

    private static string CleanText(string value)
    {
        const string suffix = "…";
        var text = new StringBuilder(Math.Min(value.Length, CellTextLimit));
        var lineBreaks = 0;
        foreach (var rune in value.Replace("\r\n", "\n", StringComparison.Ordinal).Replace('\r', '\n').EnumerateRunes())
        {
            if (rune.Value is < 32 and not (9 or 10 or 13) or 0xFFFE or 0xFFFF)
                continue;
            if (text.Length + rune.Utf16SequenceLength > CellTextLimit)
            {
                if (text.Length == CellTextLimit)
                {
                    var remove = char.IsLowSurrogate(text[^1]) ? 2 : 1;
                    text.Length -= remove;
                }
                text.Append(suffix);
                break;
            }
            text.Append(rune.Value == '\n' && ++lineBreaks > CellLineBreakLimit ? " " : rune.ToString());
        }
        return text.ToString();
    }
}
