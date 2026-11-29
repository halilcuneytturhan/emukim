#!/usr/bin/env bash
# Migration'ları geçici bir PostgreSQL kümesinde uygular ve SQL testlerini çalıştırır.
set -euo pipefail
cd "$(dirname "$0")/../.."
PGBIN=${PGBIN:-/usr/lib/postgresql/16/bin}
DIR=$(mktemp -d)
trap '"$PGBIN/pg_ctl" -D "$DIR/data" stop -m immediate >/dev/null 2>&1 || true; rm -rf "$DIR"' EXIT
RUNAS=""
if [ "$(id -u)" = "0" ]; then chown -R postgres "$DIR"; RUNAS="runuser -u postgres --"; fi
$RUNAS "$PGBIN/initdb" -D "$DIR/data" -A trust -U postgres -E UTF8 --locale=C.UTF-8 >/dev/null
$RUNAS "$PGBIN/pg_ctl" -D "$DIR/data" -o "-k $DIR -p 54329 -c listen_addresses=''" -l "$DIR/log" start >/dev/null
export PGHOST=$DIR PGPORT=54329 PGUSER=postgres
psql -q -v ON_ERROR_STOP=1 -d postgres -f supabase/tests/00_local_stub.sql
for f in supabase/migrations/*.sql; do psql -q -v ON_ERROR_STOP=1 -d postgres -f "$f"; done
for f in supabase/tests/[1-9]*.sql; do echo "== $f"; psql -q -v ON_ERROR_STOP=1 -d postgres -f "$f"; done
echo "TÜM SQL TESTLERİ GEÇTİ"
