import { requireUser } from "@/lib/auth";
import { withTransaction } from "@/lib/db";
import { onReportChanged } from "@/lib/hooks";
import { conflict, forbidden, notFound, ok, parseJson, route } from "@/lib/http";
import {
  EDITABLE_STATUSES,
  PatchReportSchema,
  canView,
  findReportByKode,
  getVisibleReport,
  normalizeReportInput,
  toReportDetailDto,
  validateReportInput,
  type ReportInput,
} from "@/lib/reports";
import { REPORT_STATUS } from "@/lib/status";
import { shortTime } from "@/lib/format";

type Params = { kode: string };

/** GET /api/reports/{kode} — detail; ciri khusus hanya untuk pelapor & admin. */
export const GET = route<Params>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  const report = await getVisibleReport(kode, viewer);
  return ok(await toReportDetailDto(report, viewer));
});

/** PATCH /api/reports/{kode} — hanya pelapor, hanya pada status yang boleh diedit. */
export const PATCH = route<Params>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  const patch = await parseJson(req, PatchReportSchema);

  const updatedId = await withTransaction(async (tx) => {
    const r = await findReportByKode(kode, viewer, tx, true);
    if (!r || !canView(viewer, r)) throw notFound("Laporan tidak ditemukan.");
    if (r.reporter_id !== viewer.id) throw forbidden("Hanya pelapor yang dapat mengubah laporan ini.");
    if (!EDITABLE_STATUSES.includes(r.status)) {
      throw conflict(`Laporan tidak dapat diubah pada status ${REPORT_STATUS[r.status]}.`);
    }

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
      ...patch,
    };
    await validateReportInput(merged, viewer, new Set(Object.keys(patch)), tx);
    const v = normalizeReportInput(merged);

    await tx.query(
      `UPDATE reports SET name = $1, category_id = $2, color_code = $3, color_other = $4, location_id = $5,
              location_text = $6, occurred_date = $7, occurred_time = $8, description = $9, ciri_khusus = $10,
              nomor_seri = $11, additional_info = $12, condition = $13, image_upload_id = $14
        WHERE id = $15`,
      [
        v.name,
        v.categoryId,
        v.colorCode,
        v.colorOther,
        v.locationId,
        v.locationText,
        v.occurredDate,
        v.occurredTime,
        v.description,
        v.ciriKhusus,
        v.nomorSeri,
        v.additionalInfo,
        v.condition,
        v.imageUploadId,
        r.id,
      ],
    );
    return r.id;
  });

  await onReportChanged(updatedId, "updated");
  const fresh = (await findReportByKode(kode, viewer))!;
  return ok(await toReportDetailDto(fresh, viewer));
});
