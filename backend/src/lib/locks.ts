import type { Queryable } from "./db";
import { sortIds } from "./matching/engine";

/**
 * Kunci baris laporan (SELECT … FOR UPDATE) dalam urutan id menaik.
 * Urutan kunci di seluruh backend: laporan → klaim → serah terima, supaya transaksi klaim,
 * serah terima, dan matching tidak saling deadlock, dan aksi bersamaan pada satu laporan diserialkan.
 */
export async function lockReports(client: Queryable, ids: (string | null | undefined)[]): Promise<void> {
  const list = sortIds(ids.filter((x): x is string => !!x));
  if (list.length === 0) return;
  await client.query("SELECT id FROM reports WHERE id = ANY($1::bigint[]) ORDER BY id FOR UPDATE", [list]);
}
