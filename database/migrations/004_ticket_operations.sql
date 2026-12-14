-- Agrega catálogos y datos operativos sin cambiar el correo original.
BEGIN;

CREATE TABLE IF NOT EXISTS ticket_catalog (
    id uuid PRIMARY KEY,
    kind text NOT NULL CHECK (kind IN ('service', 'queue', 'area', 'collaborator')),
    name text NOT NULL,
    active boolean NOT NULL DEFAULT true,
    detail text NOT NULL DEFAULT '',
    category text NOT NULL DEFAULT '',
    contact_minutes integer,
    diagnosis_minutes integer,
    solution_minutes integer,
    sla_days integer,
    surname text NOT NULL DEFAULT '',
    rut text NOT NULL DEFAULT '',
    email text,
    area_id uuid REFERENCES ticket_catalog(id),
    CHECK (contact_minutes >= 0 AND diagnosis_minutes >= 0 AND solution_minutes > 0 AND sla_days >= 0),
    CHECK ((kind = 'collaborator') = (email IS NOT NULL))
);
CREATE UNIQUE INDEX IF NOT EXISTS ticket_catalog_email_idx ON ticket_catalog (lower(email))
    WHERE kind = 'collaborator';
CREATE INDEX IF NOT EXISTS ticket_catalog_kind_idx ON ticket_catalog (kind, name);

ALTER TABLE gmail_tickets
    ADD COLUMN IF NOT EXISTS title text,
    ADD COLUMN IF NOT EXISTS requirements text,
    ADD COLUMN IF NOT EXISTS notes text NOT NULL DEFAULT '',
    ADD COLUMN IF NOT EXISTS status text NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'pending', 'in_progress')),
    ADD COLUMN IF NOT EXISTS portfolio_id uuid REFERENCES ticket_catalog(id),
    ADD COLUMN IF NOT EXISTS queue_id uuid REFERENCES ticket_catalog(id),
    ADD COLUMN IF NOT EXISTS assignee_id uuid REFERENCES app_users(id),
    ADD COLUMN IF NOT EXISTS contacted_at timestamptz,
    ADD COLUMN IF NOT EXISTS started_at timestamptz,
    ADD COLUMN IF NOT EXISTS revision integer NOT NULL DEFAULT 0;

CREATE TABLE IF NOT EXISTS ticket_links (
    ticket_a uuid NOT NULL REFERENCES gmail_tickets(id),
    ticket_b uuid NOT NULL REFERENCES gmail_tickets(id),
    CHECK (ticket_a < ticket_b),
    PRIMARY KEY (ticket_a, ticket_b)
);
CREATE INDEX IF NOT EXISTS ticket_links_b_idx ON ticket_links (ticket_b);

CREATE TABLE IF NOT EXISTS ticket_operations_audit (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    actor_id uuid NOT NULL REFERENCES app_users(id),
    entity text NOT NULL,
    entity_id uuid NOT NULL,
    action text NOT NULL,
    before_value jsonb,
    after_value jsonb,
    occurred_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ticket_operations_audit_entity_idx
    ON ticket_operations_audit (entity, entity_id, id DESC);

CREATE OR REPLACE VIEW ticket_numbering AS
SELECT id,
    extract(month from local_received)::integer AS received_month,
    row_number() OVER (PARTITION BY date_trunc('month', local_received)
        ORDER BY received_at, gmail_message_id, id) AS monthly_number,
    row_number() OVER (PARTITION BY date_trunc('year', local_received)
        ORDER BY received_at, gmail_message_id, id) AS annual_number
FROM (
    SELECT id, gmail_message_id, received_at, received_at AT TIME ZONE 'America/Santiago' AS local_received
    FROM gmail_tickets
) AS source;

INSERT INTO ticket_catalog (id, kind, name)
VALUES ('00000000-0000-0000-0000-000000000001', 'queue', 'SOPORTE TI')
ON CONFLICT DO NOTHING;

COMMIT;
