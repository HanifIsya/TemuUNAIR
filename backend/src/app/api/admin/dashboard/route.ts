import { z } from "zod";
import { inScopeSql } from "@/lib/admin-scope";
import { computeAnalytics, resolvePeriod } from "@/lib/analytics";
import { requireAdmin } from "@/lib/auth";
import { pool, query, queryOne } from "@/lib/db";
import { ok, parseQuery, route } from "@/lib/http";
import { VERIFIED_ACTIVE_STATUSES, loadMatchConfig } from "@/lib/matching/engine";
import { REPORT_SELECT, toReportDto, type ReportRow } from "@/lib/reports";

const MONTHS_SHORT = ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"];
const Query = z.object({ scope: z.enum(["mine", "all"]).default("mine") });

/**
 * GET /api/admin/dashboard — ringkasan operasional. scope=mine (default): laporan/inventory/klaim di wilayah
 * lokasi penugasan (lokasi simpan untuk barang fisik, selain itu lokasi kejadian); super admin = semua.
 */
export const GET = route(async (req) => {
  const admin = await requireAdmin(req);
  const q = parseQuery(req, Query);
  const mine = q.scope === "mine" && !admin.is_super_admin;
  const config = await loadMatchConfig(pool());

  // Kondisi wilayah untuk laporan (alias r + inv) dan inventory (alias i).
  const rp: unknown[] = [];
  const rScope = mine ? inScopeSql(admin, "COALESCE(inv.location_id, r.location_id)", rp) : "true";

  const totals = await queryOne<Record<string, string>>(
    `SELECT count(*) AS reports,
            count(*) FILTER (WHERE r.type = 'lost') AS lost,
            count(*) FILTER (WHERE r.type = 'found') AS found,
            count(*) FILTER (WHERE r.status = ANY($${rp.length + 1})) AS active,
            count(*) FILTER (WHERE r.status = 'menunggu_verifikasi') AS pending,
            count(*) FILTER (WHERE r.type = 'found' AND r.status = 'selesai') AS returned
       FROM reports r LEFT JOIN inventory_items inv ON inv.report_id = r.id
      WHERE ${rScope}`,
    [...rp, VERIFIED_ACTIVE_STATUSES],
  );

  const ip: unknown[] = [];
  const iScope = mine ? inScopeSql(admin, "i.location_id", ip) : "true";
  const stored = await queryOne<{ n: string }>(
    `SELECT count(*) AS n FROM inventory_items i
      WHERE i.status IN ('tersimpan', 'menunggu_pengambilan', 'dijadwalkan_diambil') AND ${iScope}`,
    ip,
  );

  const claims = await queryOne<{ pending: string; disputed: string; admin_pending: string }>(
    `SELECT count(*) FILTER (WHERE cl.status = 'menunggu_verifikasi') AS pending,
            count(*) FILTER (WHERE cl.status = 'menunggu_verifikasi' AND cl.disputed) AS disputed,
            count(*) FILTER (WHERE cl.status = 'menunggu_verifikasi' AND (cl.disputed OR r.source = 'admin_titip')) AS admin_pending
       FROM claims cl JOIN reports r ON r.id = cl.found_report_id LEFT JOIN inventory_items inv ON inv.report_id = r.id
      WHERE ${rScope}`,
    rp,
  );

  const matches = await queryOne<{ fresh: string; review: string }>(
    `SELECT count(*) FILTER (WHERE m.score >= $${rp.length + 1}) AS fresh,
            count(*) FILTER (WHERE m.band = 'tinjau') AS review
       FROM matches m JOIN reports r ON r.id = m.found_report_id LEFT JOIN inventory_items inv ON inv.report_id = r.id
      WHERE m.status = 'baru' AND ${rScope}`,
    [...rp, config.minScore],
  );

  const flags = await queryOne<{ n: string }>(
    `SELECT count(*) AS n FROM content_flags f JOIN reports r ON r.id = f.report_id
       LEFT JOIN inventory_items inv ON inv.report_id = r.id
      WHERE f.status = 'baru' AND ${rScope}`,
    rp,
  );

  const users = await queryOne<{ n: string }>("SELECT count(*) AS n FROM users WHERE role = 'user'");

  // Tren 6 bulan terakhir berdasarkan tanggal laporan dibuat (WIB).
  const trend = await query<{ month: string; lost: string; found: string }>(
    `WITH months AS (
       SELECT to_char(g, 'YYYY-MM') AS month
         FROM generate_series(date_trunc('month', (now() AT TIME ZONE 'Asia/Jakarta')) - interval '5 months',
                              date_trunc('month', (now() AT TIME ZONE 'Asia/Jakarta')), interval '1 month') g
     )
     SELECT m.month,
            count(r.id) FILTER (WHERE r.type = 'lost') AS lost,
            count(r.id) FILTER (WHERE r.type = 'found') AS found
       FROM months m
       LEFT JOIN (reports r LEFT JOIN inventory_items inv ON inv.report_id = r.id)
         ON to_char(r.created_at AT TIME ZONE 'Asia/Jakarta', 'YYYY-MM') = m.month AND ${rScope}
      GROUP BY m.month ORDER BY m.month`,
    rp,
  );

  // Deposit fisik baru: inventory tersimpan ≤ 7 hari atau belum punya kode simpan.
  const depParams: unknown[] = [admin.id];
  const depScope = mine ? inScopeSql(admin, "inv.location_id", depParams) : "true";
  const deposits = await query<ReportRow & { total_count: string }>(
    `${REPORT_SELECT.replace("SELECT r.*,", "SELECT r.*, count(*) OVER () AS total_count,")}
      WHERE inv.status = 'tersimpan' AND (inv.received_at >= now() - interval '7 days' OR inv.storage_code IS NULL)
        AND ${depScope}
      ORDER BY inv.received_at DESC LIMIT 5`,
    depParams,
  );

  const activity = await query<{ description: string; by: string; created_at: Date }>(
    `SELECT l.description, u.name AS by, l.created_at FROM admin_activity_logs l JOIN users u ON u.id = l.admin_id
      ORDER BY l.created_at DESC, l.id DESC LIMIT 5`,
  );

  const success = await computeAnalytics(resolvePeriod("30d"), {
    locationId: mine ? admin.lokasi_penugasan_id : null,
    minScore: config.minScore,
  });

  const n = (v: string | null | undefined) => Number(v ?? 0);
  const pendingVerification = n(totals?.pending);
  return ok({
    admin: { name: admin.name, lokasiPenugasan: admin.lokasi_path ?? null, isSuperAdmin: admin.is_super_admin },
    scope: mine ? "mine" : "all",
    totals: {
      reports: n(totals?.reports),
      lost: n(totals?.lost),
      found: n(totals?.found),
      activeReports: n(totals?.active),
      pendingVerification,
      inventoryStored: n(stored?.n),
      claimsPending: n(claims?.pending),
      claimsDisputed: n(claims?.disputed),
      returned: n(totals?.returned),
      users: n(users?.n),
    },
    successRate: success.successHandoverRate,
    matches: { new: n(matches?.fresh), needsReview: n(matches?.review) },
    monthlyTrend: trend.map((t) => ({ month: t.month, label: MONTHS_SHORT[Number(t.month.slice(5, 7)) - 1], lost: n(t.lost), found: n(t.found) })),
    incomingDeposits: { count: n(deposits[0]?.total_count), items: deposits.map((r) => toReportDto(r, admin)) },
    recentActivity: activity.map((a) => ({ description: a.description, by: a.by, at: a.created_at.toISOString() })),
    tools: {
      reportsNeedingAttention: pendingVerification + n(claims?.admin_pending) + n(flags?.n),
      inventoryStored: n(stored?.n),
      registeredUsers: n(users?.n),
      matchMinScore: config.minScore,
    },
  });
});
