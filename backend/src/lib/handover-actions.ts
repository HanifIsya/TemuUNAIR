import type { PoolClient } from "pg";
import { z } from "zod";
import { queryOne, type Queryable } from "./db";
import { todayWib, wibToDate } from "./format";
import { findHandoverByKode, isParty, type HandoverRow } from "./handovers";
import { forbidden, notFound, unprocessable } from "./http";
import { lockReports } from "./locks";
import type { UserRow } from "./users";

export const ScheduleSchema = z
  .object({
    scheduledDate: z.iso.date("Format tanggal YYYY-MM-DD."),
    scheduledTime: z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/, "Format waktu HH:mm."),
    meetingLocationId: z.number().int().positive(),
    note: z.string().trim().max(500).nullable().optional(),
  })
  .strict();
export type ScheduleInput = z.infer<typeof ScheduleSchema>;

/** Validasi jadwal: harus di masa depan dan di titik temu aktif. Mengembalikan waktu UTC. */
export async function validateSchedule(client: Queryable, s: ScheduleInput, prefix = ""): Promise<Date> {
  const issues: { path: string; code: string; message: string }[] = [];
  const at = wibToDate(s.scheduledDate, s.scheduledTime);
  if (s.scheduledDate < todayWib() || at.getTime() <= Date.now()) {
    issues.push({ path: `${prefix}scheduledDate`, code: "custom", message: "Jadwal serah terima harus di masa depan." });
  }
  const loc = await queryOne("SELECT 1 FROM locations WHERE id = $1 AND active AND is_meeting_point", [s.meetingLocationId], client);
  if (!loc) issues.push({ path: `${prefix}meetingLocationId`, code: "custom", message: "Pilih titik temu resmi di kampus." });
  if (issues.length) throw unprocessable("Data yang dikirim tidak valid.", { issues });
  return at;
}

/**
 * Muat serah terima untuk aksi pihak terkait: 404 bila bukan pihak/admin, kunci laporan (found + lost)
 * dalam urutan id, lalu kunci baris serah terima. Urutan kunci: laporan → klaim → serah terima.
 */
export async function loadHandoverForAction(tx: PoolClient, kode: string, viewer: UserRow): Promise<HandoverRow> {
  const pre = await findHandoverByKode(kode, tx);
  if (!pre || (!isParty(viewer, pre) && viewer.role !== "admin")) throw notFound("Serah terima tidak ditemukan.");
  await lockReports(tx, [pre.report_id, pre.lost_report_id]);
  return (await findHandoverByKode(kode, tx, true))!;
}

export function assertParty(viewer: UserRow, h: HandoverRow): void {
  if (!isParty(viewer, h)) throw forbidden("Hanya pemilik dan pemegang barang yang dapat melakukan aksi ini.");
}
