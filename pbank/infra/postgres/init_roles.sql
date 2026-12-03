-- PBank PostgreSQL 17 Least-Privilege Role Separation
-- Enforces that the runtime API role (`pbank_runtime`) NEVER has `SUPERUSER` or `BYPASSRLS`
-- so Row-Level Security policies cannot be bypassed even under application bugs.

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'pbank_runtime') THEN
        CREATE ROLE pbank_runtime LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOBYPASSRLS;
    END IF;
END
$$;

GRANT USAGE ON SCHEMA public TO pbank_runtime;
GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA public TO pbank_runtime;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO pbank_runtime;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT SELECT, INSERT, UPDATE ON TABLES TO pbank_runtime;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT USAGE, SELECT ON SEQUENCES TO pbank_runtime;
