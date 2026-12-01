/**
 * Analitik admin (README §6.4, api-contract §9 Analitik, backend-design §5.6).
 *
 * Periode memakai TANGGAL KEJADIAN laporan (`occurred_date`, WIB) — bukan tanggal input — agar angka
 * mencerminkan kapan barang hilang/ditemukan. "Laporan sah" = semua status kecuali `menunggu_verifikasi`
 * dan `ditolak`. Filter `locationId` mencakup lokasi itu beserta turunannya (lokasi kejadian laporan).
 *
 * Definisi:
 *  - totals.lost / found      : jumlah laporan sah per jenis dalam periode
 *  - totals.returned          : laporan temuan sah berstatus `selesai`
 *  - totals.inventoryStored   : SNAPSHOT saat ini — inventory tersimpan/menunggu/dijadwalkan diambil
 *                               (filter lokasi = lokasi simpan), tidak dibatasi periode
 *  - successHandoverRate.value: round(100 × returned ÷ found); null bila found = 0
 *    deltaVsPrev             : value − value periode sebelumnya (panjang sama), 1 desimal; null bila salah satu null
 *  - avgReturnDays            : rata-rata (handover.completed_at − waktu kejadian laporan temuan) dalam hari,
 *                               1 desimal; waktu kejadian = occurred_date + occurred_time (12.00 bila kosong) WIB
 *  - matchingEffectiveness    : round(100 × serah terima selesai yang klaimnya punya match ≥ minScore
 *                               ÷ semua serah terima selesai); null bila belum ada
 *  - trend                    : jumlah lost/found per hari (periode ≤ 31 hari) atau per bulan
 *  - byCategory / byLocation  : jumlah laporan sah per kategori / per lokasi kejadian, urut terbanyak
 *  - inventoryActivity        : inventory dari laporan dalam periode — received (semua), retrieved
 *                               (sudah_diambil/selesai)
 *  - claims                   : klaim atas laporan temuan dalam periode — submitted, approved
 *                               (disetujui/selesai), rejected (ditolak), disputed (flag sengketa)
 *  - matching                 : match yang sisi temuannya dalam periode — generated, per band,
 *                               leadingToHandover (dipakai klaim yang selesai)
 */
import { query, queryOne, type Queryable } from "./db";
import { todayWib } from "./format";
import { unprocessable } from "./http";

const MONTHS_SHORT = ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"];
export const PERIODS = ["7d", "30d", "1y", "semester", "custom"] as const;
export type Period = (typeof PERIODS)[number];

export interface Range {
  from: string;
  to: string;
  label: string;
}

function addDays(date: string, days: number): string {
  const [y, m, d] = date.split("-").map(Number) as [number, number, number];
  return new Date(Date.UTC(y, m - 1, d + days)).toISOString().slice(0, 10);
}

export function daysBetween(from: string, to: string): number {
  return Math.round((Date.parse(`${to}T00:00:00Z`) - Date.parse(`${from}T00:00:00Z`)) / 86_400_000) + 1;
}

/**
 * Semester akademik: Ganjil = Agustus–Januari, Genap = Februari–Juli.
 * Rentang semester berjalan dipotong sampai hari ini.
 */
export function semesterOf(date: string): Range & { end: string } {
  const [y, m] = date.split("-").map(Number) as [number, number];
  if (m >= 8) return { from: `${y}-08-01`, end: `${y + 1}-01-31`, to: date, label: `Semester Ganjil ${y}/${y + 1}` };
  if (m === 1) return { from: `${y - 1}-08-01`, end: `${y}-01-31`, to: date, label: `Semester Ganjil ${y - 1}/${y}` };
  return { from: `${y}-02-01`, end: `${y}-07-31`, to: date, label: `Semester Genap ${y - 1}/${y}` };
}

export function resolvePeriod(period: Period, from?: string, to?: string, today = todayWib()): Range {
  switch (period) {
    case "7d":
      return { from: addDays(today, -6), to: today, label: "7 hari" };
    case "30d":
      return { from: addDays(today, -29), to: today, label: "30 hari" };
    case "1y":
      return { from: addDays(today, -364), to: today, label: "1 tahun" };
    case "semester": {
      const s = semesterOf(today);
      return { from: s.from, to: today < s.end ? today : s.end, label: s.label };
    }
    case "custom": {
      const issues = [];
      if (!from) issues.push({ path: "from", code: "required", message: "from wajib untuk period=custom." });
      if (!to) issues.push({ path: "to", code: "required", message: "to wajib untuk period=custom." });
      if (from && to && from > to) issues.push({ path: "to", code: "custom", message: "to harus ≥ from." });
      if (from && to && from <= to && daysBetween(from, to) > 731) {
        issues.push({ path: "to", code: "custom", message: "Rentang maksimal 2 tahun." });
      }
      if (issues.length) throw unprocessable("Parameter query tidak valid.", { issues });
      return { from: from!, to: to!, label: `${from} s.d. ${to}` };
    }
  }
}

/** CTE laporan sah dalam periode. Parameter: $1 from, $2 to, $3 locationId|null. */
const REP_CTE = `
  WITH RECURSIVE sub AS (
    SELECT id FROM locations WHERE id = $3::bigint
    UNION ALL SELECT l.id FROM locations l JOIN sub ON l.parent_id = sub.id
  ),
  rep AS (
    SELECT r.* FROM reports r
     WHERE r.occurred_date BETWEEN $1::date AND $2::date
       AND r.status NOT IN ('menunggu_verifikasi', 'ditolak')
       AND ($3::bigint IS NULL OR r.location_id IN (SELECT id FROM sub))
  )`;

async function successRate(client: Queryable | undefined, from: string, to: string, locationId: string | null) {
  const row = await queryOne<{ found: string; returned: string }>(
    `${REP_CTE}
     SELECT count(*) FILTER (WHERE type = 'found') AS found,
            count(*) FILTER (WHERE type = 'found' AND status = 'selesai') AS returned
       FROM rep`,
    [from, to, locationId],
    client,
  );
  const found = Number(row?.found ?? 0);
  const returned = Number(row?.returned ?? 0);
  return { found, returned, value: found === 0 ? null : Math.round((100 * returned) / found) };
}

export async function computeAnalytics(
  range: Range,
  opts: { locationId: string | null; minScore: number },
  client?: Queryable,
) {
  const p = [range.from, range.to, opts.locationId];

  const totals = await queryOne<{ lost: string; found: string; returned: string }>(
    `${REP_CTE}
     SELECT count(*) FILTER (WHERE type = 'lost') AS lost,
            count(*) FILTER (WHERE type = 'found') AS found,
            count(*) FILTER (WHERE type = 'found' AND status = 'selesai') AS returned
       FROM rep`,
    p,
    client,
  );
  const stored = await queryOne<{ n: string }>(
    `WITH RECURSIVE sub AS (
       SELECT id FROM locations WHERE id = $1::bigint
       UNION ALL SELECT l.id FROM locations l JOIN sub ON l.parent_id = sub.id
     )
     SELECT count(*) AS n FROM inventory_items i
      WHERE i.status IN ('tersimpan', 'menunggu_pengambilan', 'dijadwalkan_diambil')
        AND ($1::bigint IS NULL OR i.location_id IN (SELECT id FROM sub))`,
    [opts.locationId],
    client,
  );

  const current = await successRate(client, range.from, range.to, opts.locationId);
  const len = daysBetween(range.from, range.to);
  const prevTo = addDays(range.from, -1);
  const prev = await successRate(client, addDays(prevTo, -(len - 1)), prevTo, opts.locationId);
  const delta = current.value != null && prev.value != null ? Math.round((current.value - prev.value) * 10) / 10 : null;

  const handovers = await queryOne<{ total: string; effective: string; avg_days: string | null }>(
    `${REP_CTE}
     SELECT count(*) AS total,
            count(*) FILTER (WHERE EXISTS (
              SELECT 1 FROM matches m
               WHERE (m.id = c.match_id OR (m.lost_report_id = c.lost_report_id AND m.found_report_id = c.found_report_id))
                 AND m.score >= $4)) AS effective,
            avg(extract(epoch FROM h.completed_at
                - ((f.occurred_date + COALESCE(f.occurred_time, time '12:00')) AT TIME ZONE 'Asia/Jakarta')) / 86400) AS avg_days
       FROM handovers h
       JOIN rep f ON f.id = h.report_id
       JOIN claims c ON c.id = h.claim_id
      WHERE h.status = 'selesai'`,
    [...p, opts.minScore],
    client,
  );
  const hTotal = Number(handovers?.total ?? 0);

  const daily = len <= 31;
  const trendRows = await query<{ bucket: string; lost: string; found: string }>(
    `${REP_CTE},
     buckets AS (
       SELECT to_char(g, $4) AS bucket
         FROM generate_series(date_trunc($5, $1::date), $2::date, ('1 ' || $5)::interval) g
     )
     SELECT b.bucket,
            count(rep.id) FILTER (WHERE rep.type = 'lost') AS lost,
            count(rep.id) FILTER (WHERE rep.type = 'found') AS found
       FROM buckets b
       LEFT JOIN rep ON to_char(rep.occurred_date, $4) = b.bucket
      GROUP BY b.bucket ORDER BY b.bucket`,
    [...p, daily ? "YYYY-MM-DD" : "YYYY-MM", daily ? "day" : "month"],
    client,
  );

  const byCategory = await query<{ category: string; count: string }>(
    `${REP_CTE}
     SELECT c.name AS category, count(*) AS count FROM rep JOIN categories c ON c.id = rep.category_id
      GROUP BY c.name ORDER BY count(*) DESC, c.name`,
    p,
    client,
  );
  const byLocation = await query<{ location: string; count: string }>(
    `${REP_CTE}
     SELECT l.name AS location, count(*) AS count FROM rep JOIN locations l ON l.id = rep.location_id
      GROUP BY l.name ORDER BY count(*) DESC, l.name`,
    p,
    client,
  );
  const inventory = await queryOne<{ received: string; retrieved: string }>(
    `${REP_CTE}
     SELECT count(*) AS received, count(*) FILTER (WHERE i.status IN ('sudah_diambil', 'selesai')) AS retrieved
       FROM inventory_items i JOIN rep ON rep.id = i.report_id`,
    p,
    client,
  );
  const claims = await queryOne<Record<string, string>>(
    `${REP_CTE}
     SELECT count(*) AS submitted,
            count(*) FILTER (WHERE c.status IN ('disetujui', 'selesai')) AS approved,
            count(*) FILTER (WHERE c.status = 'ditolak') AS rejected,
            count(*) FILTER (WHERE c.disputed) AS disputed
       FROM claims c JOIN rep f ON f.id = c.found_report_id`,
    p,
    client,
  );
  const matching = await queryOne<Record<string, string>>(
    `${REP_CTE}
     SELECT count(*) AS generated,
            count(*) FILTER (WHERE m.band = 'tinggi') AS high,
            count(*) FILTER (WHERE m.band = 'tinjau') AS review,
            count(*) FILTER (WHERE m.band = 'rendah') AS low,
            count(*) FILTER (WHERE EXISTS (
              SELECT 1 FROM claims c WHERE c.status = 'selesai'
                 AND (c.match_id = m.id OR (c.lost_report_id = m.lost_report_id AND c.found_report_id = m.found_report_id))
            )) AS leading
       FROM matches m JOIN rep f ON f.id = m.found_report_id`,
    p,
    client,
  );

  const n = (v: string | null | undefined) => Number(v ?? 0);
  return {
    period: { from: range.from, to: range.to, label: range.label },
    totals: {
      lost: n(totals?.lost),
      found: n(totals?.found),
      returned: n(totals?.returned),
      inventoryStored: n(stored?.n),
    },
    successHandoverRate: { value: current.value, deltaVsPrev: delta },
    avgReturnDays: handovers?.avg_days != null ? Math.round(Number(handovers.avg_days) * 10) / 10 : null,
    matchingEffectiveness: hTotal === 0 ? null : Math.round((100 * n(handovers?.effective)) / hTotal),
    trend: trendRows.map((t) => ({
      bucket: t.bucket,
      label: daily
        ? `${Number(t.bucket.slice(8, 10))} ${MONTHS_SHORT[Number(t.bucket.slice(5, 7)) - 1]}`
        : MONTHS_SHORT[Number(t.bucket.slice(5, 7)) - 1]!,
      lost: n(t.lost),
      found: n(t.found),
    })),
    byCategory: byCategory.map((r) => ({ category: r.category, count: n(r.count) })),
    byLocation: byLocation.map((r) => ({ location: r.location, count: n(r.count) })),
    inventoryActivity: { received: n(inventory?.received), retrieved: n(inventory?.retrieved) },
    claims: {
      submitted: n(claims?.submitted),
      approved: n(claims?.approved),
      rejected: n(claims?.rejected),
      disputed: n(claims?.disputed),
    },
    matching: {
      generated: n(matching?.generated),
      high: n(matching?.high),
      review: n(matching?.review),
      low: n(matching?.low),
      leadingToHandover: n(matching?.leading),
    },
  };
}
