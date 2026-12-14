// Applies unapplied Peek SQL migrations in filename order against PostgreSQL.
// Mirrors upstream docs/DEPLOYMENT.md: each file runs in a single transaction
// with lock_timeout = 4s and records itself in public.applied_migrations.

import { spawnSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

const ADVISORY_LOCK_ID = 88421901;

const GOTRUE_READY_SQL = `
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
`;

function discoverMigrations(migrationsDir) {
  let realDir;
  try {
    realDir = fs.realpathSync(migrationsDir);
    if (!fs.statSync(realDir).isDirectory()) {
      throw new Error("not a directory");
    }
  } catch {
    console.error(`Migrations directory does not exist: ${migrationsDir}`);
    process.exit(1);
  }

  const files = fs
    .readdirSync(realDir)
    .filter((name) => name.endsWith(".sql"))
    .map((name) => path.join(realDir, name))
    .filter((fullPath) => {
      try {
        return fs.statSync(fullPath).isFile();
      } catch {
        return false;
      }
    })
    .sort();

  if (files.length === 0) {
    console.error(`No .sql migration files found in ${migrationsDir}`);
    process.exit(1);
  }

  return files;
}

async function waitForGotrue(databaseUrl, attempts = 60, delayMs = 2000) {
  console.log("Waiting for PostgreSQL and GoTrue auth schema migrations...");
  for (let attempt = 1; attempt <= attempts; attempt++) {
    const res = spawnSync(
      "psql",
      [databaseUrl, "-X", "-v", "ON_ERROR_STOP=1", "-q", "-c", GOTRUE_READY_SQL],
      { encoding: "utf8" },
    );
    if (res.status === 0) {
      return;
    }
    if (attempt >= attempts) {
      const detail = (res.stderr || "").trim();
      console.error(
        `Timed out waiting for PostgreSQL / GoTrue auth schema after ${attempts} attempts: ${detail}`,
      );
      process.exit(1);
    }
    await new Promise((resolve) => setTimeout(resolve, delayMs));
  }
}

function sqlQuote(value) {
  return `'${value.replaceAll("'", "''")}'`;
}

function buildMigrationScript(files) {
  const total = files.length;

  const header = [
    "\\set ON_ERROR_STOP on",
    `SELECT pg_advisory_lock(${ADVISORY_LOCK_ID}) \\g /dev/null`,
    "CREATE TEMP TABLE _peek_migrate_state (",
    "  fresh_db boolean NOT NULL,",
    "  applied_count integer NOT NULL DEFAULT 0,",
    "  skipped_after integer NOT NULL DEFAULT 0",
    ");",
    "CREATE TEMP TABLE _peek_migrate_applied (name text PRIMARY KEY);",
    "DO $$",
    "BEGIN",
    "  IF to_regclass('public.applied_migrations') IS NOT NULL THEN",
    "    INSERT INTO _peek_migrate_state (fresh_db) VALUES (false);",
    "    INSERT INTO _peek_migrate_applied (name)",
    "    SELECT name FROM public.applied_migrations;",
    "  ELSE",
    "    INSERT INTO _peek_migrate_state (fresh_db) VALUES (true);",
    "  END IF;",
    "END",
    "$$;",
    "SELECT fresh_db FROM _peek_migrate_state \\gset",
  ];

  const steps = files.map((file) => {
    const name = path.basename(file, ".sql");
    const nameSql = sqlQuote(name);
    const content = fs.readFileSync(file, "utf8");
    const firstLine = content.split(/\r?\n/, 1)[0] ?? "";
    const isPostDeploy = firstLine === "-- After its server.";
    const pathSql = sqlQuote(fs.realpathSync(file));

    const applyBlock = [
      `\\echo Applying migration: ${name}`,
      "\\o /dev/null",
      "BEGIN;",
      "SET LOCAL lock_timeout = '4s';",
      `\\set migration_file ${pathSql}`,
      "\\i :migration_file",
      "COMMIT;",
      "\\o",
      "RESET ALL;",
      "UPDATE _peek_migrate_state SET applied_count = applied_count + 1;",
    ];

    const inner = isPostDeploy
      ? [
          "\\if :fresh_db",
          ...applyBlock,
          "\\else",
          `\\echo NOTICE: skipping post-deploy migration '${name}' (-- After its server.); apply after rollout if needed`,
          "UPDATE _peek_migrate_state SET skipped_after = skipped_after + 1;",
          "\\endif",
        ]
      : applyBlock;

    return [
      `SELECT EXISTS (SELECT 1 FROM _peek_migrate_applied WHERE name = ${nameSql}) AS already_applied \\gset`,
      "\\if :already_applied",
      "\\else",
      ...inner,
      "\\endif",
    ].join("\n");
  });

  const footer = [
    "SELECT (applied_count > 0) AS should_reload FROM _peek_migrate_state \\gset",
    "\\if :should_reload",
    "  NOTIFY pgrst, 'reload schema';",
    "\\endif",
    "\\pset format unaligned",
    "\\pset tuples_only on",
    `SELECT 'Migrations complete: total=${total} applied=' || applied_count || ' skipped_post_deploy=' || skipped_after FROM _peek_migrate_state;`,
  ];

  return [...header, ...steps, ...footer].join("\n");
}

async function main() {
  const listOnly = process.argv.includes("--list");
  const migrationsDir = process.env.MIGRATIONS_DIR || "/share/peek/supabase/migrations";

  if (!listOnly && !process.env.DATABASE_URL) {
    console.error("DATABASE_URL is required");
    process.exit(1);
  }

  const migrationFiles = discoverMigrations(migrationsDir);

  if (listOnly) {
    for (const file of migrationFiles) {
      console.log(file);
    }
    return;
  }

  const databaseUrl = process.env.DATABASE_URL;
  await waitForGotrue(databaseUrl);

  const script = buildMigrationScript(migrationFiles);
  const res = spawnSync("psql", [databaseUrl, "-X", "-v", "ON_ERROR_STOP=1", "-q"], {
    input: script,
    stdio: ["pipe", "inherit", "inherit"],
  });
  process.exit(res.status ?? 1);
}

main();
