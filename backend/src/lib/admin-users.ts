import { query, type Queryable } from "./db";
import { ACCOUNT_STATUS, labelOf } from "./status";
import { findUserById, initialsOf, type UserRow } from "./users";

/** `AdminUserRow` (api-contract §9) — tanpa email/telepon (privasi). */
export function toAdminUserRow(u: Pick<UserRow, "id" | "name" | "nim_nip" | "role" | "civitas_type" | "faculty" | "study_program" | "status">) {
  return {
    id: Number(u.id),
    name: u.name,
    initials: initialsOf(u.name),
    nimNip: u.nim_nip,
    role: u.role,
    civitasType: u.civitas_type,
    faculty: u.faculty,
    studyProgram: u.study_program,
    status: u.status,
    statusLabel: labelOf(ACCOUNT_STATUS, u.status),
    verified: true,
  };
}

/** `AdminUserDetail` = row + counts, rating, aktivitas terbaru, kontak, lokasi penugasan. */
export async function adminUserDetail(id: string, client?: Queryable) {
  const u = await findUserById(id, client);
  if (!u) return null;
  const [counts] = await query<Record<string, string | null>>(
    `SELECT
       (SELECT count(*) FROM reports WHERE reporter_id = $1) AS reports,
       (SELECT count(*) FROM reports WHERE reporter_id = $1 AND type = 'found') AS found,
       (SELECT count(*) FROM claims WHERE claimant_id = $1) AS claims,
       (SELECT count(*) FROM conversations WHERE claimant_id = $1 OR holder_id = $1) AS conversations,
       (SELECT count(*) FROM handovers WHERE status = 'selesai' AND (owner_id = $1 OR holder_id = $1)) AS handovers_completed,
       (SELECT round(avg(rating)::numeric, 1) FROM handovers WHERE holder_id = $1 AND rating IS NOT NULL) AS rating`,
    [id],
    client,
  );
  const activity = await query<{ text: string; at: Date }>(
    `SELECT * FROM (
       SELECT 'Melaporkan ' || r.name || ' (' || r.kode || ')' AS text, r.created_at AS at FROM reports r WHERE r.reporter_id = $1
       UNION ALL
       SELECT 'Mengajukan klaim ' || c.kode AS text, c.created_at AS at FROM claims c WHERE c.claimant_id = $1
       UNION ALL
       SELECT 'Menyelesaikan serah terima ' || h.kode AS text, h.completed_at AS at FROM handovers h
        WHERE h.status = 'selesai' AND (h.owner_id = $1 OR h.holder_id = $1)
     ) a ORDER BY at DESC LIMIT 5`,
    [id],
    client,
  );
  const n = (k: string) => Number(counts?.[k] ?? 0);
  return {
    ...toAdminUserRow(u),
    email: u.email,
    phone: u.phone,
    statusReason: u.status_reason,
    counts: {
      reports: n("reports"),
      found: n("found"),
      claims: n("claims"),
      conversations: n("conversations"),
      handoversCompleted: n("handovers_completed"),
    },
    rating: counts?.rating != null ? Number(counts.rating) : null,
    recentActivity: activity.map((a) => ({ text: a.text, at: a.at.toISOString() })),
    lokasiPenugasan:
      u.lokasi_penugasan_id != null ? { id: Number(u.lokasi_penugasan_id), name: u.lokasi_name ?? null, path: u.lokasi_path ?? null } : null,
    isSuperAdmin: u.is_super_admin,
    lastLoginAt: u.last_login_at?.toISOString() ?? null,
  };
}
