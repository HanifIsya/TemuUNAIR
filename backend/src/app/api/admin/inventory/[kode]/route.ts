import { z } from "zod";
import { logAdminActivity } from "@/lib/activity";
import { OUT_OF_SCOPE } from "@/lib/admin-scope";
import { requireAdmin } from "@/lib/auth";
import { queryOne, withTransaction } from "@/lib/db";
import { onReportChanged } from "@/lib/hooks";
import { conflict, forbidden, notFound, ok, parseJson, route, unprocessable } from "@/lib/http";
import { findInventoryByKode, toInventoryDto } from "@/lib/inventory";
import { adminCanManageLocation } from "@/lib/locations";
import { lockReports } from "@/lib/locks";
import { notify } from "@/lib/notifications";
import { cancelOpenClaims, changeReportStatus, findReportByKode, findReportsByIds, toReportDto } from "@/lib/reports";
import { CONDITION, INVENTORY_STATUS, type ReportStatus } from "@/lib/status";

type Params = { kode: string };

/** GET /api/admin/inventory/{kode} — InventoryItem + report. */
export const GET = route<Params>(async (req, { params }) => {
  const admin = await requireAdmin(req);
  const { kode } = await params;
  const inv = await findInventoryByKode(kode);
  if (!inv) throw notFound("Barang inventory tidak ditemukan.");
  const reports = await findReportsByIds([inv.report_id], admin);
  const report = reports.get(inv.report_id);
  return ok({
    ...toInventoryDto(inv, await adminCanManageLocation(admin, inv.location_id)),
    report: report ? toReportDto(report, admin) : null,
  });
});

const PatchSchema = z
  .object({
    condition: z.enum(["baik", "rusak_ringan", "rusak_berat"]).optional(),
    storage: z
      .object({
        locationId: z.number().int().positive().optional(),
        room: z.string().trim().max(60).nullable().optional(),
        cabinet: z.string().trim().max(60).nullable().optional(),
        storageCode: z.string().trim().max(30).nullable().optional(),
      })
      .strict()
      .optional(),
    status: z.enum(["tersimpan", "menunggu_pengambilan", "dijadwalkan_diambil", "sudah_diambil", "selesai", "tidak_aktif"]).optional(),
    note: z.string().trim().max(500).optional(),
  })
  .strict();

const REPORT_OPEN: ReportStatus[] = ["aktif", "menunggu_klaim", "tersimpan_lnf", "potensi_cocok", "proses_verifikasi"];

/**
 * PATCH /api/admin/inventory/{kode} — kondisi, pindah lokasi simpan, status manual.
 * Status manual yang diizinkan: `selesai` (tutup arsip, dari sudah_diambil) dan `tidak_aktif` (dari tersimpan,
 * note wajib; laporan terkait ikut dibatalkan). Status lain diatur alur klaim/serah terima → 409.
 * Setiap perubahan → inventory_history + activity log.
 */
export const PATCH = route<Params>(async (req, { params }) => {
  const admin = await requireAdmin(req);
  const { kode } = await params;
  const body = await parseJson(req, PatchSchema);

  const { reportId, reportChanged } = await withTransaction(async (tx) => {
    const pre = await findInventoryByKode(kode, tx);
    if (!pre) throw notFound("Barang inventory tidak ditemukan.");
    await lockReports(tx, [pre.report_id]);
    const inv = (await findInventoryByKode(kode, tx, true))!;
    if (!(await adminCanManageLocation(admin, inv.location_id, tx))) throw forbidden(OUT_OF_SCOPE);

    const history: { action: string; before: object; after: object }[] = [];

    if (body.condition && body.condition !== inv.condition) {
      await tx.query("UPDATE inventory_items SET condition = $1 WHERE id = $2", [body.condition, inv.id]);
      history.push({ action: "ubah_kondisi", before: { condition: inv.condition }, after: { condition: body.condition } });
    }

    if (body.storage) {
      const s = body.storage;
      const newLoc = s.locationId != null ? String(s.locationId) : inv.location_id;
      if (newLoc !== inv.location_id) {
        const loc = await queryOne<{ ok: boolean }>("SELECT is_storage AND active AS ok FROM locations WHERE id = $1", [newLoc], tx);
        if (!loc?.ok) {
          throw unprocessable("Data yang dikirim tidak valid.", {
            issues: [{ path: "storage.locationId", code: "custom", message: "Lokasi penyimpanan harus kantor/lemari Lost & Found yang aktif." }],
          });
        }
        if (!(await adminCanManageLocation(admin, newLoc, tx))) throw forbidden(OUT_OF_SCOPE);
      }
      const next = {
        locationId: newLoc,
        room: s.room !== undefined ? s.room || null : inv.room,
        cabinet: s.cabinet !== undefined ? s.cabinet || null : inv.cabinet,
        storageCode: s.storageCode !== undefined ? s.storageCode || null : inv.storage_code,
      };
      const before = { locationId: inv.location_id, room: inv.room, cabinet: inv.cabinet, storageCode: inv.storage_code };
      if (JSON.stringify(before) !== JSON.stringify(next)) {
        await tx.query("UPDATE inventory_items SET location_id = $1, room = $2, cabinet = $3, storage_code = $4 WHERE id = $5", [
          next.locationId, next.room, next.cabinet, next.storageCode, inv.id,
        ]);
        history.push({ action: "pindah_lokasi", before, after: next });
      }
    }

    let reportChanged = false;
    if (body.status && body.status !== inv.status) {
      const to = body.status;
      if (to === "sudah_diambil") throw conflict("Status Sudah Diambil hanya tercatat lewat serah terima (pindai QR atau pengambilan manual).");
      if (to === "selesai") {
        if (inv.status !== "sudah_diambil") throw conflict("Arsip hanya bisa ditutup setelah barang diambil pemiliknya.");
      } else if (to === "tidak_aktif") {
        if (inv.status !== "tersimpan") throw conflict("Hanya barang berstatus Tersimpan (tanpa klaim disetujui) yang bisa dinonaktifkan.");
        if (!body.note || body.note.length < 5) {
          throw unprocessable("Data yang dikirim tidak valid.", {
            issues: [{ path: "note", code: "required", message: "Alasan wajib (mis. didonasikan/dimusnahkan setelah masa simpan)." }],
          });
        }
        // Sinkron ke laporan: barang dikeluarkan → laporan ditutup.
        const r = await findReportByKode(inv.report_kode, admin, tx);
        if (r && REPORT_OPEN.includes(r.status)) {
          await changeReportStatus(tx, r, "dibatalkan", admin.id, `Barang dikeluarkan dari inventory: ${body.note}`);
          for (const c of await cancelOpenClaims(tx, r.id)) {
            await notify(c.claimant_id, "claim", "Klaim ditutup", `Barang ${r.name} dikeluarkan dari inventory, klaim ${c.kode} ditutup.`, { route: "claim-detail", refId: c.kode }, tx);
          }
          reportChanged = true;
        }
      } else {
        throw conflict(`Status ${INVENTORY_STATUS[to]} diatur otomatis oleh alur klaim & serah terima.`);
      }
      await tx.query("UPDATE inventory_items SET status = $1, status_reason = $2 WHERE id = $3", [to, body.note || null, inv.id]);
      history.push({ action: "ubah_status", before: { status: inv.status }, after: { status: to } });
    }

    for (const h of history) {
      await tx.query(
        `INSERT INTO inventory_history (inventory_item_id, action, before, after, changed_by_id, note) VALUES ($1, $2, $3, $4, $5, $6)`,
        [inv.id, h.action, JSON.stringify(h.before), JSON.stringify(h.after), admin.id, body.note || null],
      );
    }
    if (history.length) {
      const labels: Record<string, string> = { ubah_kondisi: "kondisi", pindah_lokasi: "lokasi simpan", ubah_status: "status" };
      await logAdminActivity(
        admin.id,
        "inventory.update",
        { type: "inventory", ref: inv.kode },
        `Memperbarui ${history.map((h) => labels[h.action]).join(", ")} ${inv.kode}`,
        { changes: history, note: body.note ?? null, condition: body.condition ? CONDITION[body.condition] : undefined },
        tx,
      );
    }
    return { reportId: inv.report_id, reportChanged };
  });

  if (reportChanged) await onReportChanged(reportId, "cancelled");
  const inv = (await findInventoryByKode(kode))!;
  return ok(toInventoryDto(inv, true));
});
