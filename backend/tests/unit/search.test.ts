import { describe, expect, it } from "vitest";
import { composeDescription } from "../../src/lib/ai";
import { expandSearchTokens, expandTokens, lexicalSimilarity, tokenize } from "../../src/lib/matching/lexical";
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

  it.each([
    ["USB flash drive", "flashdisk"], ["pen drive", "flashdisk"],
    ["papan ketik", "keyboard"], ["komputer jinjing", "laptop"],
    ["pelindung kepala", "helm"], ["buku tulis", "buku"],
    ["tas tangan", "handbag"], ["stuffed toy", "boneka"],
    ["alat dengar", "earbuds"], ["alas kaki", "sepatu"],
  ])("sinonim %s ↔ %s terhubung untuk pencarian DAN matching", (a, b) => {
    expect(tokenize(a)).toEqual(tokenize(b));
    expect(lexicalSimilarity({ name: a, description: "" }, { name: b, description: "" })).toBe(1);
    expect(expandSearchTokens(a)[0]!.variants).toContain(b);
  });

  it("typo hanya dikoreksi untuk kueri, tidak untuk dokumen/matching atau kode angka", () => {
    expect(expandSearchTokens("twmbler")[0]!.canonical).toBe("botol");
    expect(expandSearchTokens("keybaord")[0]!.canonical).toBe("keyboard");
    expect(tokenize("twmbler")).toEqual(["twmbler"]);
    expect(expandSearchTokens("usb32")[0]!.canonical).toBe("usb32");
    expect(expandSearchTokens("xyzunicorn")[0]!.canonical).toBe("xyzunicorn");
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
    expect(ranked).toHaveLength(1);
    expect(ranked[0]!.score).toBeGreaterThan(0);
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

  it("kueri kosong/stopword/tidak cocok → tidak ada hasil", () => {
    for (const q of ["", "yang dan", "zzqunknown"]) expect(rankSearch(q, docs)).toEqual([]);
  });

  it("warna saja tidak meloloskan barang yang salah; kueri khusus warna tetap didukung", () => {
    const items = [
      { name: "Tas Ransel Navy", description: "", color: "Navy" },
      { name: "Botol minum", description: "", color: "Navy" },
      { name: "Kartu mahasiswa", description: "", color: "Biru" },
    ];
    expect(rankSearch("Tas ransel berwarna biru tua", items).map((r) => r.item.name)).toEqual(["Tas Ransel Navy"]);
    expect(rankSearch("biru tua", items)).toHaveLength(2);
  });

  it("typo tunggal dipulihkan tanpa bergantung pada kata warna", () => {
    expect(rankSearch("twmbler", [{ name: "Tumbler", description: "" }])[0]!.item.name).toBe("Tumbler");
    expect(rankSearch("keybaord", [{ name: "Papan ketik", description: "" }])[0]!.item.name).toBe("Papan ketik");
  });

  it("hasil exact tidak diganti koreksi typo", () => {
    const items = [{ name: "Twmbler", description: "" }, { name: "Tumbler", description: "" }];
    expect(rankSearch("twmbler", items).map((r) => r.item.name)).toEqual(["Twmbler"]);
  });

  it("kode laporan tetap bisa dicari setelah hasil nol dibuang", () => {
    expect(rankSearch("TMU-9876", [{ kode: "TMU-9876", name: "Dompet", description: "" }])).toHaveLength(1);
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
