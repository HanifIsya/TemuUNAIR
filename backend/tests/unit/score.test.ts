import { describe, expect, it } from "vitest";
import { colorCodeFromText, lexicalSimilarity, tokenize } from "../../src/lib/matching/lexical";
import {
  DEFAULT_MATCH_CONFIG,
  bandOf,
  colorSimilarity,
  combine,
  cosineSimilarity,
  locationSimilarity,
  scoreMatch,
  timeSimilarity,
  type LocationTree,
  type MatchInput,
} from "../../src/lib/matching/score";

// Hierarki: Kampus B(2) ─ Perpustakaan(4) ─ Kantor LnF(10) / Lobby(11); Kampus B ─ FISIP(6); Kampus C(3) ─ FST(9)
const tree: LocationTree = new Map([
  ["2", { parentId: null, kind: "kampus" }],
  ["3", { parentId: null, kind: "kampus" }],
  ["4", { parentId: "2", kind: "gedung" }],
  ["6", { parentId: "2", kind: "gedung" }],
  ["9", { parentId: "3", kind: "gedung" }],
  ["10", { parentId: "4", kind: "titik" }],
  ["11", { parentId: "4", kind: "titik" }],
]);

function input(overrides: Partial<MatchInput> = {}): MatchInput {
  return {
    name: "Dompet hitam",
    description: "Dompet kulit berisi KTM.",
    categoryId: 6,
    colorCode: "hitam",
    colorOther: null,
    locationId: 4,
    occurredDate: "2025-10-10",
    occurredTime: "09:00",
    ...overrides,
  };
}

describe("lexical", () => {
  it("contoh README: 'Dompet hitam' ≈ 'Black wallet' ≈ 'Tempat kartu warna gelap'", () => {
    const a = { name: "Dompet hitam", description: "" };
    expect(tokenize("Black wallet").sort()).toEqual(["dompet", "hitam"]);
    expect(lexicalSimilarity(a, { name: "Black wallet", description: "" })).toBeGreaterThanOrEqual(0.9);
    expect(lexicalSimilarity(a, { name: "Tempat kartu warna gelap", description: "" })).toBeGreaterThanOrEqual(0.9);
  });

  it("sinonim ID↔EN lain: hp=ponsel, tumbler=botol minum, airpods=earbuds, ktm=kartu mahasiswa", () => {
    expect(tokenize("HP Samsung")).toContain("ponsel");
    expect(tokenize("ponsel")).toEqual(["ponsel"]);
    expect(lexicalSimilarity({ name: "Tumbler biru", description: "" }, { name: "Botol minum biru", description: "" })).toBe(1);
    expect(lexicalSimilarity({ name: "AirPods Pro", description: "" }, { name: "Earbuds putih", description: "" })).toBeGreaterThanOrEqual(0.5);
    expect(tokenize("Kartu Tanda Mahasiswa")).toEqual(["ktm"]);
    expect(tokenize("Student ID")).toEqual(["ktm"]);
  });

  it("stopword dibuang, akhiran -nya dinormalisasi", () => {
    expect(tokenize("Dompetnya yang berwarna hitam di perpustakaan")).toEqual(["dompet", "hitam", "perpustakaan"]);
  });

  it("barang berbeda → kemiripan rendah", () => {
    expect(lexicalSimilarity({ name: "Dompet hitam", description: "" }, { name: "Payung merah", description: "" })).toBeLessThan(0.2);
  });

  it("colorCodeFromText", () => {
    expect(colorCodeFromText("Black")).toBe("hitam");
    expect(colorCodeFromText("biru dongker")).toBe("navy");
    expect(colorCodeFromText("Abu-abu muda")).toBe("abu_abu");
    expect(colorCodeFromText("hijau toska")).toBe("hijau");
    expect(colorCodeFromText("emas")).toBeNull();
  });
});

describe("komponen", () => {
  it("warna: sama = 1, serumpun = 0,5, beda = 0, 'lainnya' memakai teks bebas", () => {
    expect(colorSimilarity({ colorCode: "navy", colorOther: null }, { colorCode: "navy", colorOther: null })).toBe(1);
    expect(colorSimilarity({ colorCode: "navy", colorOther: null }, { colorCode: "biru", colorOther: null })).toBe(0.5);
    expect(colorSimilarity({ colorCode: "hitam", colorOther: null }, { colorCode: "putih", colorOther: null })).toBe(0);
    expect(colorSimilarity({ colorCode: "lainnya", colorOther: "Hitam doff" }, { colorCode: "hitam", colorOther: null })).toBe(1);
    expect(colorSimilarity({ colorCode: "lainnya", colorOther: "Emas" }, { colorCode: "lainnya", colorOther: "emas mengkilap" })).toBe(1);
    expect(colorSimilarity({ colorCode: "lainnya", colorOther: "Emas" }, { colorCode: "lainnya", colorOther: "Tembaga" })).toBe(0);
  });

  it("lokasi: sama 1; titik di dalam gedung / sesama titik satu gedung 0,75; beda gedung satu kampus 0,4; beda kampus 0", () => {
    expect(locationSimilarity(4, 4, tree)).toBe(1);
    expect(locationSimilarity(4, 10, tree)).toBe(0.75);
    expect(locationSimilarity(10, 11, tree)).toBe(0.75);
    expect(locationSimilarity(4, 6, tree)).toBe(0.4);
    expect(locationSimilarity(2, 10, tree)).toBe(0.4); // kampus vs titik di dalamnya
    expect(locationSimilarity(4, 9, tree)).toBe(0);
  });

  it("waktu: temuan setelah hilang turun linear; jauh sebelum hilang = 0; di luar jendela = 0", () => {
    const lost = { occurredDate: "2025-10-10", occurredTime: "09:00" };
    expect(timeSimilarity(lost, { occurredDate: "2025-10-10", occurredTime: "10:00" }, 60)).toBeGreaterThan(0.99);
    expect(timeSimilarity(lost, { occurredDate: "2025-10-09", occurredTime: "20:00" }, 60)).toBe(1); // toleransi 24 jam
    expect(timeSimilarity(lost, { occurredDate: "2025-10-05", occurredTime: "09:00" }, 60)).toBe(0);
    expect(timeSimilarity(lost, { occurredDate: "2025-11-09", occurredTime: "09:00" }, 60)).toBeCloseTo(0.5, 2);
    expect(timeSimilarity(lost, { occurredDate: "2025-12-15", occurredTime: "09:00" }, 60)).toBe(0);
    // jam tidak diketahui di salah satu sisi → bandingkan tanggal saja
    expect(timeSimilarity({ occurredDate: "2025-10-10", occurredTime: null }, { occurredDate: "2025-10-10", occurredTime: "01:00" }, 60)).toBe(1);
  });

  it("combine: komponen null dilewati & bobot dinormalisasi ulang", () => {
    const w = DEFAULT_MATCH_CONFIG.weights;
    expect(combine({ semantic: 1, attribute: 1, visual: null, location: 1, time: 1 }, w)).toBe(100);
    // tanpa visual: (0,3·0,5 + 0,25·1 + 0,15·0 + 0,1·1) / 0,8 = 0,625
    expect(combine({ semantic: 0.5, attribute: 1, visual: null, location: 0, time: 1 }, w)).toBe(63);
    expect(combine({ semantic: null, attribute: null, visual: null, location: null, time: null }, w)).toBe(0);
  });

  it("cosine & band", () => {
    expect(cosineSimilarity([1, 0], [1, 0])).toBe(1);
    expect(cosineSimilarity([1, 0], [0, 1])).toBe(0);
    expect(cosineSimilarity([1, 0], [1, 0, 0])).toBeNull();
    expect(cosineSimilarity([NaN, 0], [1, 0])).toBeNull();
    expect(cosineSimilarity([Infinity, 0], [1, 0])).toBeNull();
    expect(cosineSimilarity([0, 0], [1, 0])).toBeNull();
    expect(bandOf(85, DEFAULT_MATCH_CONFIG)).toBe("tinggi");
    expect(bandOf(75, DEFAULT_MATCH_CONFIG)).toBe("tinjau");
    expect(bandOf(74, DEFAULT_MATCH_CONFIG)).toBe("rendah");
  });
});

describe("scoreMatch", () => {
  it("pasangan identik (tanpa AI) → skor tinggi, semanticMethod lexical, visual null", () => {
    const r = scoreMatch(input(), input({ occurredTime: "11:00" }), DEFAULT_MATCH_CONFIG, tree);
    expect(r.score).toBeGreaterThanOrEqual(95);
    expect(r.band).toBe("tinggi");
    expect(r.components.visual).toBeNull();
    expect(r.components.semanticMethod).toBe("lexical");
    expect(r.matchedAttributes).toEqual(expect.arrayContaining(["deskripsi", "kategori", "warna", "lokasi", "waktu"]));
    expect(r.differentAttributes).toEqual([]);
  });

  it("'Dompet hitam' vs 'Black wallet' (kategori, lokasi, waktu sama) → potensi kecocokan tinggi", () => {
    const r = scoreMatch(
      input({ name: "Dompet hitam", description: "" }),
      input({ name: "Black wallet", description: "Found near the reading desk", occurredTime: "12:00" }),
      DEFAULT_MATCH_CONFIG,
      tree,
    );
    expect(r.band).toBe("tinggi");
  });

  it("beda kategori, warna, kampus, dan waktu → rendah", () => {
    const r = scoreMatch(
      input(),
      input({ name: "Payung merah", description: "Payung lipat", categoryId: 8, colorCode: "merah", locationId: 9, occurredDate: "2025-12-30" }),
      DEFAULT_MATCH_CONFIG,
      tree,
    );
    expect(r.band).toBe("rendah");
    expect(r.score).toBeLessThan(20);
    expect(r.differentAttributes).toEqual(expect.arrayContaining(["kategori", "warna", "lokasi", "waktu"]));
  });

  it("embedding AI dipakai bila ada: semanticMethod embedding & visual terisi", () => {
    const r = scoreMatch(
      input({ textEmbedding: [1, 0, 0], imageEmbedding: [0, 1, 0], embeddingModel: "clip-test" }),
      input({ name: "Sesuatu lain", textEmbedding: [1, 0, 0], imageEmbedding: [0, 1, 0], embeddingModel: "clip-test" }),
      DEFAULT_MATCH_CONFIG,
      tree,
    );
    expect(r.components.semanticMethod).toBe("embedding");
    expect(r.components.semantic).toBe(1);
    expect(r.components.visual).toBe(1);
    expect(r.matchedAttributes).toContain("foto");
  });

  it("bobot dari konfigurasi dipakai", () => {
    const cfg = { ...DEFAULT_MATCH_CONFIG, weights: { semantic: 0, attribute: 1, visual: 0, location: 0, time: 0 } };
    const r = scoreMatch(input(), input({ name: "Payung", description: "x", locationId: 9 }), cfg, tree);
    expect(r.score).toBe(100); // kategori & warna sama
  });

  it("visual diabaikan bila hanya foto yang mirip, kategori berbeda, atau model tidak kompatibel", () => {
    const lost = input({ imageEmbedding: [1, 0], embeddingModel: "v1" });
    for (const found of [
      input({ name: "Payung merah", description: "Payung lipat", imageEmbedding: [1, 0], embeddingModel: "v1" }),
      input({ categoryId: 99, imageEmbedding: [1, 0], embeddingModel: "v1" }),
      input({ textEmbedding: [1, 0], imageEmbedding: [1, 0], embeddingModel: "v2" }),
      input({ textEmbedding: [1, 0], imageEmbedding: [1, 0], embeddingModel: null }),
    ]) {
      const result = scoreMatch(lost, found, DEFAULT_MATCH_CONFIG, tree);
      expect(result.components.visual).toBeNull();
      expect(result.matchedAttributes).not.toContain("foto");
    }
  });

  it("ciri khusus / nomor seri tidak memengaruhi skor (bukan input)", () => {
    const a = { ...input(), ciriKhusus: "Ukiran M", nomorSeri: "SN-1" } as MatchInput;
    const b1 = { ...input(), ciriKhusus: "Ukiran M", nomorSeri: "SN-1" } as MatchInput;
    const b2 = { ...input(), ciriKhusus: "Tidak ada ukiran", nomorSeri: "SN-999" } as MatchInput;
    expect(scoreMatch(a, b1, DEFAULT_MATCH_CONFIG, tree)).toEqual(scoreMatch(a, b2, DEFAULT_MATCH_CONFIG, tree));
    expect(JSON.stringify(scoreMatch(a, b1, DEFAULT_MATCH_CONFIG, tree))).not.toMatch(/Ukiran|SN-1/);
  });
});
