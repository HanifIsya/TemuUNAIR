import { queryOne, type Queryable } from "./db";
import { ACCOUNT_STATUS, labelOf, type AccountStatus } from "./status";

export interface UserRow {
  id: string; // BIGINT dikembalikan pg sebagai string
  nim_nip: string;
  password_hash: string;
  name: string;
  email: string | null;
  phone: string | null;
  role: "user" | "admin";
  is_super_admin: boolean;
  lokasi_penugasan_id: string | null;
  civitas_type: "mahasiswa" | "dosen" | "tendik" | null;
  faculty: string | null;
  study_program: string | null;
  position: string | null;
  avatar_url: string | null;
  status: AccountStatus;
  status_reason: string | null;
  notification_prefs: Record<string, boolean>;
  token_version: number;
  last_login_at: Date | null;
  // dari join lokasi
  lokasi_name?: string | null;
  lokasi_path?: string | null;
}

/** Query user + nama & path lokasi penugasan ("Kampus B › Perpustakaan Kampus B"). */
const USER_SELECT = `
  WITH RECURSIVE chain AS (
    SELECT l.id, l.parent_id, l.name, 0 AS depth
      FROM locations l
      JOIN users u0 ON u0.lokasi_penugasan_id = l.id
     WHERE u0.id = $1
    UNION ALL
    SELECT p.id, p.parent_id, p.name, c.depth + 1
      FROM locations p JOIN chain c ON p.id = c.parent_id
  )
  SELECT u.*,
         (SELECT name FROM chain WHERE depth = 0) AS lokasi_name,
         (SELECT string_agg(name, ' › ' ORDER BY depth DESC) FROM chain) AS lokasi_path
    FROM users u
   WHERE u.id = $1`;

export function findUserById(id: string | number, client?: Queryable): Promise<UserRow | null> {
  return queryOne<UserRow>(USER_SELECT, [id], client);
}

export function findUserByNimNip(nimNip: string, client?: Queryable): Promise<UserRow | null> {
  return queryOne<UserRow>("SELECT * FROM users WHERE nim_nip = $1", [nimNip], client);
}

export function initialsOf(name: string): string {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  return parts
    .slice(0, 2)
    .map((p) => p[0]!.toUpperCase())
    .join("");
}

/** Nama tampilan publik: nama depan + inisial nama belakang ("Dimas A."). */
export function publicName(name: string): string {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (parts.length <= 1) return parts[0] ?? "";
  return `${parts[0]} ${parts[1]![0]!.toUpperCase()}.`;
}

/** Bentuk `User` (me) sesuai docs/api-contract.md §1.10. Tidak pernah memuat password_hash/token_version. */
export function toUserDto(u: UserRow) {
  return {
    id: Number(u.id),
    nimNip: u.nim_nip,
    name: u.name,
    initials: initialsOf(u.name),
    email: u.email,
    phone: u.phone,
    role: u.role,
    isSuperAdmin: u.is_super_admin,
    civitasType: u.civitas_type,
    faculty: u.faculty,
    studyProgram: u.study_program,
    position: u.position,
    lokasiPenugasan:
      u.lokasi_penugasan_id != null
        ? { id: Number(u.lokasi_penugasan_id), name: u.lokasi_name ?? null, path: u.lokasi_path ?? null }
        : null,
    avatarUrl: u.avatar_url,
    status: u.status,
    statusLabel: labelOf(ACCOUNT_STATUS, u.status),
    verified: true, // akun institusi; tidak ada registrasi publik
    notificationPrefs: u.notification_prefs,
  };
}

export type UserDto = ReturnType<typeof toUserDto>;
