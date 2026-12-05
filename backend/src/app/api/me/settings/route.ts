import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { query } from "@/lib/db";
import { ok, parseJson, route } from "@/lib/http";
import { findUserById, toUserDto } from "@/lib/users";

const SettingsSchema = z
  .object({
    notificationPrefs: z
      .object({
        match: z.boolean().optional(),
        chat: z.boolean().optional(),
        handoverReminder: z.boolean().optional(),
      })
      .strict(),
  })
  .strict();

/** PATCH /api/me/settings — preferensi notifikasi (digabung dengan nilai lama). */
export const PATCH = route(async (req) => {
  const user = await requireUser(req);
  const { notificationPrefs } = await parseJson(req, SettingsSchema);
  await query("UPDATE users SET notification_prefs = notification_prefs || $1::jsonb WHERE id = $2", [
    JSON.stringify(notificationPrefs),
    user.id,
  ]);
  return ok(toUserDto((await findUserById(user.id))!));
});
