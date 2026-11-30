import { query, queryOne, type Queryable } from "./db";
import type { UserRow } from "./users";

/** true bila `locationId` sama dengan `ancestorId` atau berada di subtree-nya. */
export async function isLocationWithin(
  locationId: string | number,
  ancestorId: string | number,
  client?: Queryable,
): Promise<boolean> {
  const row = await queryOne<{ ok: boolean }>(
    `WITH RECURSIVE up AS (
       SELECT id, parent_id FROM locations WHERE id = $1
       UNION ALL
       SELECT l.id, l.parent_id FROM locations l JOIN up ON l.id = up.parent_id
     )
     SELECT EXISTS (SELECT 1 FROM up WHERE id = $2) AS ok`,
    [locationId, ancestorId],
    client,
  );
  return row?.ok ?? false;
}

/** Wilayah admin: super admin selalu boleh; admin lain hanya di subtree lokasi_penugasan. */
export async function adminCanManageLocation(
  admin: UserRow,
  locationId: string | number,
  client?: Queryable,
): Promise<boolean> {
  if (admin.role !== "admin") return false;
  if (admin.is_super_admin) return true;
  if (!admin.lokasi_penugasan_id) return false;
  return isLocationWithin(locationId, admin.lokasi_penugasan_id, client);
}

/** SQL subquery: id lokasi `$n` beserta semua turunannya (untuk filter locationId). */
export function locationSubtreeSql(paramIndex: number): string {
  return `(WITH RECURSIVE d AS (
             SELECT id FROM locations WHERE id = $${paramIndex}
             UNION ALL
             SELECT l.id FROM locations l JOIN d ON l.parent_id = d.id
           ) SELECT id FROM d)`;
}

export interface LocationRow {
  id: string;
  parent_id: string | null;
  name: string;
  kind: "kampus" | "gedung" | "titik";
  is_meeting_point: boolean;
  is_storage: boolean;
  active: boolean;
}

/** Semua lokasi aktif + path "Kampus B › Perpustakaan Kampus B". */
export async function listLocationsWithPath() {
  const rows = await query<LocationRow>("SELECT * FROM locations ORDER BY id");
  const byId = new Map(rows.map((r) => [r.id, r]));
  const pathOf = (r: LocationRow): string => {
    const names: string[] = [];
    let cur: LocationRow | undefined = r;
    let guard = 0;
    while (cur && guard++ < 20) {
      names.unshift(cur.name);
      cur = cur.parent_id ? byId.get(cur.parent_id) : undefined;
    }
    return names.join(" › ");
  };
  return rows.filter((r) => r.active).map((r) => ({ ...r, path: pathOf(r) }));
}
