import { query, type Queryable } from "./db";
import { inScopeSql } from "./admin-scope";
import { findReportsByIds, toReportDto } from "./reports";
import type { UserRow } from "./users";

export const FLAG_STATUS = { baru: "Baru", ditinjau: "Ditinjau", ditolak: "Ditolak" } as const;

export interface FlagRow {
  id: string;
  report_id: string;
  reporter_id: string;
  reason: string;
  status: keyof typeof FLAG_STATUS;
  created_at: Date;
  reporter_name: string;
  reporter_nim_nip: string;
  can_manage: boolean;
  total_count?: string;
}

/** Query flag + hak ubah admin (wilayah laporan: lokasi simpan bila barang fisik, selain itu lokasi kejadian). */
export function listFlagRows(admin: UserRow, where: string[], params: unknown[], tail: string, client?: Queryable) {
  const manage = inScopeSql(admin, "COALESCE(inv.location_id, r.location_id)", params);
  return query<FlagRow>(
    `SELECT f.*, u.name AS reporter_name, u.nim_nip AS reporter_nim_nip, ${manage} AS can_manage,
            count(*) OVER () AS total_count
       FROM content_flags f
       JOIN reports r ON r.id = f.report_id
       LEFT JOIN inventory_items inv ON inv.report_id = r.id
       JOIN users u ON u.id = f.reporter_id
      WHERE ${where.join(" AND ")} ${tail}`,
    params,
    client,
  );
}

export async function toFlagDtos(rows: FlagRow[], admin: UserRow) {
  const reports = await findReportsByIds([...new Set(rows.map((f) => f.report_id))], admin);
  return rows.map((f) => {
    const r = reports.get(f.report_id);
    return {
      id: Number(f.id),
      status: f.status,
      statusLabel: FLAG_STATUS[f.status],
      reason: f.reason,
      report: r ? toReportDto(r, admin) : null,
      reporter: { name: f.reporter_name, nimNip: f.reporter_nim_nip },
      canManage: f.can_manage,
      createdAt: f.created_at.toISOString(),
    };
  });
}
