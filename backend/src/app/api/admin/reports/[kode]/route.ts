import { z } from "zod";
import { logAdminActivity } from "@/lib/activity";
import { OUT_OF_SCOPE } from "@/lib/admin-scope";
import { requireAdmin } from "@/lib/auth";
import { withTransaction } from "@/lib/db";
import { shortTime } from "@/lib/format";
import { recomputeClaimReports } from "@/lib/handovers";
import { onReportChanged } from "@/lib/hooks";
import { conflict, forbidden, notFound, ok, parseJson, route, unprocessable } from "@/lib/http";
import { adminCanManageLocation } from "@/lib/locations";
import { lockReports } from "@/lib/locks";
import { notify } from "@/lib/notifications";
import {
  ReportFieldsSchema,
  adminCanManageReport,
  cancelOpenClaims,
  changeReportStatus,
  findReportByKode,
  normalizeReportInput,
  toReportDetailDto,
  validateReportInput,
  type ReportInput,
  type ReportRow,
} from "@/lib/reports";
import { REPORT_STATUS, type ReportStatus } from "@/lib/status";

type Params = { kode: string };

/** GET /api/admin/reports/{kode} — versi admin lengkap (termasuk di luar wilayah; canManage menandai hak ubah). */
export const GET = route<Params>(async (req, { params }) => {
  const admin = await requireAdmin(req);
  const { kode } = await params;
  const r = await findReportByKode(kode, admin);
  if (!r) throw notFound("Laporan tidak ditemukan.");
  return ok(await toReportDetailDto(r, admin));
});

const PatchSchema = ReportFieldsSchema.partial()
  .extend({
    adminNotes: z.string().trim().max(1000).nullable().optional(),
    depositor: z
      .object({
        name: z.string().trim().max(120).nullable().optional(),
        nimNip: z.string().trim().max(32).nullable().optional(),
        phone: z.string().trim().max(30).nullable().optional(),
      })
      .strict()
      .nullable()
      .optional(),
    status: z.enum(["aktif", "menunggu_klaim", "tersimpan_lnf", "dibatalkan"]).optional(),
    statusReason: z.string().trim().min(5, "Alasan minimal 5 karakter.").max(500).optional(),
  })
  .strict();

const FINAL: ReportStatus[] = ["selesai", "ditolak", "dibatalkan"];
const APPROVED_STAGE: ReportStatus[] = ["menunggu_pertemuan", "terjadwal"];

/** Status dasar yang sah untuk laporan ini. */
function baseStatusOf(r: Pick<ReportRow, "type" | "source">): ReportStatus {
  return r.type === "lost" ? "aktif" : r.source === "admin_titip" ? "tersimpan_lnf" : "menunggu_klaim";
}

/**
 * Validasi perubahan status manual oleh admin (backend-design §4.1 "Transisi manual admin"):
 *  - hanya ke status dasar (aktif/menunggu_klaim/tersimpan_lnf sesuai jenis) atau `dibatalkan`;
 *  - status turunan (potensi_cocok … terjadwal) & selesai/ditolak diatur sistem / endpoint khusus;
 *  - menunggu_verifikasi → status dasar: gunakan endpoint verify;
 *  - membuka kembali `ditolak`/`dibatalkan` wajib statusReason; `selesai` tidak dapat dibuka kembali;
 *  - membatalkan wajib statusReason dan tidak boleh bila sudah ada klaim disetujui.
 */
function checkTransition(r: ReportRow, to: ReportStatus, reason: string | undefined): "reopen" | "cancel" | "noop" {
  const base = baseStatusOf(r);
  if (to !== "dibatalkan" && to !== base) {
    throw unprocessable("Data yang dikirim tidak valid.", {
      issues: [{ path: "status", code: "custom", message: `Status dasar laporan ini adalah ${REPORT_STATUS[base]}.` }],
    });
  }
  if (to === r.status) return "noop";
  if (r.status === "menunggu_verifikasi" && to !== "dibatalkan") {
    throw conflict("Gunakan endpoint verifikasi untuk laporan yang menunggu verifikasi.");
  }
  if (r.status === "selesai") throw conflict("Laporan yang sudah selesai tidak dapat dibuka kembali.");
  if (to === "dibatalkan") {
    if (APPROVED_STAGE.includes(r.status)) throw conflict("Laporan sedang dalam proses serah terima dan tidak dapat dibatalkan.");
    if (!reason) throw unprocessable("Data yang dikirim tidak valid.", { issues: [{ path: "statusReason", code: "required", message: "Alasan wajib saat membatalkan laporan." }] });
    return "cancel";
  }
  if (FINAL.includes(r.status)) {
    if (!reason) throw unprocessable("Data yang dikirim tidak valid.", { issues: [{ path: "statusReason", code: "required", message: "Alasan wajib saat membuka kembali laporan." }] });
    return "reopen";
  }
  throw conflict(`Status ${REPORT_STATUS[r.status]} diatur otomatis oleh sistem (matching/klaim/serah terima).`);
}

/** PATCH /api/admin/reports/{kode} — admin wilayah mengubah data & status laporan. */
export const PATCH = route<Params>(async (req, { params }) => {
  const admin = await requireAdmin(req);
  const { kode } = await params;
  const body = await parseJson(req, PatchSchema);
  const { status: toStatus, statusReason, adminNotes, depositor, ...fields } = body;

  const reportId = await withTransaction(async (tx) => {
    const pre = await findReportByKode(kode, admin, tx);
    if (!pre) throw notFound("Laporan tidak ditemukan.");
    await lockReports(tx, [pre.id]);
    const r = (await findReportByKode(kode, admin, tx))!;
    if (!(await adminCanManageReport(admin, r, tx))) throw forbidden(OUT_OF_SCOPE);
    if (fields.locationId != null && String(fields.locationId) !== r.location_id) {
      if (!(await adminCanManageLocation(admin, String(fields.locationId), tx))) throw forbidden(OUT_OF_SCOPE);
    }

    const changed = Object.keys(fields);
    if (changed.length > 0) {
      const merged: ReportInput = {
        type: r.type,
        name: r.name,
        categoryId: Number(r.category_id),
        colorCode: r.color_code,
        colorOther: r.color_other,
        locationId: Number(r.location_id),
        locationText: r.location_text,
        occurredDate: r.occurred_date,
        occurredTime: shortTime(r.occurred_time),
        description: r.description,
        ciriKhusus: r.ciri_khusus,
        nomorSeri: r.nomor_seri,
        additionalInfo: r.additional_info,
        condition: r.condition,
        imageUploadId: r.image_upload_id ? Number(r.image_upload_id) : null,
        ...fields,
      };
      await validateReportInput(merged, admin, new Set(changed), tx);
      const v = normalizeReportInput(merged);
      await tx.query(
        `UPDATE reports SET name = $1, category_id = $2, color_code = $3, color_other = $4, location_id = $5,
                location_text = $6, occurred_date = $7, occurred_time = $8, description = $9, ciri_khusus = $10,
                nomor_seri = $11, additional_info = $12, condition = $13, image_upload_id = $14 WHERE id = $15`,
        [v.name, v.categoryId, v.colorCode, v.colorOther, v.locationId, v.locationText, v.occurredDate, v.occurredTime,
          v.description, v.ciriKhusus, v.nomorSeri, v.additionalInfo, v.condition, v.imageUploadId, r.id],
      );
    }
    if (adminNotes !== undefined) await tx.query("UPDATE reports SET admin_notes = $1 WHERE id = $2", [adminNotes || null, r.id]);
    if (depositor !== undefined) {
      await tx.query("UPDATE reports SET depositor_name = $1, depositor_nim_nip = $2, depositor_phone = $3 WHERE id = $4", [
        depositor?.name || null, depositor?.nimNip || null, depositor?.phone || null, r.id,
      ]);
    }

    let statusNote = "";
    if (toStatus) {
      const action = checkTransition(r, toStatus, statusReason);
      if (action === "cancel") {
        await changeReportStatus(tx, r, "dibatalkan", admin.id, statusReason!);
        for (const c of await cancelOpenClaims(tx, r.id)) {
          await notify(c.claimant_id, "claim", "Klaim ditutup", `Laporan ${r.name} dibatalkan petugas, sehingga klaim ${c.kode} ditutup.`, { route: "claim-detail", refId: c.kode }, tx);
        }
        await notify(r.reporter_id, "report", "Laporan dibatalkan petugas", `${r.name}: ${statusReason}`, { route: "item", refId: r.kode }, tx);
        statusNote = ` → Dibatalkan`;
      } else if (action === "reopen") {
        const extra: Record<string, unknown> = { reject_reason: null };
        if (!r.verified_at) Object.assign(extra, { verified_at: new Date(), verified_by_id: admin.id });
        await changeReportStatus(tx, r, toStatus, admin.id, statusReason!, extra);
        await recomputeClaimReports(tx, [r.id]); // bisa langsung naik ke potensi_cocok bila ada match
        statusNote = ` → dibuka kembali (${REPORT_STATUS[toStatus]})`;
      }
    }

    const what = [...changed, ...(adminNotes !== undefined ? ["adminNotes"] : []), ...(depositor !== undefined ? ["depositor"] : [])];
    await logAdminActivity(
      admin.id,
      "report.update",
      { type: "report", ref: r.kode },
      `Memperbarui laporan #${r.kode}${statusNote}`,
      { fields: what, status: toStatus ?? null, reason: statusReason ?? null },
      tx,
    );
    return r.id;
  });

  await onReportChanged(reportId, "updated");
  return ok(await toReportDetailDto((await findReportByKode(kode, admin))!, admin));
});
