import { z } from "zod";
import { logAdminActivity } from "@/lib/activity";
import { requireAdmin } from "@/lib/auth";
import { findClaimByKode } from "@/lib/claims";
import { withTransaction } from "@/lib/db";
import { completeHandover, expireStaleHandovers, findHandoverById, toHandoverDto } from "@/lib/handovers";
import { onReportChanged } from "@/lib/hooks";
import { conflict, forbidden, notFound, ok, parseJson, route, unprocessable } from "@/lib/http";
import { findInventoryByKode, toInventoryDto } from "@/lib/inventory";
import { adminCanManageLocation } from "@/lib/locations";
import { lockReports } from "@/lib/locks";

const RetrievalSchema = z
  .object({
    claimId: z.string().regex(/^KLM-\d{1,9}$/, "Kode klaim tidak valid."),
    receiverNimNip: z.string().trim().min(6).max(32),
    identityVerified: z.literal(true, { error: "Identitas pengambil wajib diverifikasi." }),
    ownershipVerified: z.literal(true, { error: "Kepemilikan wajib diverifikasi." }),
    note: z.string().trim().min(5, "Catatan minimal 5 karakter.").max(500),
  })
  .strict();

/**
 * POST /api/admin/inventory/{kode}/retrieval — cadangan pengambilan di kantor tanpa QR.
 * Klaim harus disetujui; efek sama dengan pindai QR (method admin_manual).
 */
export const POST = route<{ kode: string }>(async (req, { params }) => {
  const admin = await requireAdmin(req);
  const { kode } = await params;
  const body = await parseJson(req, RetrievalSchema);
  await expireStaleHandovers();

  const { handoverId, reportIds } = await withTransaction(async (tx) => {
    const invPre = await findInventoryByKode(kode, tx);
    if (!invPre) throw notFound("Barang inventory tidak ditemukan.");
    const claimPre = await findClaimByKode(body.claimId, tx);
    if (!claimPre || claimPre.found_report_id !== invPre.report_id) {
      throw unprocessable("Data yang dikirim tidak valid.", {
        issues: [{ path: "claimId", code: "custom", message: "Klaim tidak terkait dengan barang ini." }],
      });
    }
    await lockReports(tx, [invPre.report_id, claimPre.lost_report_id]);
    const inv = (await findInventoryByKode(kode, tx, true))!;
    if (!(await adminCanManageLocation(admin, inv.location_id, tx))) throw forbidden("Di luar lokasi penugasan Anda.");
    if (["sudah_diambil", "selesai", "tidak_aktif"].includes(inv.status)) throw conflict("Barang ini sudah diambil atau tidak aktif.");
    const claim = (await findClaimByKode(body.claimId, tx, true))!;
    if (claim.status !== "disetujui") throw conflict("Klaim belum disetujui sehingga barang belum dapat diambil.");
    if (claim.claimant_nim_nip !== body.receiverNimNip) {
      throw unprocessable("Data yang dikirim tidak valid.", {
        issues: [{ path: "receiverNimNip", code: "custom", message: "NIM/NIP pengambil tidak sama dengan pengklaim yang disetujui." }],
      });
    }

    // Pakai serah terima aktif bila ada; bila tidak, buat catatan serah terima baru.
    const { rows: active } = await tx.query<{ id: string }>(
      "SELECT id FROM handovers WHERE claim_id = $1 AND status IN ('menunggu_konfirmasi', 'terjadwal') FOR UPDATE",
      [claim.id],
    );
    let hid = active[0]?.id;
    if (!hid) {
      const { rows } = await tx.query<{ id: string }>(
        `INSERT INTO handovers (claim_id, conversation_id, report_id, inventory_item_id, owner_id, holder_id, proposed_by_id,
                                scheduled_at, meeting_location_id, note, status, method)
         VALUES ($1, $2, $3, $4, $5, $6, $7, now(), $8, $9, 'terjadwal', 'admin_manual') RETURNING id`,
        [claim.id, claim.conversation_id, inv.report_id, inv.id, claim.claimant_id, claim.holder_id, admin.id, inv.location_id, body.note],
      );
      hid = rows[0]!.id;
    }
    const h = (await findHandoverById(hid, tx))!;
    const ids = await completeHandover(tx, h, admin.id, "admin_manual");
    await logAdminActivity(
      admin.id,
      "inventory.retrieval",
      { type: "inventory", ref: inv.kode },
      `Mencatat pengambilan ${inv.kode} oleh pengklaim ${claim.kode} (tanpa QR)`,
      { handover: h.kode, note: body.note },
      tx,
    );
    return { handoverId: hid, reportIds: ids };
  });

  for (const id of reportIds) await onReportChanged(id, "handover");
  const h = (await findHandoverById(handoverId))!;
  const inv = (await findInventoryByKode(kode))!;
  return ok({ handover: toHandoverDto(h, admin), inventory: toInventoryDto(inv, true) }, 201);
});
