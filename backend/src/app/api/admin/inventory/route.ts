import { z } from "zod";
import { logAdminActivity } from "@/lib/activity";
import { OUT_OF_SCOPE, inScopeSql } from "@/lib/admin-scope";
import { requireAdmin } from "@/lib/auth";
import { query, queryOne, withTransaction } from "@/lib/db";
import { escapeLike } from "@/lib/format";
import { conflict, forbidden, notFound, ok, parseJson, parseQuery, route, unprocessable } from "@/lib/http";
import { findInventoryById, toInventoryDto, type InventoryRow } from "@/lib/inventory";
import { adminCanManageLocation, locationSubtreeSql } from "@/lib/locations";
import { lockReports } from "@/lib/locks";
import { PaginationSchema, offsetOf, paged } from "@/lib/pagination";
import { findReportByKode } from "@/lib/reports";
import { INVENTORY_STATUS, type InventoryStatus } from "@/lib/status";

const ListQuery = PaginationSchema.extend({
  q: z.string().trim().max(100).optional(),
  status: z.enum(Object.keys(INVENTORY_STATUS) as [InventoryStatus, ...InventoryStatus[]]).optional(),
  categoryId: z.coerce.number().int().positive().optional(),
  locationId: z.coerce.number().int().positive().optional(),
  scope: z.enum(["all", "mine"]).default("all"),
  incoming: z.enum(["true", "false"]).optional(),
  overdue: z.enum(["true", "false"]).optional(),
});

/**
 * GET /api/admin/inventory — barang fisik. incoming=true: `tersimpan` diterima ≤ 7 hari atau belum punya kode simpan;
 * overdue=true: `tersimpan` > 90 hari. Filter lokasi & scope memakai lokasi simpan.
 */
export const GET = route(async (req) => {
  const admin = await requireAdmin(req);
  const q = parseQuery(req, ListQuery);
  const params: unknown[] = [];
  const p = (v: unknown) => {
    params.push(v);
    return `$${params.length}`;
  };
  const where = ["true"];
  if (q.status) where.push(`i.status = ${p(q.status)}`);
  if (q.categoryId) where.push(`r.category_id = ${p(q.categoryId)}`);
  if (q.locationId) {
    params.push(q.locationId);
    where.push(`i.location_id IN ${locationSubtreeSql(params.length)}`);
  }
  if (q.q) {
    const like = p(`%${escapeLike(q.q)}%`);
    where.push(`(r.name ILIKE ${like} OR i.kode ILIKE ${like} OR r.kode ILIKE ${like})`);
  }
  if (q.incoming === "true") {
    where.push(`i.status = 'tersimpan' AND (i.received_at >= now() - interval '7 days' OR i.storage_code IS NULL)`);
  }
  if (q.overdue === "true") where.push(`i.status = 'tersimpan' AND i.received_at < now() - interval '90 days'`);
  const manage = inScopeSql(admin, "i.location_id", params);
  if (q.scope === "mine") where.push(manage);

  const rows = await query<InventoryRow & { can_manage: boolean; total_count: string }>(
    `SELECT i.*, r.kode AS report_kode, r.name AS report_name, r.source AS report_source,
            c.name AS category_name, up.file_key AS image_key, l.name AS location_name,
            rb.name AS received_by_name, r.depositor_name, r.depositor_nim_nip, r.depositor_phone,
            ${manage} AS can_manage, count(*) OVER () AS total_count
       FROM inventory_items i
       JOIN reports r ON r.id = i.report_id
       JOIN categories c ON c.id = r.category_id
       JOIN locations l ON l.id = i.location_id
       LEFT JOIN uploads up ON up.id = r.image_upload_id
       LEFT JOIN users rb ON rb.id = i.received_by_id
      WHERE ${where.join(" AND ")}
      ORDER BY i.received_at DESC, i.id DESC
      LIMIT ${p(q.limit)} OFFSET ${p(offsetOf(q))}`,
    params,
  );
  return ok(paged(rows.map((i) => toInventoryDto(i, i.can_manage)), q, Number(rows[0]?.total_count ?? 0)));
});

const CreateSchema = z
  .object({
    reportId: z.string().regex(/^TMU-\d{1,9}$/, "Kode laporan tidak valid."),
    condition: z.enum(["baik", "rusak_ringan", "rusak_berat"]),
    storage: z
      .object({
        locationId: z.number().int().positive(),
        room: z.string().trim().max(60).nullable().optional(),
        cabinet: z.string().trim().max(60).nullable().optional(),
        storageCode: z.string().trim().max(30).nullable().optional(),
      })
      .strict(),
  })
  .strict();

/**
 * POST /api/admin/inventory — laporan temuan PENGGUNA yang barangnya dibawa ke kantor L&F.
 * Status awal mengikuti tahap klaim (tersimpan / menunggu_pengambilan / dijadwalkan_diambil).
 */
export const POST = route(async (req) => {
  const admin = await requireAdmin(req);
  const body = await parseJson(req, CreateSchema);

  const invId = await withTransaction(async (tx) => {
    const pre = await findReportByKode(body.reportId, admin, tx);
    if (!pre) throw notFound("Laporan tidak ditemukan.");
    await lockReports(tx, [pre.id]);
    const r = (await findReportByKode(body.reportId, admin, tx))!;
    if (r.type !== "found") throw conflict("Hanya laporan temuan yang bisa dicatat ke inventory.");
    if (r.inventory_kode) throw conflict(`Laporan ini sudah tercatat di inventory (${r.inventory_kode}).`);
    if (["menunggu_verifikasi", "selesai", "ditolak", "dibatalkan"].includes(r.status)) {
      throw conflict("Laporan harus sudah terverifikasi dan belum ditutup.");
    }
    const loc = await queryOne<{ ok: boolean }>("SELECT is_storage AND active AS ok FROM locations WHERE id = $1", [body.storage.locationId], tx);
    if (!loc?.ok) {
      throw unprocessable("Data yang dikirim tidak valid.", {
        issues: [{ path: "storage.locationId", code: "custom", message: "Lokasi penyimpanan harus kantor/lemari Lost & Found yang aktif." }],
      });
    }
    if (!(await adminCanManageLocation(admin, String(body.storage.locationId), tx))) throw forbidden(OUT_OF_SCOPE);

    const stage = await queryOne<{ approved: boolean; scheduled: boolean }>(
      `SELECT EXISTS (SELECT 1 FROM claims WHERE found_report_id = $1 AND status = 'disetujui') AS approved,
              EXISTS (SELECT 1 FROM handovers WHERE report_id = $1 AND status = 'terjadwal') AS scheduled`,
      [r.id],
      tx,
    );
    const status: InventoryStatus = stage?.scheduled ? "dijadwalkan_diambil" : stage?.approved ? "menunggu_pengambilan" : "tersimpan";
    const s = body.storage;
    const { rows } = await tx.query<{ id: string; kode: string }>(
      `INSERT INTO inventory_items (report_id, location_id, room, cabinet, storage_code, condition, status, received_by_id)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING id, kode`,
      [r.id, s.locationId, s.room || null, s.cabinet || null, s.storageCode || null, body.condition, status, admin.id],
    );
    const inv = rows[0]!;
    // Serah terima aktif ikut menunjuk barang fisik ini.
    await tx.query("UPDATE handovers SET inventory_item_id = $1 WHERE report_id = $2 AND status IN ('menunggu_konfirmasi', 'terjadwal')", [inv.id, r.id]);
    await tx.query(
      `INSERT INTO inventory_history (inventory_item_id, action, after, changed_by_id, note) VALUES ($1, 'diterima', $2, $3, $4)`,
      [inv.id, JSON.stringify({ status, locationId: s.locationId, cabinet: s.cabinet ?? null, storageCode: s.storageCode ?? null }), admin.id, `Barang dari laporan ${r.kode} dibawa ke kantor.`],
    );
    await logAdminActivity(admin.id, "inventory.create", { type: "inventory", ref: inv.kode }, `Mencatat barang fisik ${inv.kode} dari laporan #${r.kode}`, null, tx);
    return inv.id;
  });

  return ok(toInventoryDto((await findInventoryById(invId))!, true), 201);
});
