#!/usr/bin/env bash
# Applies every migration to a throwaway local database and runs the checks.
# Needs a local PostgreSQL you can create databases on (uses the usual PG* vars).
set -euo pipefail
cd "$(dirname "$0")/.."
DB="unisphere_test_$$"
createdb "$DB"
trap 'dropdb --if-exists "$DB"' EXIT
run() { PGOPTIONS='--client-min-messages=error' psql -X -q -v ON_ERROR_STOP=1 -d "$DB" -f "$1"; }
run tests/00_supabase_stub.sql
if [[ "${1:-}" == "--full-setup" ]]; then
  run full_setup.sql
else
  for f in migrations/*.sql; do run "$f"; done
fi
# Migrations must be safe to run twice.
run migrations/20261231000009_social_2_0.sql
psql -X -q -t -A -d "$DB" -f tests/social_2_0_test.sql 2>&1 | sed -n 's/^.*NOTICE:  //p; /ERROR/p; /passed/p'
