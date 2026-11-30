import { pool, type Queryable } from "./db";

/** Mencatat aksi admin ke admin_activity_logs (wajib untuk setiap mutasi admin). */
export async function logAdminActivity(
  adminId: string | number,
  action: string,
  entity: { type: string; ref: string },
  description: string,
  metadata: Record<string, unknown> | null = null,
  client: Queryable = pool(),
): Promise<void> {
  await client.query(
    `INSERT INTO admin_activity_logs (admin_id, action, entity_type, entity_ref, description, metadata)
     VALUES ($1, $2, $3, $4, $5, $6)`,
    [adminId, action, entity.type, entity.ref, description, metadata ? JSON.stringify(metadata) : null],
  );
}
