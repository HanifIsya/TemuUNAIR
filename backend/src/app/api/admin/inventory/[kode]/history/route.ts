import { requireAdmin } from "@/lib/auth";
import { query } from "@/lib/db";
import { notFound, ok, route } from "@/lib/http";
import { findInventoryByKode } from "@/lib/inventory";

/** GET /api/admin/inventory/{kode}/history — riwayat diterima / pindah / kondisi / status / diambil. */
export const GET = route<{ kode: string }>(async (req, { params }) => {
  await requireAdmin(req);
  const { kode } = await params;
  const inv = await findInventoryByKode(kode);
  if (!inv) throw notFound("Barang inventory tidak ditemukan.");
  const rows = await query<{ action: string; before: unknown; after: unknown; by: string | null; note: string | null; created_at: Date }>(
    `SELECT h.action, h.before, h.after, u.name AS by, h.note, h.created_at
       FROM inventory_history h LEFT JOIN users u ON u.id = h.changed_by_id
      WHERE h.inventory_item_id = $1 ORDER BY h.created_at, h.id`,
    [inv.id],
  );
  return ok(rows.map((h) => ({ action: h.action, before: h.before, after: h.after, by: h.by ?? "Sistem", note: h.note, at: h.created_at.toISOString() })));
});
