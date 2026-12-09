import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { query, withTransaction } from "@/lib/db";
import { escapeLike } from "@/lib/format";
import { onReportChanged } from "@/lib/hooks";
import { ok, parseJson, parseQuery, route } from "@/lib/http";
import { locationSubtreeSql } from "@/lib/locations";
import { notify } from "@/lib/notifications";
import { PaginationSchema, offsetOf, paged } from "@/lib/pagination";
import {
  CreateReportSchema,
  REPORT_SELECT,
  findReportByKode,
  normalizeReportInput,
  toReportDetailDto,
  toReportDto,
  validateReportInput,
  verifiedStatusFor,
  type ReportRow,
} from "@/lib/reports";
import { COLORS, PUBLIC_REPORT_STATUSES, type ColorCode } from "@/lib/status";

const ListQuery = PaginationSchema.extend({
  q: z.string().trim().max(100).optional(),
  type: z.enum(["lost", "found"]).optional(),
  categoryId: z.coerce.number().int().positive().optional(),
  colorCode: z.enum(Object.keys(COLORS) as [ColorCode, ...ColorCode[]]).optional(),
  locationId: z.coerce.number().int().positive().optional(),
  dateFrom: z.iso.date().optional(),
  dateTo: z.iso.date().optional(),
  status: z.enum(PUBLIC_REPORT_STATUSES as [string, ...string[]]).optional(),
  // score: skor match tertinggi yang relevan bagi penonton (null di akhir), lalu terbaru.
  sort: z.enum(["recent", "score"]).default("recent"),
});

/**
 * GET /api/reports — feed publik & pencarian. Hanya status publik.
 * Pencarian teks: nama, deskripsi, detail lokasi, kategori, lokasi, warna — TIDAK PERNAH ciri_khusus/nomor_seri.
 */
export const GET = route(async (req) => {
  const viewer = await requireUser(req);
  const q = parseQuery(req, ListQuery);

  const params: unknown[] = [viewer.id];
  const where: string[] = [];
  const p = (v: unknown) => {
    params.push(v);
    return `$${params.length}`;
  };

  where.push(`r.status = ANY(${p(PUBLIC_REPORT_STATUSES)})`);
  if (q.type) where.push(`r.type = ${p(q.type)}`);
  if (q.categoryId) where.push(`r.category_id = ${p(q.categoryId)}`);
  if (q.colorCode) where.push(`r.color_code = ${p(q.colorCode)}`);
  if (q.locationId) {
    params.push(q.locationId);
    where.push(`r.location_id IN ${locationSubtreeSql(params.length)}`);
  }
  if (q.dateFrom) where.push(`r.occurred_date >= ${p(q.dateFrom)}`);
  if (q.dateTo) where.push(`r.occurred_date <= ${p(q.dateTo)}`);
  if (q.status) where.push(`r.status = ${p(q.status)}`);
  if (q.q) {
    const like = p(`%${escapeLike(q.q)}%`);
    const needle = q.q.toLowerCase();
    const colorCodes = (Object.entries(COLORS) as [ColorCode, string][])
      .filter(([, label]) => label.toLowerCase().includes(needle) || needle.includes(label.toLowerCase()))
      .map(([code]) => code);
    where.push(`(
      r.name ILIKE ${like} OR r.description ILIKE ${like} OR r.location_text ILIKE ${like}
      OR c.name ILIKE ${like} OR l.name ILIKE ${like} OR r.color_other ILIKE ${like}
      OR r.kode ILIKE ${like}
      ${colorCodes.length ? `OR r.color_code = ANY(${p(colorCodes)})` : ""}
    )`);
  }

  const rows = await query<ReportRow>(
    `SELECT * FROM (
       ${REPORT_SELECT.replace("SELECT r.*,", "SELECT r.*, count(*) OVER () AS total_count,")}
       WHERE ${where.join(" AND ")}
     ) t
     ORDER BY ${q.sort === "score" ? "t.match_score DESC NULLS LAST, " : ""}t.created_at DESC, t.id DESC
     LIMIT ${p(q.limit)} OFFSET ${p(offsetOf(q))}`,
    params,
  );
  const total = Number(rows[0]?.total_count ?? 0);
  return ok(paged(rows.map((r) => toReportDto(r, viewer)), q, total));
});

/** POST /api/reports — publikasi langsung untuk frontend baru, antrean lama untuk klien lama. */
export const POST = route(async (req) => {
  const viewer = await requireUser(req);
  const body = await parseJson(req, CreateReportSchema.extend({ publish: z.boolean().optional() }));
  await validateReportInput(body, viewer, new Set(Object.keys(body)));
  const v = normalizeReportInput(body);
  const status = body.publish ? verifiedStatusFor(v.type) : "menunggu_verifikasi";

  const kode = await withTransaction(async (tx) => {
    const { rows } = await tx.query<{ id: string; kode: string }>(
      `INSERT INTO reports (type, source, reporter_id, created_by_id, name, category_id, color_code, color_other,
                            location_id, location_text, occurred_date, occurred_time, description, ciri_khusus,
                            nomor_seri, additional_info, condition, image_upload_id, status)
       VALUES ($1, 'user', $2, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17)
       RETURNING id, kode`,
      [
        v.type,
        viewer.id,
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
        status,
      ],
    );
    const created = rows[0]!;
    await tx.query(
      `INSERT INTO report_status_history (report_id, from_status, to_status, changed_by_id)
       VALUES ($1, NULL, $2, $3)`,
      [created.id, status, viewer.id],
    );
    await notify(
      viewer.id,
      "report",
      "Laporan berhasil dikirim",
      body.publish ? `${v.name} telah dipublikasikan.` : `${v.name} sedang menunggu verifikasi petugas.`,
      { route: "item", refId: created.kode },
      tx,
    );
    return created.kode;
  });

  const report = (await findReportByKode(kode, viewer))!;
  await onReportChanged(report.id, "created");
  return ok(await toReportDetailDto(report, viewer), 201);
});
