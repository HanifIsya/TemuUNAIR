import { pool, type Queryable } from "./db";

export type NotificationType = "match" | "chat" | "appointment" | "report" | "claim" | "handover" | "system";

export interface NotificationRow {
  id: string;
  user_id: string;
  type: NotificationType;
  title: string;
  body: string;
  link: { route: string; refId: string } | null;
  read_at: Date | null;
  created_at: Date;
}

/** Membuat notifikasi in-app. `link.route` memakai nama route FE (item, chat-room, …). */
export async function notify(
  userId: string | number,
  type: NotificationType,
  title: string,
  body: string,
  link: { route: string; refId: string } | null = null,
  client: Queryable = pool(),
): Promise<void> {
  await client.query(
    `INSERT INTO notifications (user_id, type, title, body, link) VALUES ($1, $2, $3, $4, $5)`,
    [userId, type, title, body, link ? JSON.stringify(link) : null],
  );
}

/** Bentuk `AppNotification` (cocok dengan models.dart). */
export function toNotificationDto(n: NotificationRow) {
  return {
    id: Number(n.id),
    type: n.type,
    title: n.title,
    text: n.body,
    unread: n.read_at == null,
    createdAt: n.created_at.toISOString(),
    link: n.link,
  };
}

/**
 * Notifikasi ke semua admin aktif yang berwenang atas lokasi tersebut (wilayah penugasan atau super admin).
 */
export async function notifyAdminsFor(
  locationId: string,
  type: NotificationType,
  title: string,
  body: string,
  link: { route: string; refId: string } | null,
  client: Queryable,
  exceptUserId?: string,
): Promise<void> {
  const { rows } = await client.query<{ id: string }>(
    `WITH RECURSIVE up AS (
       SELECT id, parent_id FROM locations WHERE id = $1
       UNION ALL SELECT l.id, l.parent_id FROM locations l JOIN up ON l.id = up.parent_id
     )
     SELECT u.id FROM users u
      WHERE u.role = 'admin' AND u.status = 'aktif'
        AND (u.is_super_admin OR u.lokasi_penugasan_id IN (SELECT id FROM up))`,
    [locationId],
  );
  for (const r of rows) {
    if (r.id === exceptUserId) continue;
    await notify(r.id, type, title, body, link, client);
  }
}
