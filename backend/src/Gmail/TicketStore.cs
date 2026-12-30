// Guarda los tickets de Gmail y recupera sus metadatos y adjuntos.
using Npgsql;

internal sealed record TicketPreview(Guid Id, DateTime ReceivedAt, string SenderName, string SenderEmail, string Subject,
    int Month, long MonthlyNumber, long AnnualNumber);
internal sealed record TicketFileInfo(Guid Id, string Name);
internal sealed record TicketDetail(TicketPreview Ticket, string Body, List<TicketFileInfo> Files);

internal sealed class TicketStore(NpgsqlDataSource database) : IGmailIntakeStore
{
    public async Task<bool> ExistsAsync(string mailbox, string threadId, CancellationToken ct)
    {
        await using var query = database.CreateCommand("""
            SELECT EXISTS (SELECT 1 FROM gmail_tickets WHERE mailbox = @mailbox AND gmail_thread_id = @thread)
            """);
        query.Parameters.AddWithValue("mailbox", mailbox);
        query.Parameters.AddWithValue("thread", threadId);
        return await query.ExecuteScalarAsync(ct) is true;
    }

    public async Task<bool> SaveAsync(string mailbox, IncomingMail mail, CancellationToken ct)
    {
        await using var connection = await database.OpenConnectionAsync(ct);
        await using var transaction = await connection.BeginTransactionAsync(ct);
        var id = Guid.NewGuid();
        await using var insert = new NpgsqlCommand("""
            INSERT INTO gmail_tickets (id, mailbox, gmail_message_id, gmail_thread_id, received_at,
                sender_name, sender_email, subject, body_text, raw_message)
            VALUES (@id, @mailbox, @message, @thread, @received, @sender_name, @sender_email, @subject, @body, @raw)
            ON CONFLICT DO NOTHING
            """, connection, transaction);
        insert.Parameters.AddWithValue("id", id);
        insert.Parameters.AddWithValue("mailbox", mailbox);
        insert.Parameters.AddWithValue("message", mail.MessageId);
        insert.Parameters.AddWithValue("thread", mail.ThreadId);
        insert.Parameters.AddWithValue("received", mail.ReceivedAt);
        insert.Parameters.AddWithValue("sender_name", mail.SenderName);
        insert.Parameters.AddWithValue("sender_email", mail.SenderEmail);
        insert.Parameters.AddWithValue("subject", mail.Subject);
        insert.Parameters.AddWithValue("body", mail.Text);
        insert.Parameters.AddWithValue("raw", mail.Raw);
        if (await insert.ExecuteNonQueryAsync(ct) == 0)
            return false;

        foreach (var file in mail.Files)
        {
            await using var insertFile = new NpgsqlCommand("""
                INSERT INTO gmail_ticket_files (id, ticket_id, file_name, content) VALUES (@id, @ticket, @name, @content)
                """, connection, transaction);
            insertFile.Parameters.AddWithValue("id", Guid.NewGuid());
            insertFile.Parameters.AddWithValue("ticket", id);
            insertFile.Parameters.AddWithValue("name", file.Name);
            insertFile.Parameters.AddWithValue("content", file.Bytes);
            await insertFile.ExecuteNonQueryAsync(ct);
        }
        await transaction.CommitAsync(ct);
        return true;
    }

    public async Task<List<TicketPreview>> ListAsync(int offset, CancellationToken ct, string query = "")
    {
        await using var command = database.CreateCommand("""
            SELECT ticket.id, received_at, sender_name, sender_email, COALESCE(title,subject),
                received_month, monthly_number, annual_number
            FROM gmail_tickets AS ticket JOIN ticket_numbering AS numbering ON numbering.id=ticket.id
            WHERE @query='' OR position(lower(@query) in lower(COALESCE(title,subject)))>0
                OR position(lower(@query) in lower(sender_email))>0
                OR annual_number::text = ltrim(@query,'0')
            ORDER BY received_at DESC, gmail_message_id DESC, ticket.id DESC LIMIT 50 OFFSET @offset
            """);
        command.Parameters.AddWithValue("offset", offset);
        command.Parameters.AddWithValue("query", query);
        await using var reader = await command.ExecuteReaderAsync(ct);
        List<TicketPreview> output = [];
        while (await reader.ReadAsync(ct))
            output.Add(ReadPreview(reader));
        return output;
    }

    public async Task<TicketDetail?> GetAsync(Guid id, CancellationToken ct)
    {
        await using var command = database.CreateCommand("""
            SELECT ticket.id, received_at, sender_name, sender_email, subject,
                received_month, monthly_number, annual_number, body_text
            FROM gmail_tickets AS ticket JOIN ticket_numbering AS numbering ON numbering.id=ticket.id
            WHERE ticket.id = @id;
            SELECT id, file_name FROM gmail_ticket_files WHERE ticket_id = @id ORDER BY file_name, id;
            """);
        command.Parameters.AddWithValue("id", id);
        await using var reader = await command.ExecuteReaderAsync(ct);
        if (!await reader.ReadAsync(ct))
            return null;
        var result = new TicketDetail(ReadPreview(reader), reader.GetString(8), []);
        await reader.NextResultAsync(ct);
        while (await reader.ReadAsync(ct))
            result.Files.Add(new TicketFileInfo(reader.GetGuid(0), reader.GetString(1)));
        return result;
    }

    public async Task<MailFile?> GetFileAsync(Guid ticket, Guid file, CancellationToken ct)
    {
        await using var command = database.CreateCommand("""
            SELECT file_name, content FROM gmail_ticket_files WHERE ticket_id = @ticket AND id = @file
            """);
        command.Parameters.AddWithValue("ticket", ticket);
        command.Parameters.AddWithValue("file", file);
        await using var reader = await command.ExecuteReaderAsync(ct);
        return await reader.ReadAsync(ct) ? new MailFile(reader.GetString(0), reader.GetFieldValue<byte[]>(1)) : null;
    }

    private static TicketPreview ReadPreview(NpgsqlDataReader reader) =>
        new(reader.GetGuid(0), reader.GetDateTime(1), reader.GetString(2), reader.GetString(3), reader.GetString(4), reader.GetInt32(5), reader.GetInt64(6), reader.GetInt64(7));
}
