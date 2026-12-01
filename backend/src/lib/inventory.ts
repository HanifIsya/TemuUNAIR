import { queryOne, type Queryable } from "./db";
import { CONDITION, INVENTORY_STATUS, labelOf, type InventoryStatus } from "./status";
import { fileUrl } from "./uploads";

export interface InventoryRow {
  id: string;
  kode: string;
  report_id: string;
  location_id: string;
  room: string | null;
  cabinet: string | null;
  storage_code: string | null;
  condition: keyof typeof CONDITION;
  status: InventoryStatus;
  status_reason: string | null;
  received_at: Date;
  // join
  report_kode: string;
  report_name: string;
  report_source: "user" | "admin_titip";
  category_name: string;
  image_key: string | null;
  location_name: string;
  received_by_name: string | null;
  depositor_name: string | null;
  depositor_nim_nip: string | null;
  depositor_phone: string | null;
}

const INVENTORY_SELECT = `
  SELECT i.*, r.kode AS report_kode, r.name AS report_name, r.source AS report_source,
         c.name AS category_name, up.file_key AS image_key, l.name AS location_name,
         rb.name AS received_by_name, r.depositor_name, r.depositor_nim_nip, r.depositor_phone
    FROM inventory_items i
    JOIN reports r ON r.id = i.report_id
    JOIN categories c ON c.id = r.category_id
    JOIN locations l ON l.id = i.location_id
    LEFT JOIN uploads up ON up.id = r.image_upload_id
    LEFT JOIN users rb ON rb.id = i.received_by_id`;

export function findInventoryByKode(kode: string, client?: Queryable, forUpdate = false) {
  if (!/^INV-\d{1,9}$/.test(kode)) return Promise.resolve(null);
  return queryOne<InventoryRow>(`${INVENTORY_SELECT} WHERE i.kode = $1${forUpdate ? " FOR UPDATE OF i" : ""}`, [kode], client);
}

export function findInventoryById(id: string, client?: Queryable) {
  return queryOne<InventoryRow>(`${INVENTORY_SELECT} WHERE i.id = $1`, [id], client);
}

/** Bentuk `InventoryItem` (api-contract §1.3). */
export function toInventoryDto(i: InventoryRow, canManage: boolean) {
  const storageParts = [i.cabinet, i.storage_code].filter(Boolean).join(" ");
  const overdue = i.status === "tersimpan" && Date.now() - i.received_at.getTime() > 90 * 86_400_000;
  return {
    id: i.kode,
    reportId: i.report_kode,
    name: i.report_name,
    image: fileUrl(i.image_key),
    storage: storageParts ? `${i.location_name} • ${storageParts}` : i.location_name,
    condition: labelOf(CONDITION, i.condition),
    status: i.status,
    statusLabel: labelOf(INVENTORY_STATUS, i.status),
    conditionCode: i.condition,
    category: i.category_name,
    storageDetail: {
      locationId: Number(i.location_id),
      location: i.location_name,
      room: i.room,
      cabinet: i.cabinet,
      storageCode: i.storage_code,
    },
    receivedAt: i.received_at.toISOString(),
    receivedBy: i.received_by_name,
    depositor:
      i.depositor_name || i.depositor_nim_nip || i.depositor_phone
        ? { name: i.depositor_name, nimNip: i.depositor_nim_nip, phone: i.depositor_phone }
        : null,
    source: i.report_source,
    overdue,
    canManage,
  };
}

/**
 * Ubah status inventory milik sebuah laporan (bila ada) + catat inventory_history.
 * `from` membatasi status asal yang boleh diubah (mis. hanya tersimpan → menunggu_pengambilan).
 */
export async function setInventoryStatusForReport(
  client: Queryable,
  reportId: string,
  from: InventoryStatus[],
  to: InventoryStatus,
  changedById: string | null,
  note: string,
  action: "ubah_status" | "diambil" = "ubah_status",
): Promise<void> {
  const { rows } = await client.query<{ id: string; status: InventoryStatus }>(
    "SELECT id, status FROM inventory_items WHERE report_id = $1 FOR UPDATE",
    [reportId],
  );
  const item = rows[0];
  if (!item || !from.includes(item.status) || item.status === to) return;
  await client.query("UPDATE inventory_items SET status = $1 WHERE id = $2", [to, item.id]);
  await client.query(
    `INSERT INTO inventory_history (inventory_item_id, action, before, after, changed_by_id, note)
     VALUES ($1, $2, $3, $4, $5, $6)`,
    [item.id, action, JSON.stringify({ status: item.status }), JSON.stringify({ status: to }), changedById, note],
  );
}
