import { z } from "zod";
import { logAdminActivity } from "@/lib/activity";
import { OUT_OF_SCOPE, inScopeSql } from "@/lib/admin-scope";
import { requireAdmin } from "@/lib/auth";
import { query, queryOne, withTransaction } from "@/lib/db";
import { escapeLike } from "@/lib/format";
import { onReportChanged } from "@/lib/hooks";
import { forbidden, ok, parseJson, parseQuery, route, unprocessable } from "@/lib/http";
import { findInventoryById, toInventoryDto } from "@/lib/inventory";
import { adminCanManageLocation, locationSubtreeSql } from "@/lib/locations";
import { notify } from "@/lib/notifications";
import { PaginationSchema, offsetOf, paged } from "@/lib/pagination";
import {
  REPORT_SELECT,
  ReportFieldsSchema,
  findReportByKode,
  normalizeReportInput,
  toReportDetailDto,
  toReportDto,
  validateReportInput,
  verifiedStatusFor,
  type ReportRow,
} from "@/lib/reports";
import { COLORS, REPORT_STATUS, type ColorCode, type ReportStatus } from "@/lib/status";

const ListQuery = PaginationSchema.extend({
  type: z.enum(["lost", "found"]).optional(),
  q: z.string().trim().max(100).optional(),
  categoryId: z.coerce.number().int().positive().optional(),
  colorCode: z.enum(Object.keys(COLORS) as [ColorCode, ...ColorCode[]]).optional(),
  locationId: z.coerce.number().int().positive().optional(),
  status: z.enum(Object.keys(REPORT_STATUS) as [ReportStatus, ...ReportStatus[]]).optional(),
  source: z.enum(["user", "admin_titip"]).optional(),
  scope: z.enum(["all", "mine"]).default("all"),
  dateFrom: z.iso.date().optional(),
  dateTo: z.iso.date().optional(),
  sort: z.enum(["recent", "score"]).default("recent"),
});

const SCOPE_EXPR = "COALESCE(inv.location_id, r.location_id)";

/** GET /api/admin/reports — semua laporan (semua status), filter lengkap, + canManage per laporan. */
export const GET = route(async (req) => {
  const admin = await requireAdmin(req);
  const q = parseQuery(req, ListQuery);
  const params: unknown[] = [admin.id];
  const p = (v: unknown) => {
    params.push(v);
    return `$${params.length}`;
  };
  const where: string[] = ["true"];
  if (q.type) where.push(`r.type = ${p(q.type)}`);
  if (q.categoryId) where.push(`r.category_id = ${p(q.categoryId)}`);
  if (q.colorCode) where.push(`r.color_code = ${p(q.colorCode)}`);
  if (q.status) where.push(`r.status = ${p(q.status)}`);
  if (q.source) where.push(`r.source = ${p(q.source)}`);
  if (q.dateFrom) where.push(`r.occurred_date >= ${p(q.dateFrom)}`);
  if (q.dateTo) where.push(`r.occurred_date <= ${p(q.dateTo)}`);
  if (q.locationId) {
    params.push(q.locationId);
    where.push(`r.location_id IN ${locationSubtreeSql(params.length)}`);
  }
  if (q.q) {
    const like = p(`%${escapeLike(q.q)}%`);
    where.push(`(r.name ILIKE ${like} OR r.kode ILIKE ${like})`);
  }
  const manage = inScopeSql(admin, SCOPE_EXPR, params);
  if (q.scope === "mine") where.push(manage);

  const rows = await query<ReportRow & { can_manage: boolean }>(
    `SELECT t.*, count(*) OVER () AS total_count FROM (
       ${REPORT_SELECT.replace("SELECT r.*,", `SELECT r.*, ${manage} AS can_manage,`)}
       WHERE ${where.join(" AND ")}
     ) t
     ORDER BY ${q.sort === "score" ? "t.match_score DESC NULLS LAST, " : ""}t.created_at DESC, t.id DESC
     LIMIT ${p(q.limit)} OFFSET ${p(offsetOf(q))}`,
    params,
  );
  return ok(
    paged(
      rows.map((r) => ({ ...toReportDto(r, admin), canManage: r.can_manage })),
      q,
      Number(rows[0]?.total_count ?? 0),
    ),
  );
});

const StorageSchema = z
  .object({
    locationId: z.number().int().positive(),
    room: z.string().trim().max(60).nullable().optional(),
    cabinet: z.string().trim().max(60).nullable().optional(),
    storageCode: z.string().trim().max(30).nullable().optional(),
  })
  .strict();

const CreateSchema = ReportFieldsSchema.extend({
  type: z.enum(["lost", "found"]),
  source: z.enum(["user", "admin_titip"]),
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
  reporterNimNip: z.string().trim().min(6).max(32).nullable().optional(),
  storage: StorageSchema.nullable().optional(),
}).strict();

const issue = (path: string, message: string) => unprocessable("Data yang dikirim tidak valid.", { issues: [{ path, code: "custom", message }] });

/**
 * POST /api/admin/reports — admin mencatat laporan (langsung terverifikasi).
 *  - source=admin_titip: SATU transaksi → laporan found `tersimpan_lnf` + inventory `tersimpan` + riwayat + log.
 *  - source=user: atas nama pengguna (reporterNimNip), created_by = admin.
 */
export const POST = route(async (req) => {
  const admin = await requireAdmin(req);
  const body = await parseJson(req, CreateSchema);
  const titip = body.source === "admin_titip";
  if (titip && body.type !== "found") throw issue("type", "Barang titipan selalu laporan temuan (found).");
  if (titip && !body.storage) throw issue("storage", "Lokasi penyimpanan wajib untuk barang titipan.");
  if (!titip && !body.reporterNimNip) throw issue("reporterNimNip", "NIM/NIP pelapor wajib bila source=user.");
  await validateReportInput(body, admin, new Set(Object.keys(body)));
  const v = normalizeReportInput(body);

  const { kode, inventoryId } = await withTransaction(async (tx) => {
    let reporterId = admin.id;
    if (!titip) {
      const u = await queryOne<{ id: string; role: string; status: string }>(
        "SELECT id, role, status FROM users WHERE nim_nip = $1",
        [body.reporterNimNip],
        tx,
      );
      if (!u || u.role !== "user") throw issue("reporterNimNip", "Akun pengguna dengan NIM/NIP ini tidak ditemukan.");
      if (u.status !== "aktif") throw issue("reporterNimNip", "Akun pengguna ini sedang tidak aktif.");
      reporterId = u.id;
      if (!(await adminCanManageLocation(admin, String(v.locationId), tx))) throw forbidden(OUT_OF_SCOPE);
    } else {
      const loc = await queryOne<{ ok: boolean }>("SELECT is_storage AND active AS ok FROM locations WHERE id = $1", [body.storage!.locationId], tx);
      if (!loc?.ok) throw issue("storage.locationId", "Lokasi penyimpanan harus kantor/lemari Lost & Found yang aktif.");
      if (!(await adminCanManageLocation(admin, String(body.storage!.locationId), tx))) throw forbidden(OUT_OF_SCOPE);
    }

    const status: ReportStatus = titip ? "tersimpan_lnf" : verifiedStatusFor(v.type);
    const { rows } = await tx.query<{ id: string; kode: string }>(
      `INSERT INTO reports (type, source, reporter_id, created_by_id, name, category_id, color_code, color_other,
                            location_id, location_text, occurred_date, occurred_time, description, ciri_khusus,
                            nomor_seri, additional_info, condition, image_upload_id, status, admin_notes,
                            depositor_name, depositor_nim_nip, depositor_phone, verified_at, verified_by_id)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21,$22,$23, now(), $4)
       RETURNING id, kode`,
      [
        v.type, body.source, reporterId, admin.id, v.name, v.categoryId, v.colorCode, v.colorOther,
        v.locationId, v.locationText, v.occurredDate, v.occurredTime, v.description, v.ciriKhusus,
        v.nomorSeri, v.additionalInfo, v.condition, v.imageUploadId, status, body.adminNotes || null,
        body.depositor?.name || null, body.depositor?.nimNip || null, body.depositor?.phone || null,
      ],
    );
    const r = rows[0]!;
    await tx.query(
      `INSERT INTO report_status_history (report_id, from_status, to_status, changed_by_id, reason)
       VALUES ($1, NULL, $2, $3, $4)`,
      [r.id, status, admin.id, titip ? "Barang dititipkan langsung ke admin." : "Dicatat admin atas nama pengguna."],
    );

    let invId: string | null = null;
    if (titip) {
      const s = body.storage!;
      const inv = await tx.query<{ id: string; kode: string }>(
        `INSERT INTO inventory_items (report_id, location_id, room, cabinet, storage_code, condition, status, received_by_id)
         VALUES ($1, $2, $3, $4, $5, $6, 'tersimpan', $7) RETURNING id, kode`,
        [r.id, s.locationId, s.room || null, s.cabinet || null, s.storageCode || null, v.condition, admin.id],
      );
      invId = inv.rows[0]!.id;
      await tx.query(
        `INSERT INTO inventory_history (inventory_item_id, action, after, changed_by_id, note)
         VALUES ($1, 'diterima', $2, $3, $4)`,
        [invId, JSON.stringify({ status: "tersimpan", locationId: s.locationId, cabinet: s.cabinet ?? null, storageCode: s.storageCode ?? null }), admin.id, `Dari laporan ${r.kode}`],
      );
      await logAdminActivity(admin.id, "report.create_titip", { type: "report", ref: r.kode }, `Mencatat barang titipan #${r.kode} (${inv.rows[0]!.kode})`, null, tx);
    } else {
      await logAdminActivity(admin.id, "report.create_for_user", { type: "report", ref: r.kode }, `Mencatat laporan #${r.kode} atas nama ${body.reporterNimNip}`, null, tx);
      await notify(reporterId, "report", "Laporan dicatat petugas", `Petugas Lost & Found mencatat laporan ${v.name} atas namamu.`, { route: "item", refId: r.kode }, tx);
    }
    return { kode: r.kode, inventoryId: invId };
  });

  const report = (await findReportByKode(kode, admin))!;
  await onReportChanged(report.id, "created");
  const fresh = (await findReportByKode(kode, admin))!;
  const inv = inventoryId ? await findInventoryById(inventoryId) : null;
  return ok({ report: await toReportDetailDto(fresh, admin), inventory: inv ? toInventoryDto(inv, true) : null }, 201);
});
