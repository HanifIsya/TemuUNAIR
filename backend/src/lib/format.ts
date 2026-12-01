const MONTHS_SHORT = ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"];
const WIB_OFFSET_MS = 7 * 60 * 60 * 1000;

/** 'YYYY-MM-DD' (+ 'HH:MM[:SS]') → "12 Okt 2025, 09.40" (tanpa jam bila null). */
export function dateLabel(date: string, time: string | null): string {
  const [y, m, d] = date.split("-").map(Number) as [number, number, number];
  const base = `${d} ${MONTHS_SHORT[m - 1]} ${y}`;
  return time ? `${base}, ${time.slice(0, 5).replace(":", ".")}` : base;
}

/** 'HH:MM:SS' → 'HH:MM'. */
export function shortTime(time: string | null): string | null {
  return time ? time.slice(0, 5) : null;
}

/** Tanggal hari ini di WIB sebagai 'YYYY-MM-DD'. */
export function todayWib(): string {
  return new Date(Date.now() + WIB_OFFSET_MS).toISOString().slice(0, 10);
}

/** Escape karakter wildcard LIKE (%, _, \). */
export function escapeLike(s: string): string {
  return s.replace(/[\\%_]/g, (c) => `\\${c}`);
}

const MONTHS_LONG = [
  "Januari", "Februari", "Maret", "April", "Mei", "Juni",
  "Juli", "Agustus", "September", "Oktober", "November", "Desember",
];
const DAYS_SHORT = ["Min", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab"];

/** Komponen tanggal/waktu di WIB. */
function wibParts(d: Date) {
  const w = new Date(d.getTime() + WIB_OFFSET_MS);
  return {
    y: w.getUTCFullYear(),
    m: w.getUTCMonth(),
    d: w.getUTCDate(),
    dow: w.getUTCDay(),
    hhmm: `${String(w.getUTCHours()).padStart(2, "0")}.${String(w.getUTCMinutes()).padStart(2, "0")}`,
    dayIndex: Math.floor(w.getTime() / 86_400_000),
  };
}

/** "12 Oktober 2025" (WIB). */
export function longDateLabel(d: Date): string {
  const p = wibParts(d);
  return `${p.d} ${MONTHS_LONG[p.m]} ${p.y}`;
}

/** "13.00 WIB". */
export function wibTimeLabel(d: Date): string {
  return `${wibParts(d).hhmm} WIB`;
}

/**
 * Label relatif untuk daftar chat (api-contract §1.4): "HH.mm" hari ini, "Kemarin",
 * nama hari singkat (≤ 7 hari), selain itu "d MMM".
 */
export function relativeDayLabel(d: Date, now = new Date()): string {
  const p = wibParts(d);
  const diff = wibParts(now).dayIndex - p.dayIndex;
  if (diff <= 0) return p.hhmm;
  if (diff === 1) return "Kemarin";
  if (diff < 7) return DAYS_SHORT[p.dow]!;
  return `${p.d} ${MONTHS_SHORT[p.m]}`;
}

/** Label waktu pesan: "10.24" hari ini, selain itu "Kemarin, 14.10" / "Sen, 09.12" / "12 Okt, 10.00". */
export function messageTimeLabel(d: Date, now = new Date()): string {
  const rel = relativeDayLabel(d, now);
  const hhmm = wibParts(d).hhmm;
  return rel === hhmm ? hhmm : `${rel}, ${hhmm}`;
}

/** 'YYYY-MM-DD' + 'HH:MM' (WIB) → Date UTC. */
export function wibToDate(date: string, time: string): Date {
  const [y, m, d] = date.split("-").map(Number) as [number, number, number];
  const [hh, mm] = time.split(":").map(Number) as [number, number];
  return new Date(Date.UTC(y, m - 1, d, hh, mm) - WIB_OFFSET_MS);
}
