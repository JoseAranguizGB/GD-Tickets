-- Habilita estados de catálogo, responsables seleccionables y reglas de calendario sin datos iniciales.
BEGIN;
ALTER TABLE ticket_catalog DROP CONSTRAINT IF EXISTS ticket_catalog_kind_check;
ALTER TABLE ticket_catalog ADD CONSTRAINT ticket_catalog_kind_check
    CHECK (kind IN ('service','queue','area','collaborator','status'));
ALTER TABLE gmail_tickets ADD COLUMN IF NOT EXISTS status_id uuid REFERENCES ticket_catalog(id);
ALTER TABLE app_users ADD COLUMN IF NOT EXISTS can_be_assigned boolean NOT NULL DEFAULT false;

CREATE TABLE IF NOT EXISTS work_calendar_rules (
    id uuid PRIMARY KEY,
    weekday integer CHECK (weekday BETWEEN 1 AND 7),
    local_date date,
    active boolean NOT NULL,
    closed boolean NOT NULL,
    opens_at time,
    closes_at time,
    description text NOT NULL,
    CHECK ((weekday IS NULL) <> (local_date IS NULL)),
    CHECK ((closed AND opens_at IS NULL AND closes_at IS NULL) OR
           (NOT closed AND opens_at IS NOT NULL AND closes_at IS NOT NULL AND opens_at < closes_at))
);
CREATE UNIQUE INDEX IF NOT EXISTS work_calendar_weekday_idx ON work_calendar_rules(weekday) WHERE weekday IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS work_calendar_date_idx ON work_calendar_rules(local_date) WHERE local_date IS NOT NULL;
COMMIT;
