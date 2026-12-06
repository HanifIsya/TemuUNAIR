import { describe, expect, it } from "vitest";
import { composeDescription } from "../../src/lib/ai";
import { expandTokens, tokenize } from "../../src/lib/matching/lexical";
import { rankSearch } from "../../src/lib/matching/search";

describe("expandTokens", () => {
  it("sinonim ID↔EN jadi satu token kanonik + permukaan yang boleh ditulis", () => {
    const groups = expandTokens("Black wallet");
    expect(groups.map((g) => g.canonical).sort()).toEqual(["dompet", "hitam"]);
    const dompet = groups.find((g) => g.canonical === "dompet")!;
    expect(dompet.variants).toEqual(expect.arrayContaining(["dompet", "wallet", "purse", "cardholder", "tempat kartu"]));
  });

  it("frasa dicocokkan lebih dulu dan permukaan aslinya tetap tersimpan", () => {
    const groups = expandTokens("kartu tanda mahasiswa");
    expect(groups.map((g) => g.canonical)).toEqual(["ktm"]);
    expect(groups[0]!.variants).toEqual(expect.arrayContaining(["ktm", "kartu tanda mahasiswa", "student id"]));
  });

  it("tokenize tetap sama seperti sebelumnya (stopword, akhiran -nya, frasa)", () => {
    expect(tokenize("Dompetnya yang berwarna hitam di perpustakaan")).toEqual(["dompet", "hitam", "perpustakaan"]);
    expect(tokenize("Black wallet").sort()).toEqual(["dompet", "hitam"]);
    expect(tokenize("Kartu Tanda Mahasiswa")).toEqual(["ktm"]);
  });
});

describe("rankSearch (TF-IDF leksikal)", () => {
  const docs = [
    { name: "Dompet Kartu Cokelat", description: "Dompet kartu kecil berwarna cokelat." },
    { name: "Tas Ransel Navy", description: "Tas ransel navy berisi buku kuliah." },
    { name: "AirPods Pro Gen 2", description: "Casing dan earbuds dalam kondisi baik." },
  ];

  it("deskripsi yang cocok penuh mendahului yang tidak cocok", () => {
    const ranked = rankSearch("dompet cokelat", docs);
    expect(ranked[0]!.item.name).toBe("Dompet Kartu Cokelat");
    expect(ranked[0]!.score).toBeGreaterThan(ranked[1]!.score);
  });

  it("sinonim lintas bahasa tetap menemukan barang yang sama", () => {
    const ranked = rankSearch("black wallet", docs);
    expect(ranked[0]!.item.name).toBe("Dompet Kartu Cokelat");
    expect(ranked[0]!.score).toBeGreaterThan(0);
  });

  it("token yang jarang berbobot lebih besar (IDF)", () => {
    const ranked = rankSearch("dompet zzzunicorn", [
      { name: "Dompet", description: "dompet dompet dompet" },
      { name: "Tas", description: "dompet dan zzzunicorn" },
    ]);
    expect(ranked[0]!.item.name).toBe("Tas");
  });

  it("kueri tanpa token bermakna → skor 0", () => {
    expect(rankSearch("yang dan", docs).every((r) => r.score === 0)).toBe(true);
  });
});

describe("composeDescription (hasil YOLO + CLIP)", () => {
  it("memakai description dari layanan bila ada", () => {
    expect(composeDescription({ name: "Dompet", attributes: ["kulit"], description: "Dompet kulit dengan zipper" })).toBe(
      "Dompet kulit dengan zipper",
    );
  });

  it("menyusun dari nama + warna + atribut bila layanan tidak memberi deskripsi", () => {
    expect(composeDescription({ name: "Dompet", color: "hitam", attributes: ["kulit", "zipper"] })).toBe(
      "Dompet, warna hitam, kulit, zipper",
    );
  });
});
