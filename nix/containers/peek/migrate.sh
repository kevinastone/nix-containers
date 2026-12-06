#!/usr/bin/env bash
# Applies unapplied Peek SQL migrations in filename order against PostgreSQL.
# Mirrors upstream docs/DEPLOYMENT.md: each file runs in a single transaction
# with lock_timeout = 4s and records itself in public.applied_migrations.
set -euo pipefail

: "${DATABASE_URL:?DATABASE_URL is required}"
MIGRATIONS_DIR="${MIGRATIONS_DIR:-${PEEK_MIGRATIONS_DIR:-/share/peek/supabase/migrations}}"

echo "Waiting for PostgreSQL and GoTrue auth schema migrations..."
for i in $(seq 1 60); do
  ready="$(
    psql "$DATABASE_URL" -X -Atq -c "
      SELECT
        to_regclass('auth.users') IS NOT NULL
        AND to_regclass('auth.sessions') IS NOT NULL
        AND to_regprocedure('auth.jwt()') IS NOT NULL
        AND EXISTS (
          SELECT 1
          FROM information_schema.columns
          WHERE table_schema = 'auth'
            AND table_name = 'users'
            AND column_name = 'is_anonymous'
        );
    " 2>/dev/null || true
  )"
  if [ "$ready" = "t" ]; then
    break
  fi
  if [ "$i" -eq 60 ]; then
    echo "Timed out waiting for GoTrue auth schema (ensure GoTrue is running)" >&2
    exit 1
  fi
  sleep 2
done

has_tracking_table() {
  psql "$DATABASE_URL" -X -Atq -c "SELECT to_regclass('public.applied_migrations');" | grep -qx 'public.applied_migrations'
}

is_applied() {
  local name="$1"
  psql "$DATABASE_URL" -X -Atq -v name="$name" \
    -c "SELECT 1 FROM public.applied_migrations WHERE name = :'name';" | grep -qx '1'
}

apply_file() {
  local file="$1"
  local name="$2"
  echo "Applying migration: $name"
  {
    echo "BEGIN;"
    echo "SET LOCAL lock_timeout = '4s';"
    cat "$file"
    echo ""
    echo "COMMIT;"
  } | psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 >/dev/null
}

# Serialize concurrent replica startups using a session-level advisory lock
# held open for the lifetime of this script.
coproc LOCK_DB {
  psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -Atq
}
cleanup() {
  printf '\\q\n' 1>&"${LOCK_DB[1]}" 2>/dev/null || true
  # shellcheck disable=SC2154
  wait "$LOCK_DB_PID" 2>/dev/null || true
}
trap cleanup EXIT
printf "SELECT pg_advisory_lock(88421901), 'locked';\n" 1>&"${LOCK_DB[1]}"
IFS= read -r lock_ack <&"${LOCK_DB[0]}"
if [ "$lock_ack" != "|locked" ]; then
  echo "Failed to acquire migration advisory lock" >&2
  exit 1
fi

applied_count=0
skipped_after=0
fresh_db=1
tracking_ready=0
if has_tracking_table; then
  fresh_db=0
  tracking_ready=1
fi

while IFS= read -r file; do
  name="$(basename "$file" .sql)"

  if [ "$tracking_ready" -eq 1 ]; then
    if is_applied "$name"; then
      continue
    fi
  fi

  first_line="$(head -n 1 "$file")"
  if [ "$first_line" = "-- After its server." ] && [ "$fresh_db" -eq 0 ]; then
    echo "NOTICE: skipping post-deploy migration '$name' (-- After its server.); apply after rollout if needed"
    skipped_after=$((skipped_after + 1))
    continue
  fi

  apply_file "$file" "$name"
  applied_count=$((applied_count + 1))

  if [ "$tracking_ready" -eq 0 ] && has_tracking_table; then
    tracking_ready=1
  fi
done < <(find "$MIGRATIONS_DIR" -maxdepth 1 -type f -name '*.sql' | sort)

if [ "$applied_count" -gt 0 ]; then
  psql "$DATABASE_URL" -X -q -c "NOTIFY pgrst, 'reload schema';"
fi

echo "Migrations complete: applied=$applied_count skipped_post_deploy=$skipped_after"
