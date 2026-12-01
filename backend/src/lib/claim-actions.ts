import type { PoolClient } from "pg";
import { canDecide, canViewClaim, findClaimByKode, verifierOf, type ClaimRow } from "./claims";
import { forbidden, notFound } from "./http";
import { adminCanManageLocation } from "./locations";
import { lockReports } from "./locks";
import type { UserRow } from "./users";

/**
 * Muat klaim untuk aksi: cek visibilitas, kunci laporan found (+ lost) dalam urutan id, lalu kunci baris klaim.
 * Urutan kunci laporan → klaim mencegah dua approve bersamaan lolos dan mencegah deadlock.
 */
export async function loadClaimForAction(tx: PoolClient, kode: string, viewer: UserRow): Promise<ClaimRow> {
  const pre = await findClaimByKode(kode, tx);
  if (!pre || !canViewClaim(viewer, pre)) throw notFound("Klaim tidak ditemukan.");
  await lockReports(tx, [pre.found_report_id, pre.lost_report_id]);
  return (await findClaimByKode(kode, tx, true))!;
}

/** Lempar 403 dengan pesan yang tepat bila penonton bukan verifikator klaim ini. */
export async function assertCanDecide(tx: PoolClient, viewer: UserRow, c: ClaimRow): Promise<void> {
  if (await canDecide(viewer, c, tx)) return;
  const verifier = verifierOf(c);
  if (viewer.role === "admin" && verifier === "penemu") throw forbidden("Klaim ini diverifikasi oleh penemu.");
  if (viewer.role === "admin" && !(await adminCanManageLocation(viewer, c.scope_location_id, tx))) {
    throw forbidden("Di luar lokasi penugasan Anda.");
  }
  if (viewer.id === c.holder_id && verifier === "admin") {
    throw forbidden("Klaim ini diputuskan oleh petugas Lost & Found karena ada lebih dari satu klaim atau barang dititipkan.");
  }
  throw forbidden("Kamu bukan verifikator klaim ini.");
}
