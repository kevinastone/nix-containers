// Applies unapplied Peek SQL migrations in filename order against PostgreSQL.
// Mirrors upstream docs/DEPLOYMENT.md: each file runs in a single transaction
// with lock_timeout = 4s and records itself in public.applied_migrations.

import fs from "node:fs";
import path from "node:path";
import postgres from "postgres";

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
  let searchDir;
  try {
    searchDir = fs.realpathSync(migrationsDir);
    if (!fs.statSync(searchDir).isDirectory()) {
      throw new Error("not a directory");
    }
  } catch {
    console.error(`Migrations directory does not exist: ${migrationsDir}`);
    process.exit(1);
  }

  const files = fs
    .readdirSync(searchDir)
    .filter((name) => name.endsWith(".sql"))
    .map((name) => path.join(searchDir, name))
    .filter((fullPath) => {
      try {
        return fs.statSync(fullPath).isFile();
      } catch {
        return false;
      }
    })
    .sort((a, b) => (a < b ? -1 : a > b ? 1 : 0));

  if (files.length === 0) {
    console.error(`No .sql migration files found in ${migrationsDir}`);
    process.exit(1);
  }

  return files;
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

async function waitForGoTrue(sql, attempts = 60, delayMs = 2000) {
  console.log("Waiting for PostgreSQL and GoTrue auth schema migrations...");
  let lastDetail = "";
  for (let attempt = 1; attempt <= attempts; attempt++) {
    try {
      await sql.unsafe(GOTRUE_READY_SQL);
      return;
    } catch (err) {
      const detail = err instanceof Error ? err.message : String(err);
      if (attempt >= attempts) {
        console.error(
          `Timed out waiting for PostgreSQL / GoTrue auth schema after ${attempts} attempts: ${detail}`,
        );
        process.exit(1);
      }
      if (detail !== lastDetail) {
        console.error(`Waiting (${attempt}/${attempts}): ${detail}`);
        lastDetail = detail;
      }
      await sleep(delayMs);
    }
  }
}

function hasExplicitSsl(databaseUrl) {
  if (process.env.PGSSLMODE) {
    return true;
  }
  try {
    const parsed = new URL(databaseUrl);
    return (
      parsed.searchParams.has("sslmode") || parsed.searchParams.has("ssl")
    );
  } catch {
    return false;
  }
}

async function runMigrations(databaseUrl, migrationFiles) {
  const sql = postgres(databaseUrl, {
    max: 1,
    connect_timeout: 5,
    // Match libpq/psql's default sslmode=prefer when not explicitly configured.
    ...(hasExplicitSsl(databaseUrl) ? {} : { ssl: "prefer" }),
    onnotice: () => {},
  });

  try {
    await waitForGoTrue(sql);

    const conn = await sql.reserve();
    try {
      await conn`SELECT pg_advisory_lock(${ADVISORY_LOCK_ID})`;

      const [{ exists }] =
        await conn`SELECT to_regclass('public.applied_migrations') IS NOT NULL AS exists`;
      const freshDb = !exists;

      const applied = new Set();
      if (!freshDb) {
        const rows = await conn`SELECT name FROM public.applied_migrations`;
        for (const row of rows) {
          applied.add(row.name);
        }
      }

      let appliedCount = 0;
      let skippedAfter = 0;

      for (const file of migrationFiles) {
        const name = path.basename(file, ".sql");
        if (applied.has(name)) {
          continue;
        }

        const content = fs.readFileSync(file, "utf8");
        const firstLine = content.split(/\r?\n/, 1)[0] ?? "";
        const isPostDeploy = firstLine === "-- After its server.";

        if (isPostDeploy && !freshDb) {
          console.log(
            `NOTICE: skipping post-deploy migration '${name}' (-- After its server.); apply after rollout if needed`,
          );
          skippedAfter++;
          continue;
        }

        console.log(`Applying migration: ${name}`);
        await conn.unsafe("BEGIN;");
        try {
          await conn.unsafe("SET LOCAL lock_timeout = '4s';");
          await conn.unsafe(content);
          await conn.unsafe("COMMIT;");
        } catch (err) {
          await conn.unsafe("ROLLBACK;").catch(() => {});
          throw err;
        }
        await conn.unsafe("RESET ALL;");
        appliedCount++;
      }

      if (appliedCount > 0) {
        await conn.unsafe("NOTIFY pgrst, 'reload schema';");
      }

      console.log(
        `Migrations complete: total=${migrationFiles.length} applied=${appliedCount} skipped_post_deploy=${skippedAfter}`,
      );
    } finally {
      conn.release();
    }
  } finally {
    await sql.end();
  }
}

async function main() {
  const args = process.argv.slice(2);
  let listOnly = false;

  for (const arg of args) {
    if (arg === "--list") {
      listOnly = true;
    } else {
      console.error(`Unknown argument: ${arg}`);
      process.exit(1);
    }
  }

  const migrationsDir =
    process.env.MIGRATIONS_DIR || "/share/peek/supabase/migrations";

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

  await runMigrations(process.env.DATABASE_URL, migrationFiles);
}

await main();
