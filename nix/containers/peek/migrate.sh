#!/usr/bin/env bash
# Applies unapplied Peek SQL migrations in filename order against PostgreSQL.
# Mirrors upstream docs/DEPLOYMENT.md: each file runs in a single transaction
# with lock_timeout = 4s and records itself in public.applied_migrations.
set -euo pipefail

MIGRATIONS_DIR="${MIGRATIONS_DIR:-/share/peek/supabase/migrations}"

list_only=0
if [ "$#" -eq 1 ] && [ "$1" = "--list" ]; then
  list_only=1
elif [ "$#" -gt 0 ]; then
  echo "Usage: peek-migrate [--list]" >&2
  exit 1
fi

if [ "$list_only" -eq 0 ]; then
  : "${DATABASE_URL:?DATABASE_URL is required}"
fi

if [ ! -d "$MIGRATIONS_DIR" ]; then
  echo "Migrations directory does not exist: $MIGRATIONS_DIR" >&2
  exit 1
fi

# Follow symlinks (-L): Nix OCI images populate /share/... with symlinks into
# /nix/store, and Kubernetes ConfigMap/Projected mounts use symlinks as well.
migration_list="$(find -L "$MIGRATIONS_DIR" -maxdepth 1 -type f -name '*.sql' | LC_ALL=C sort)"
if [ -z "$migration_list" ]; then
  echo "No .sql migration files found in $MIGRATIONS_DIR" >&2
  exit 1
fi
mapfile -t migration_files <<<"$migration_list"

if [ "$list_only" -eq 1 ]; then
  printf '%s\n' "${migration_files[@]}"
  exit 0
fi

echo "Waiting for PostgreSQL and GoTrue auth schema migrations..."
retry --times=60 --delay=2 -- psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -q -c "
  DO \$\$
  BEGIN
    IF NOT (
      to_regclass('auth.users') IS NOT NULL
      AND to_regclass('auth.sessions') IS NOT NULL
      AND to_regprocedure('auth.jwt()') IS NOT NULL
      AND EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_schema = 'auth'
          AND table_name = 'users'
          AND column_name = 'is_anonymous'
      )
    ) THEN
      RAISE EXCEPTION 'GoTrue auth schema is not ready yet';
    END IF;
  END
  \$\$;
"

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

# Load already-applied migrations in a single query instead of spawning psql per file.
declare -A applied=()
fresh_db=1
if [ "$(psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -Atq -c "SELECT to_regclass('public.applied_migrations') IS NOT NULL;")" = "t" ]; then
  fresh_db=0
  while IFS= read -r name; do
    [ -n "$name" ] && applied["$name"]=1
  done < <(psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -Atq -c "SELECT name FROM public.applied_migrations;")
fi

applied_count=0
skipped_after=0

for file in "${migration_files[@]}"; do
  name="$(basename "$file" .sql)"

  if [[ -n ${applied[$name]:-} ]]; then
    continue
  fi

  first_line="$(head -n 1 "$file")"
  if [ "$first_line" = "-- After its server." ] && [ "$fresh_db" -eq 0 ]; then
    echo "NOTICE: skipping post-deploy migration '$name' (-- After its server.); apply after rollout if needed"
    skipped_after=$((skipped_after + 1))
    continue
  fi

  echo "Applying migration: $name"
  {
    echo "BEGIN;"
    echo "SET LOCAL lock_timeout = '4s';"
    cat "$file"
    echo ""
    echo "COMMIT;"
  } | psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 >/dev/null

  applied["$name"]=1
  applied_count=$((applied_count + 1))
done

if [ "$applied_count" -gt 0 ]; then
  psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -q -c "NOTIFY pgrst, 'reload schema';"
fi

echo "Migrations complete: total=${#migration_files[@]} applied=$applied_count skipped_post_deploy=$skipped_after"
