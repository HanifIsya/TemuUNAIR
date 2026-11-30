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
