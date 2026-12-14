-- Persiste el correo inicial de cada conversación y sus archivos en una transacción.
BEGIN;
CREATE TABLE IF NOT EXISTS gmail_tickets (
    id uuid PRIMARY KEY,
    mailbox text NOT NULL,
    gmail_message_id text NOT NULL,
    gmail_thread_id text NOT NULL,
    received_at timestamptz NOT NULL,
    sender_name text NOT NULL,
    sender_email text NOT NULL,
    subject text NOT NULL,
    body_text text NOT NULL,
    raw_message bytea NOT NULL,
    UNIQUE (mailbox, gmail_message_id),
    UNIQUE (mailbox, gmail_thread_id)
);
CREATE INDEX IF NOT EXISTS gmail_tickets_received_idx ON gmail_tickets (received_at DESC, id DESC);
CREATE TABLE IF NOT EXISTS gmail_ticket_files (
    id uuid PRIMARY KEY,
    ticket_id uuid NOT NULL REFERENCES gmail_tickets(id),
    file_name text NOT NULL,
    content bytea NOT NULL
);
CREATE INDEX IF NOT EXISTS gmail_ticket_files_ticket_idx ON gmail_ticket_files (ticket_id);
COMMIT;
