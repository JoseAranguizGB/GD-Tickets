-- Registra el cierre y congela los insumos del cálculo SLA para preservar resultados históricos.
BEGIN;

ALTER TABLE gmail_tickets
    ADD COLUMN IF NOT EXISTS solved_at timestamptz,
    ADD COLUMN IF NOT EXISTS break_start timestamptz,
    ADD COLUMN IF NOT EXISTS break_end timestamptz,
    ADD COLUMN IF NOT EXISTS break_note text NOT NULL DEFAULT '';

CREATE TABLE IF NOT EXISTS ticket_closures (
    ticket_id uuid PRIMARY KEY REFERENCES gmail_tickets(id),
    closed_at timestamptz NOT NULL,
    confirmed_at timestamptz NOT NULL DEFAULT now(),
    confirmed_by uuid NOT NULL REFERENCES app_users(id),
    service_id uuid NOT NULL REFERENCES ticket_catalog(id),
    service_name text NOT NULL,
    target_minutes integer NOT NULL CHECK (target_minutes > 0),
    elapsed_seconds numeric NOT NULL CHECK (elapsed_seconds >= 0),
    met_sla boolean NOT NULL,
    calendar_snapshot jsonb NOT NULL,
    CHECK (met_sla = (elapsed_seconds <= target_minutes::numeric * 60))
);

COMMIT;
