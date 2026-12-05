import { z } from "zod";
import { toAdminUserRow } from "@/lib/admin-users";
import { requireAdmin } from "@/lib/auth";
import { query } from "@/lib/db";
import { escapeLike } from "@/lib/format";
import { ok, parseQuery, route } from "@/lib/http";
import { PaginationSchema, offsetOf, paged } from "@/lib/pagination";
import type { UserRow } from "@/lib/users";

const Query = PaginationSchema.extend({
  q: z.string().trim().max(100).optional(),
  faculty: z.string().trim().max(120).optional(),
  studyProgram: z.string().trim().max(120).optional(),
  status: z.enum(["aktif", "ditangguhkan", "diblokir"]).optional(),
  role: z.enum(["user", "admin"]).optional(),
});

/** GET /api/admin/users — cari nama / NIM / NIP; tanpa email & telepon (privasi). */
export const GET = route(async (req) => {
  await requireAdmin(req);
  const q = parseQuery(req, Query);
  const params: unknown[] = [];
  const p = (v: unknown) => {
    params.push(v);
    return `$${params.length}`;
  };
  const where = ["true"];
  if (q.q) {
    const like = p(`%${escapeLike(q.q)}%`);
    where.push(`(name ILIKE ${like} OR nim_nip ILIKE ${like})`);
  }
  if (q.faculty) where.push(`faculty = ${p(q.faculty)}`);
  if (q.studyProgram) where.push(`study_program = ${p(q.studyProgram)}`);
  if (q.status) where.push(`status = ${p(q.status)}`);
  if (q.role) where.push(`role = ${p(q.role)}`);
  const rows = await query<UserRow & { total_count: string }>(
    `SELECT *, count(*) OVER () AS total_count FROM users WHERE ${where.join(" AND ")}
      ORDER BY name, id LIMIT ${p(q.limit)} OFFSET ${p(offsetOf(q))}`,
    params,
  );
  return ok(paged(rows.map(toAdminUserRow), q, Number(rows[0]?.total_count ?? 0)));
});
