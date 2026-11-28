#!/usr/bin/env bash
set -Eeuo pipefail

export PGHOST="${PGHOST:-127.0.0.1}"
export PGPORT="${PGPORT:-5432}"
export PGUSER="${PGUSER:-postgres}"
export PGPASSWORD="${PGPASSWORD:-postgres}"
export PGDATABASE="${PGDATABASE:-challenge_test}"

if ! command -v psql >/dev/null 2>&1; then
  echo "psql is required for the isolated PostgreSQL integration suite." >&2
  exit 1
fi

ready=0
for attempt in $(seq 1 45); do
  if pg_isready --host "$PGHOST" --port "$PGPORT" --username "$PGUSER" >/dev/null 2>&1; then
    ready=1
    break
  fi
  sleep 1
done

if [[ "$ready" -ne 1 ]]; then
  echo "PostgreSQL did not become ready within 45 seconds." >&2
  exit 1
fi

echo "Preparing isolated PostgreSQL and minimal Supabase Auth compatibility objects..."
psql --set ON_ERROR_STOP=1 <<'SQL'
CREATE ROLE anon NOLOGIN;
CREATE ROLE authenticated NOLOGIN;
CREATE ROLE service_role NOLOGIN BYPASSRLS;

CREATE SCHEMA auth;
CREATE SCHEMA extensions;

CREATE TABLE auth.users (
  id uuid PRIMARY KEY,
  email text UNIQUE,
  raw_user_meta_data jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

CREATE OR REPLACE FUNCTION auth.uid()
RETURNS uuid
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT NULLIF(
    pg_catalog.current_setting('request.jwt.claim.sub', true),
    ''
  )::uuid;
$function$;

GRANT USAGE ON SCHEMA auth, public TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION auth.uid() TO PUBLIC;
SQL

echo "Applying the complete migration chain to an empty PostgreSQL database..."
while IFS= read -r migration; do
  [[ -n "$migration" ]] || continue
  echo "Applying $migration"
  psql --set ON_ERROR_STOP=1 --file "$migration"
done < <(find supabase/migrations -maxdepth 1 -type f -name '*.sql' -print | LC_ALL=C sort)

echo "Running multi-role RLS, trigger, grant and RPC integration checks..."
psql --set ON_ERROR_STOP=1 --file tests/postgres/security-integration.sql

echo "PostgreSQL migration and security integration suite passed."
