# Applies unapplied Peek SQL migrations in filename order against PostgreSQL.
# Mirrors upstream docs/DEPLOYMENT.md: each file runs in a single transaction
# with lock_timeout = 4s and records itself in public.applied_migrations.

const ADVISORY_LOCK_ID = 88421901

const GOTRUE_READY_SQL = "
  DO $$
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
  $$;
"

# Discover .sql migration files in deterministic lexicographic order,
# following symlinks (Nix OCI images populate /share/... with symlinks into
# /nix/store, and Kubernetes ConfigMap/Projected mounts use symlinks as well).
def discover-migrations [migrations_dir: string]: nothing -> list<string> {
    if not ($migrations_dir | path exists) or (($migrations_dir | path expand | path type) != "dir") {
        print -e $"Migrations directory does not exist: ($migrations_dir)"
        exit 1
    }

    let search_dir = if ($migrations_dir | path type) == "symlink" {
        $migrations_dir | path expand
    } else {
        $migrations_dir
    }

    let entries = (
        ls $search_dir
        | where {|entry|
            ($entry.name | str ends-with ".sql") and (($entry.name | path expand | path type) == "file")
        }
    )

    if ($entries | is-empty) {
        print -e $"No .sql migration files found in ($migrations_dir)"
        exit 1
    }

    $entries | get name | sort
}

def wait-for-gotrue [database_url: string, attempts: int = 60, delay: duration = 2sec] {
    print "Waiting for PostgreSQL and GoTrue auth schema migrations..."
    for attempt in 1..$attempts {
        let res = (
            ^psql $database_url -X -v ON_ERROR_STOP=1 -q -c $GOTRUE_READY_SQL
            | complete
        )
        if $res.exit_code == 0 {
            return
        }
        if $attempt >= $attempts {
            let detail = $res.stderr | str trim
            print -e $"Timed out waiting for PostgreSQL / GoTrue auth schema after ($attempts) attempts: ($detail)"
            exit 1
        }
        sleep $delay
    }
}

def sql-quote [value: string]: nothing -> string {
    let escaped = $value | str replace --all "'" "''"
    $"'($escaped)'"
}

# Build a single-session psql script that holds a session-level advisory lock
# across the entire run, checks public.applied_migrations AFTER acquiring the
# lock (so concurrent replica startups serialize cleanly), and runs each
# unapplied migration in its own transaction with lock_timeout = 4s.
def build-migration-script [files: list<string>]: nothing -> string {
    let total = $files | length

    let header = [
        "\\set ON_ERROR_STOP on"
        $"SELECT pg_advisory_lock\(($ADVISORY_LOCK_ID)\) \\g /dev/null"
        "CREATE TEMP TABLE _peek_migrate_state ("
        "  fresh_db boolean NOT NULL,"
        "  applied_count integer NOT NULL DEFAULT 0,"
        "  skipped_after integer NOT NULL DEFAULT 0"
        ");"
        "CREATE TEMP TABLE _peek_migrate_applied (name text PRIMARY KEY);"
        "DO $$"
        "BEGIN"
        "  IF to_regclass('public.applied_migrations') IS NOT NULL THEN"
        "    INSERT INTO _peek_migrate_state (fresh_db) VALUES (false);"
        "    INSERT INTO _peek_migrate_applied (name)"
        "    SELECT name FROM public.applied_migrations;"
        "  ELSE"
        "    INSERT INTO _peek_migrate_state (fresh_db) VALUES (true);"
        "  END IF;"
        "END"
        "$$;"
        "SELECT fresh_db FROM _peek_migrate_state \\gset"
    ]

    let steps = $files | each {|file|
        let name = $file | path parse | get stem
        let name_sql = sql-quote $name
        let first_line = open --raw $file | lines | get -o 0 | default ""
        let is_post_deploy = $first_line == "-- After its server."
        let path_sql = sql-quote ($file | path expand)

        let apply_block = [
            $"\\echo Applying migration: ($name)"
            "\\o /dev/null"
            "BEGIN;"
            "SET LOCAL lock_timeout = '4s';"
            $"\\set migration_file ($path_sql)"
            "\\i :migration_file"
            "COMMIT;"
            "\\o"
            "RESET ALL;"
            "UPDATE _peek_migrate_state SET applied_count = applied_count + 1;"
        ]

        let inner = if $is_post_deploy {
            [
                "\\if :fresh_db"
                ...$apply_block
                "\\else"
                $"\\echo NOTICE: skipping post-deploy migration '($name)' \(-- After its server.\); apply after rollout if needed"
                "UPDATE _peek_migrate_state SET skipped_after = skipped_after + 1;"
                "\\endif"
            ]
        } else {
            $apply_block
        }

        [
            ("SELECT EXISTS (SELECT 1 FROM _peek_migrate_applied WHERE name = " + $name_sql + ") AS already_applied \\gset")
            "\\if :already_applied"
            "\\else"
            ...$inner
            "\\endif"
        ]
        | str join "\n"
    }

    let footer = [
        "SELECT (applied_count > 0) AS should_reload FROM _peek_migrate_state \\gset"
        "\\if :should_reload"
        "  NOTIFY pgrst, 'reload schema';"
        "\\endif"
        "\\pset format unaligned"
        "\\pset tuples_only on"
        $"SELECT 'Migrations complete: total=($total) applied=' || applied_count || ' skipped_post_deploy=' || skipped_after FROM _peek_migrate_state;"
    ]

    [...$header ...$steps ...$footer] | str join "\n"
}

def main [
    --list # Print discovered migration files and exit without connecting to PostgreSQL
] {
    let migrations_dir = $env.MIGRATIONS_DIR? | default "/share/peek/supabase/migrations"

    if not $list {
        let database_url = $env.DATABASE_URL? | default ""
        if $database_url == "" {
            print -e "DATABASE_URL is required"
            exit 1
        }
    }

    let migration_files = discover-migrations $migrations_dir

    if $list {
        $migration_files | each {|f| print $f }
        return
    }

    let database_url = $env.DATABASE_URL
    wait-for-gotrue $database_url

    let script = build-migration-script $migration_files
    $script | ^psql $database_url -X -v ON_ERROR_STOP=1 -q
}
