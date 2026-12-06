/**
 * Kemiripan leksikal (pengganti sementara NLP semantic similarity selama layanan AI belum ada).
 * Tokenisasi → buang stopword ID/EN → normalisasi sinonim ID↔EN ke satu bentuk kanonik.
 * Fungsi murni, tanpa akses DB.
 * `expandTokens` juga memberi permukaan sinonim tiap token — dipakai untuk memperluas
 * kueri pencarian deskripsi (lihat `matching/search.ts`).
 */

/** Frasa multi-kata → token kanonik (dicocokkan sebelum tokenisasi, frasa terpanjang dulu). */
const PHRASES: Record<string, string> = {
  "kartu tanda mahasiswa": "ktm",
  "kartu mahasiswa": "ktm",
  "student id card": "ktm",
  "student id": "ktm",
  "kartu tanda penduduk": "ktp",
  "id card": "kartu",
  "tempat kartu": "dompet",
  "card holder": "dompet",
  "botol minum": "botol",
  "tempat minum": "botol",
  "water bottle": "botol",
  "telepon genggam": "ponsel",
  "cell phone": "ponsel",
  "komputer jinjing": "laptop",
  "usb flash drive": "flashdisk",
  "usb drive": "flashdisk",
  "flash drive": "flashdisk",
  "pen drive": "flashdisk",
  "papan ketik": "keyboard",
  "pelindung kepala": "helm",
  "buku tulis": "buku",
  "buku catatan": "buku",
  "tas tangan": "tas",
  "tas jinjing": "tas",
  "tote bag": "tas",
  "stuffed toy": "boneka",
  "stuffed animal": "boneka",
  "teddy bear": "boneka",
  "alat dengar": "earphone",
  "alas kaki": "sepatu",
  "remote control": "remote",
  "kotak makan": "bekal",
  "lunch box": "bekal",
  "pengisi daya": "charger",
  "power bank": "powerbank",
  "biru dongker": "navy",
  "biru tua": "navy",
  "dark blue": "navy",
  "navy blue": "navy",
  "merah muda": "pink",
  "abu abu": "abu",
  "jam tangan": "arloji", // → "jam" lewat SYNONYMS ("jam" sendiri adalah stopword keterangan waktu)
};

/** Kata tunggal → token kanonik. */
const SYNONYMS: Record<string, string> = {
  // barang
  wallet: "dompet",
  purse: "dompet",
  cardholder: "dompet",
  hp: "ponsel",
  handphone: "ponsel",
  smartphone: "ponsel",
  phone: "ponsel",
  cellphone: "ponsel",
  telepon: "ponsel",
  tumbler: "botol",
  tumblr: "botol",
  termos: "botol",
  thermos: "botol",
  bottle: "botol",
  tas: "tas",
  bag: "tas",
  ransel: "tas",
  backpack: "tas",
  tote: "tas",
  handbag: "tas",
  suitcase: "koper",
  key: "kunci",
  keys: "kunci",
  card: "kartu",
  laptop: "laptop",
  notebook: "laptop",
  macbook: "laptop",
  earbuds: "earphone",
  earbud: "earphone",
  earphones: "earphone",
  airpods: "earphone",
  airpod: "earphone",
  headset: "earphone",
  headphone: "earphone",
  headphones: "earphone",
  tws: "earphone",
  watch: "jam",
  arloji: "jam",
  smartwatch: "jam",
  glasses: "kacamata",
  spectacles: "kacamata",
  umbrella: "payung",
  adaptor: "charger",
  adapter: "charger",
  jacket: "jaket",
  hoodie: "jaket",
  book: "buku",
  flashdisk: "flashdisk",
  pendrive: "flashdisk",
  keyboard: "keyboard",
  helmet: "helm",
  doll: "boneka",
  shoes: "sepatu",
  shoe: "sepatu",
  sneakers: "sepatu",
  pengendali: "remote",
  bracelet: "gelang",
  ring: "cincin",
  necklace: "kalung",
  calculator: "kalkulator",
  // warna
  black: "hitam",
  gelap: "hitam",
  white: "putih",
  blue: "biru",
  red: "merah",
  green: "hijau",
  yellow: "kuning",
  brown: "cokelat",
  coklat: "cokelat",
  grey: "abu",
  gray: "abu",
  abuabu: "abu",
  perak: "silver",
  purple: "ungu",
  orange: "oranye",
  jingga: "oranye",
};

const STOPWORDS = new Set([
  // Indonesia
  "yang", "dan", "di", "ke", "dari", "dengan", "untuk", "pada", "ini", "itu", "ada", "saya", "aku", "kamu",
  "warna", "berwarna", "sebuah", "satu", "dalam", "atau", "juga", "sudah", "telah", "tadi", "agak", "sangat",
  "barang", "milik", "punya", "nya", "tersebut", "oleh", "bagian", "sekitar", "dekat", "jam", "pukul",
  // Inggris
  "the", "a", "an", "of", "with", "in", "on", "at", "and", "or", "my", "is", "was", "color", "colour",
]);

/** Token kanonik dari satu permukaan (kata atau frasa). */
function canonicalOf(token: string): string {
  return SYNONYMS[token] ?? token;
}

/**
 * Permukaan yang mungkin ditulis manusia untuk satu token kanonik:
 * sinonim ID↔EN, frasa, dan bentuk kanonik. Dipakai untuk memperluas kueri
 * pencarian ("black wallet" → "dompet") tanpa memanggil layanan AI.
 */
const VARIANTS: Map<string, string[]> = (() => {
  const m = new Map<string, Set<string>>();
  const add = (surface: string, canonical: string) => {
    const canon = canonicalOf(canonical);
    const set = m.get(canon) ?? new Set<string>();
    set.add(surface);
    m.set(canon, set);
  };
  for (const [surface, canonical] of Object.entries(PHRASES)) add(surface, canonical);
  for (const [surface, canonical] of Object.entries(SYNONYMS)) add(surface, canonical);
  const out = new Map<string, string[]>();
  for (const [canon, set] of m) {
    set.add(canon);
    out.set(canon, [...set].filter((s) => !STOPWORDS.has(s)));
  }
  return out;
})();

/** Huruf kecil, buang tanda baca, gabung tanda hubung jadi spasi. */
export function normalizeText(text: string): string {
  return text
    .toLowerCase()
    .normalize("NFKD")
    .replace(/[̀-ͯ]/g, "")
    .replace(/[-_/]/g, " ")
    .replace(/[^a-z0-9\s]/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

export interface TokenGroup {
  /** Token kanonik (mis. "dompet"). */
  canonical: string;
  /** Permukaan yang boleh ditulis orang (mis. "wallet", "purse", "tempat kartu"). */
  variants: string[];
}

/**
 * Token kanonik + permukaan sinonimnya dari teks bebas.
 * Frasa dicocokkan lebih dulu (frasa terpanjang dulu), lalu kata per kata.
 */
export function expandTokens(text: string): TokenGroup[] {
  const groups = new Map<string, Set<string>>();
  const push = (canonical: string, surface: string) => {
    const set = groups.get(canonical) ?? new Set<string>();
    set.add(surface);
    groups.set(canonical, set);
  };

  let rest = ` ${normalizeText(text)} `;
  for (const phrase of Object.keys(PHRASES).sort((a, b) => b.length - a.length)) {
    const p = normalizeText(phrase);
    if (!rest.includes(` ${p} `)) continue;
    rest = rest.split(` ${p} `).join(" ");
    push(canonicalOf(PHRASES[phrase]!), p);
  }

  for (let raw of rest.split(" ")) {
    if (!raw) continue;
    if (raw.length > 5 && raw.endsWith("nya")) raw = raw.slice(0, -3); // "dompetnya" → "dompet"
    if (STOPWORDS.has(raw) && !SYNONYMS[raw]) continue;
    const canonical = canonicalOf(raw);
    if (canonical.length < 2) continue;
    push(canonical, raw);
  }

  return [...groups].map(([canonical, surfaces]) => ({
    canonical,
    variants: [...new Set([...(VARIANTS.get(canonical) ?? []), ...surfaces])].filter((v) => !STOPWORDS.has(v)),
  }));
}

/** Token kanonik unik dari teks bebas. */
export function tokenize(text: string): string[] {
  return expandTokens(text).map((g) => g.canonical);
}

/** Satu sisipan, penghapusan, substitusi, atau transposisi huruf bersebelahan. */
function oneEditApart(a: string, b: string): boolean {
  if (Math.abs(a.length - b.length) > 1) return false;
  let i = 0;
  while (i < Math.min(a.length, b.length) && a[i] === b[i]) i++;
  if (a.length !== b.length) {
    return a.length > b.length ? a.slice(i + 1) === b.slice(i) : a.slice(i) === b.slice(i + 1);
  }
  return a.slice(i + 1) === b.slice(i + 1) ||
    (a[i] === b[i + 1] && a[i + 1] === b[i] && a.slice(i + 2) === b.slice(i + 2));
}

/**
 * Fallback typo kueri saja; tidak mengubah token dokumen maupun skor matching.
 * shortcut: hanya satu edit ke kosakata barang yang tidak ambigu, bukan koreksi merek/OOV umum.
 */
export function expandSearchTokens(text: string): TokenGroup[] {
  const groups = new Map<string, Set<string>>();
  for (const group of expandTokens(text)) {
    let canonical = group.canonical;
    if (!VARIANTS.has(canonical) && /^[a-z]{4,30}$/.test(canonical)) {
      const matches = [...VARIANTS].filter(([candidate, variants]) =>
        !COLOR_TOKENS[candidate] && variants.some((v) => /^[a-z]{4,30}$/.test(v) && oneEditApart(canonical, v)),
      );
      if (matches.length === 1) canonical = matches[0]![0];
    }
    const variants = groups.get(canonical) ?? new Set<string>();
    for (const v of [...group.variants, ...(VARIANTS.get(canonical) ?? [])]) variants.add(v);
    groups.set(canonical, variants);
  }
  return [...groups].map(([canonical, variants]) => ({ canonical, variants: [...variants] }));
}

function intersectionSize(a: string[], b: string[]): number {
  const sb = new Set(b);
  return a.filter((t) => sb.has(t)).length;
}

/** |A∩B| / min(|A|,|B|) — cocok untuk nama barang yang pendek. */
export function overlapCoefficient(a: string[], b: string[]): number {
  if (a.length === 0 || b.length === 0) return 0;
  return intersectionSize(a, b) / Math.min(a.length, b.length);
}

/** 2|A∩B| / (|A|+|B|). */
export function diceCoefficient(a: string[], b: string[]): number {
  if (a.length === 0 && b.length === 0) return 0;
  return (2 * intersectionSize(a, b)) / (a.length + b.length);
}

/**
 * Kemiripan leksikal 0–1 atas nama + deskripsi. Nama diberi bobot lebih besar
 * (0,7 overlap nama + 0,3 dice gabungan nama+deskripsi).
 * Hanya teks publik; ciri khusus & nomor seri tidak pernah menjadi input.
 */
export function lexicalSimilarity(
  a: { name: string; description: string },
  b: { name: string; description: string },
): number {
  const nameA = tokenize(a.name);
  const nameB = tokenize(b.name);
  const allA = tokenize(`${a.name} ${a.description}`);
  const allB = tokenize(`${b.name} ${b.description}`);
  const nameSim = overlapCoefficient(nameA, nameB);
  const textSim = diceCoefficient(allA, allB);
  // Bila nama tidak beririsan tapi deskripsi menyebut nama lawan, beri sedikit kredit.
  const crossSim = Math.max(overlapCoefficient(nameA, allB), overlapCoefficient(nameB, allA)) * 0.8;
  return round3(Math.min(1, Math.max(0.7 * nameSim + 0.3 * textSim, 0.7 * crossSim + 0.3 * textSim)));
}

const COLOR_TOKENS: Record<string, string> = {
  hitam: "hitam",
  putih: "putih",
  abu: "abu_abu",
  silver: "silver",
  biru: "biru",
  navy: "navy",
  merah: "merah",
  hijau: "hijau",
  kuning: "kuning",
  cokelat: "cokelat",
  pink: "pink",
  ungu: "ungu",
  oranye: "oranye",
};

/** Teks warna bebas ("Black", "biru dongker") → kode warna tetap, atau null bila tidak dikenal. */
export function colorCodeFromText(text: string | null | undefined): string | null {
  if (!text) return null;
  for (const t of tokenize(text)) {
    if (COLOR_TOKENS[t]) return COLOR_TOKENS[t];
  }
  return null;
}

export function round3(n: number): number {
  return Math.round(n * 1000) / 1000;
}
