import { locationSubtreeSql } from "./locations";
import type { UserRow } from "./users";

export const OUT_OF_SCOPE = "Di luar lokasi penugasan Anda.";

/**
 * Kondisi SQL "lokasi `expr` berada di wilayah admin" (subtree lokasi_penugasan).
 * Super admin → selalu true. Parameter lokasi ditambahkan ke `params`.
 * Dipakai untuk filter scope=mine dan kolom can_manage pada daftar.
 */
export function inScopeSql(admin: UserRow, expr: string, params: unknown[]): string {
  if (admin.is_super_admin) return "true";
  params.push(admin.lokasi_penugasan_id);
  return `(${expr}) IN ${locationSubtreeSql(params.length)}`;
}
