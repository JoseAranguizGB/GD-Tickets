-- Agrega credenciales temporales, permisos y detalle de auditoría de administración.
BEGIN;

ALTER TABLE app_users ADD COLUMN IF NOT EXISTS temporary_password_until timestamptz;
ALTER TABLE app_users ADD COLUMN IF NOT EXISTS permissions text[] NOT NULL DEFAULT '{}';

ALTER TABLE access_events ADD COLUMN IF NOT EXISTS target_user_id uuid REFERENCES app_users(id);
ALTER TABLE access_events ADD COLUMN IF NOT EXISTS before_value jsonb;
ALTER TABLE access_events ADD COLUMN IF NOT EXISTS after_value jsonb;

COMMIT;
