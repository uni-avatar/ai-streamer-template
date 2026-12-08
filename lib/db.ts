import { Pool } from "pg";

// Reuse one pool across hot reloads in dev and across requests in production.
const globalForPg = globalThis as unknown as { pgPool?: Pool };

/**
 * Returns null when DATABASE_URL is not set. The host list and live call still
 * work in that case; only the demo call log is disabled.
 */
export function getPool(): Pool | null {
  const connectionString = process.env.DATABASE_URL;
  if (!connectionString) return null;

  if (!globalForPg.pgPool) {
    const pool = new Pool({
      connectionString,
      max: 5,
      idleTimeoutMillis: 30_000,
      connectionTimeoutMillis: 5_000,
    });
    pool.on("error", (error) => {
      console.error("[pg] idle client error", error);
    });
    globalForPg.pgPool = pool;
  }

  return globalForPg.pgPool;
}
