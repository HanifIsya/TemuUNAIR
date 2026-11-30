import { Pool, types, type PoolClient, type QueryResultRow } from "pg";
import { env } from "./env";

// DATE (oid 1082) dibiarkan sebagai string 'YYYY-MM-DD' — default pg mengubahnya ke Date
// pada zona waktu lokal server sehingga tanggal bisa bergeser.
types.setTypeParser(1082, (value: string) => value);

// Satu pool per proses. Di `next dev` modul bisa dimuat ulang, jadi simpan di globalThis.
const globalForPg = globalThis as unknown as { __temuPool?: Pool };

export function pool(): Pool {
  if (!globalForPg.__temuPool) {
    globalForPg.__temuPool = new Pool({
      connectionString: env().DATABASE_URL,
      max: 10,
      idleTimeoutMillis: 30_000,
    });
  }
  return globalForPg.__temuPool;
}

/** Klien yang bisa dipakai untuk query biasa maupun di dalam transaksi. */
export type Queryable = Pick<PoolClient, "query">;

export async function query<T extends QueryResultRow = QueryResultRow>(
  text: string,
  params: unknown[] = [],
  client: Queryable = pool(),
): Promise<T[]> {
  const res = await client.query<T>(text, params);
  return res.rows;
}

export async function queryOne<T extends QueryResultRow = QueryResultRow>(
  text: string,
  params: unknown[] = [],
  client: Queryable = pool(),
): Promise<T | null> {
  const rows = await query<T>(text, params, client);
  return rows[0] ?? null;
}

/** Menjalankan fn di dalam transaksi; rollback otomatis bila fn melempar. */
export async function withTransaction<T>(fn: (client: PoolClient) => Promise<T>): Promise<T> {
  const client = await pool().connect();
  try {
    await client.query("BEGIN");
    const result = await fn(client);
    await client.query("COMMIT");
    return result;
  } catch (err) {
    await client.query("ROLLBACK").catch(() => {});
    throw err;
  } finally {
    client.release();
  }
}
