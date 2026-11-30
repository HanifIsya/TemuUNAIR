import { requireUser } from "@/lib/auth";
import { ok, route } from "@/lib/http";
import { toUserDto } from "@/lib/users";

/** GET /api/auth/me — validasi sesi (dipakai splash screen). */
export const GET = route(async (req) => {
  const user = await requireUser(req);
  return ok(toUserDto(user));
});
