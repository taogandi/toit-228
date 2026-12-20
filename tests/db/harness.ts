import { readdirSync, readFileSync } from "node:fs";
import path from "node:path";
import { PGlite } from "@electric-sql/pglite";
import { pg_trgm } from "@electric-sql/pglite/contrib/pg_trgm";
import { unaccent } from "@electric-sql/pglite/contrib/unaccent";
import { postgis } from "@electric-sql/pglite-postgis";

const root = path.resolve(import.meta.dirname, "../..");
const migrationsDir = path.join(root, "supabase/migrations");

export function readSql(relativePath: string): string {
  return readFileSync(path.join(root, relativePath), "utf8");
}

export function migrationFiles(): string[] {
  return readdirSync(migrationsDir)
    .filter((name) => name.endsWith(".sql"))
    .sort();
}

/**
 * An in-process Postgres (PGlite + PostGIS) with the Supabase stand-in loaded
 * and every migration applied, in order. Optionally loads supabase/seed.sql.
 */
export async function createTestDatabase(options: { seed?: boolean } = {}): Promise<PGlite> {
  const db = new PGlite({ extensions: { postgis, unaccent, pg_trgm } });

  await db.exec(readSql("tests/db/supabase-stub.sql"));

  for (const file of migrationFiles()) {
    try {
      await db.exec(readSql(path.join("supabase/migrations", file)));
    } catch (error) {
      throw new Error(`Migration ${file} failed: ${(error as Error).message}`, { cause: error });
    }
  }

  if (options.seed) {
    try {
      await db.exec(readSql("supabase/seed.sql"));
    } catch (error) {
      throw new Error(`seed.sql failed: ${(error as Error).message}`, { cause: error });
    }
  }

  return db;
}
