import { beforeAll, describe, expect, it } from "vitest";
import { api, DEMO_ACCOUNTS, login, metaIds, unique, uploadFile, type MetaIds } from "./helpers";

type Session = Awaited<ReturnType<typeof login>>;
let maysha: Session;
let dimas: Session;
let rani: Session;
let admin: Session;
let ids: MetaIds;

beforeAll(async () => {
  [maysha, dimas, rani, admin] = await Promise.all([
    login(DEMO_ACCOUNTS.maysha),
    login(DEMO_ACCOUNTS.dimas),
    login(DEMO_ACCOUNTS.rani),
    login(DEMO_ACCOUNTS.admin),
  ]);
  ids = await metaIds(maysha.token);
});

const today = () => new Date(Date.now() + 7 * 3600_000).toISOString().slice(0, 10);

async function search(token: string, q: string, params: Record<string, string | number> = {}) {
  const qs = new URLSearchParams({ q, limit: "50" });
  for (const [k, v] of Object.entries(params)) qs.set(k, String(v));
  return (await api("GET", `/api/reports/search?${qs}`, { token })).body.data;
}

/**
 * Laporan temuan terverifikasi (publik). Istilah, kategori, warna & lokasi sengaja
 * ortogonal terhadap data uji lain supaya tidak memicu match antar-laporan uji.
 */
async function createFound(token: string, o: { name: string; description: string; colorCode?: string }) {
  const up = await uploadFile(token, { purpose: "report" });
  const res = await api("POST", "/api/reports", {
    token,
    json: {
      type: "found",
      name: o.name,
      categoryId: ids.category("Lainnya"),
      colorCode: o.colorCode ?? "ungu",
      colorOther: null,
      locationId: ids.location("FISIP UNAIR"),
      occurredDate: today(),
      occurredTime: "10:00",
      description: o.description,
      ciriKhusus: unique("RAHASIA"),
      condition: "baik",
      imageUploadId: up.body.data.id,
    },
  });
  if (res.status !== 201) throw new Error(`Buat laporan gagal: ${res.status} ${JSON.stringify(res.body)}`);
  await api("POST", `/api/admin/reports/${res.body.data.id}/verify`, { token: admin.token });
  return res.body.data.id as string;
}

describe("GET /api/reports/search (pencocokan deskripsi)", () => {
  const marker = unique("MESTIK");
  let reportId: string;
  let ciriKhusus: string;
  let dompetCokelat: string;
  let dompetHijau: string;
  let dompetHitam: string;
  const rajutMarker = unique("RAJUT");

  it("laporan publik ditemukan lewat kata kunci deskripsi, diurutkan menurut relevansi", async () => {
    const up = await uploadFile(dimas.token, { purpose: "report" });
    ciriKhusus = unique("RAHASIA");
    const res = await api("POST", "/api/reports", {
      token: dimas.token,
      json: {
        type: "found",
        name: unique("Papan Kunci Uji"),
        categoryId: ids.category("Lainnya"),
        colorCode: "ungu",
        colorOther: null,
        locationId: ids.location("FISIP UNAIR"),
        occurredDate: today(),
        occurredTime: "10:00",
        description: `Papan kunci ukir dengan stiker ${marker}.`,
        ciriKhusus,
        condition: "baik",
        imageUploadId: up.body.data.id,
      },
    });
    expect(res.status).toBe(201);
    reportId = res.body.data.id;
    await api("POST", `/api/admin/reports/${reportId}/verify`, { token: admin.token });

    const found = await search(rani.token, `stiker ${marker}`);
    expect(found.items[0].id).toBe(reportId);
    expect(found.items[0].searchScore).toBeGreaterThan(50);
    expect(found.method).toBe("lexical");
  });

  it("kueri deskripsi: yang cocok penuh didahului yang hanya cocok sebagian", async () => {
    dompetCokelat = await createFound(dimas.token, {
      name: unique("Dompet Rajut Cokelat"),
      description: `Dompet rajut berwarna cokelat dengan tali Pardo ${rajutMarker}.`,
    });
    dompetHijau = await createFound(maysha.token, {
      name: unique("Dompet Rajut Hijau"),
      description: `Dompet rajut berwarna hijau dengan tali Pardo ${rajutMarker}.`,
    });

    const r = await search(rani.token, "dompet cokelat");
    const penuh = r.items.find((x: { id: string }) => x.id === dompetCokelat)!;
    const sebagian = r.items.find((x: { id: string }) => x.id === dompetHijau)!;
    expect(penuh.searchScore).toBeGreaterThan(sebagian.searchScore);
    expect(r.items[0].id).toBe(dompetCokelat);
  });

  it("sinonim ID↔EN: 'black wallet' menemukan dompet hitam", async () => {
    dompetHitam = await createFound(dimas.token, {
      name: unique("Dompet Rajut Hitam"),
      description: `Dompet rajut berwarna hitam untuk kartu ${rajutMarker}.`,
    });
    const r = await search(rani.token, "black wallet");
    expect(r.items.map((x: { id: string }) => x.id)).toContain(dompetHitam);
    expect(r.items.find((x: { id: string }) => x.id === dompetHitam).searchScore).toBeGreaterThan(50);
  });

  it("sort=recent: laporan terbaru dulu dan paginasi konsisten", async () => {
    const q = rajutMarker;
    const all = await search(rani.token, q);
    expect(all.total).toBe(3);

    const page1 = await search(rani.token, q, { sort: "recent", limit: 2, page: 1 });
    expect(page1.total).toBe(3);
    expect(page1.items.map((x: { id: string }) => x.id)).toEqual([dompetHitam, dompetHijau]);

    const page2 = await search(rani.token, q, { sort: "recent", limit: 2, page: 2 });
    expect(page2.total).toBe(3);
    expect(page2.items.map((x: { id: string }) => x.id)).toEqual([dompetCokelat]);
  });

  it("sort tidak dikenal → 422", async () => {
    expect((await api("GET", `/api/reports/search?q=dompet&sort=populer`, { token: rani.token })).status).toBe(422);
  });

  it("hasil warna-saja/skor nol dibuang SEBELUM total, sort=recent dan paginasi", async () => {
    const marker = unique("BENDACARI");
    const a = await createFound(dimas.token, { name: `${marker} Satu`, description: "Benda uji pertama.", colorCode: "navy" });
    const b = await createFound(dimas.token, { name: `${marker} Dua`, description: "Benda uji kedua.", colorCode: "navy" });
    const unrelated = await createFound(dimas.token, { name: "Botol metal pengujian", description: "Bukan benda kueri.", colorCode: "navy" });
    for (const sort of ["relevance", "recent"]) {
      const first = await search(rani.token, `${marker} biru tua`, { limit: 1, page: 1, sort });
      const second = await search(rani.token, `${marker} biru tua`, { limit: 1, page: 2, sort });
      const last = await search(rani.token, `${marker} biru tua`, { limit: 1, page: 3, sort });
      expect(first.total).toBe(2);
      expect(second.total).toBe(2);
      expect(last).toMatchObject({ total: 2, items: [] });
      expect(new Set([...first.items, ...second.items].map((x: { id: string }) => x.id))).toEqual(new Set([a, b]));
      expect([...first.items, ...second.items].every((x: { id: string; searchScore: number }) => x.id !== unrelated && x.searchScore > 0)).toBe(true);
    }
  });

  it("perluasan SQL menemukan sinonim dan typo walau tidak ada kata warna yang benar", async () => {
    const id = await createFound(dimas.token, { name: "Flashdisk Sandisk Pengujian", description: "Penyimpanan berkas uji." });
    for (const q of ["USB drive", "flasdisk"]) {
      const found = await search(rani.token, q);
      expect(found.items.map((x: { id: string }) => x.id)).toContain(id);
      expect(found.items.every((x: { searchScore: number }) => x.searchScore > 0)).toBe(true);
    }
  });

  it("tidak pernah mencari di ciri khusus / nomor seri", async () => {
    expect((await search(rani.token, ciriKhusus)).total).toBe(0);
    expect((await search(dimas.token, ciriKhusus)).total).toBe(0);
  });

  it("hanya status publik", async () => {
    const r = await search(rani.token, "kunci motor honda");
    expect(r.items.map((x: { id: string }) => x.id)).not.toContain("TMU-2490");
  });

  it("validasi: q wajib (422) & tanpa token (401)", async () => {
    expect((await api("GET", "/api/reports/search", { token: rani.token })).status).toBe(422);
    expect((await api("GET", "/api/reports/search?q=dompet")).status).toBe(401);
  });
});

describe("POST /api/ai/search-by-photo (YOLO + CLIP)", () => {
  it("tanpa layanan AI → available:false (tidak berpura-pura)", async () => {
    const up = await uploadFile(rani.token, { purpose: "report" });
    const res = await api("POST", "/api/ai/search-by-photo", { token: rani.token, json: { uploadId: up.body.data.id } });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ available: false, results: null, reason: "disabled" });
    expect(res.body.data.message).toBeTruthy();
  });

  it("foto private → 422; berkas tak ada → 404; body salah → 422", async () => {
    const priv = await uploadFile(rani.token, { purpose: "chat" });
    expect(
      (await api("POST", "/api/ai/search-by-photo", { token: rani.token, json: { uploadId: priv.body.data.id } })).status,
    ).toBe(422);
    expect((await api("POST", "/api/ai/search-by-photo", { token: rani.token, json: { uploadId: 999999 } })).status).toBe(404);
    expect((await api("POST", "/api/ai/search-by-photo", { token: rani.token, json: { uploadId: "abc" } })).status).toBe(422);
  });
});
