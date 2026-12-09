import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { api, DEMO_ACCOUNTS, login, metaIds, unique, uploadFile, type MetaIds } from "./helpers";

type Session = Awaited<ReturnType<typeof login>>;
let maysha: Session;
let dimas: Session;
let rani: Session;
let satria: Session;
let admin: Session; // wilayah Kampus B
let superAdmin: Session;
let ids: MetaIds;

const DEFAULT_CONFIG = {
  minScore: 75,
  highScore: 85,
  weights: { semantic: 0.3, attribute: 0.25, visual: 0.2, location: 0.15, time: 0.1 },
  dateWindowDays: 60,
};
const today = () => new Date(Date.now() + 7 * 3600_000).toISOString().slice(0, 10);

beforeAll(async () => {
  [maysha, dimas, rani, satria, admin, superAdmin] = await Promise.all([
    login(DEMO_ACCOUNTS.maysha),
    login(DEMO_ACCOUNTS.dimas),
    login(DEMO_ACCOUNTS.rani),
    login(DEMO_ACCOUNTS.satria),
    login(DEMO_ACCOUNTS.admin),
    login(DEMO_ACCOUNTS.superAdmin),
  ]);
  ids = await metaIds(maysha.token);
});

afterAll(async () => {
  // Kembalikan konfigurasi default supaya file uji lain tidak terpengaruh.
  await api("PUT", "/api/admin/match-config", { token: superAdmin.token, json: DEFAULT_CONFIG });
});

async function create(token: string, body: Record<string, unknown>) {
  const res = await api("POST", "/api/reports", { token, json: body });
  if (res.status !== 201) throw new Error(`Buat laporan gagal: ${res.status} ${JSON.stringify(res.body)}`);
  return res.body.data as { id: string; status: string; name: string };
}

async function lost(token: string, o: Record<string, unknown>) {
  return create(token, {
    type: "lost",
    occurredDate: today(),
    occurredTime: "08:00",
    description: "Hilang setelah kuliah pagi.",
    ...o,
  });
}

async function found(token: string, o: Record<string, unknown>) {
  const up = await uploadFile(token, { purpose: "report" });
  return create(token, {
    type: "found",
    occurredDate: today(),
    occurredTime: "10:00",
    condition: "baik",
    imageUploadId: up.body.data.id,
    ...o,
  });
}

const verify = (kode: string, token = admin.token) => api("POST", `/api/admin/reports/${kode}/verify`, { token });
const matchesOf = (kode: string, token: string, qs = "") => api("GET", `/api/reports/${kode}/matches${qs}`, { token });
const statusOf = async (kode: string) => (await api("GET", `/api/reports/${kode}`, { token: superAdmin.token })).body.data.status;

async function matchNotifs(token: string, refId: string) {
  const items = (await api("GET", "/api/notifications?type=match&limit=100", { token })).body.data.items;
  return items.filter((n: { link: { refId: string } | null }) => n.link?.refId === refId);
}

describe("alur matching: visibilitas, notifikasi, status turunan", () => {
  let lostR: { id: string };
  let foundR: { id: string };
  let matchId: number;
  const secret = unique("CIRI-RAHASIA");

  it("match terbentuk segera setelah laporan pasangan dibuat (walau keduanya menunggu verifikasi)", async () => {
    lostR = await lost(maysha.token, {
      name: "Kalkulator Casio fx-991 hijau",
      categoryId: ids.category("Lainnya"),
      colorCode: "hijau",
      locationId: ids.location("Fakultas Hukum"),
      ciriKhusus: unique("CIRI-LOST"),
    });
    foundR = await found(dimas.token, {
      name: "Calculator Casio hijau",
      description: "Kalkulator scientific tertinggal di kelas.",
      categoryId: ids.category("Lainnya"),
      colorCode: "hijau",
      locationId: ids.location("Fakultas Hukum"),
      ciriKhusus: secret,
      nomorSeri: "SN-CALC-777",
    });

    const res = await matchesOf(lostR.id, admin.token);
    expect(res.status).toBe(200);
    const m = res.body.data.items.find((x: { found: { id: string } }) => x.found.id === foundR.id);
    expect(m).toBeDefined();
    expect(m.score).toBeGreaterThanOrEqual(85);
    expect(m.band).toBe("tinggi");
    expect(m.components).toMatchObject({ semanticMethod: "lexical", visual: null });
    expect(m.matchedAttributes).toEqual(expect.arrayContaining(["kategori", "warna", "lokasi", "waktu"]));
    matchId = m.id;
  });

  it("sebelum laporan lawan diverifikasi: pelapor tidak melihat match, skor null, tanpa notifikasi", async () => {
    expect((await matchesOf(lostR.id, maysha.token)).body.data.total).toBe(0);
    expect((await matchesOf(foundR.id, dimas.token)).body.data.total).toBe(0);
    expect((await api("GET", `/api/reports/${lostR.id}`, { token: maysha.token })).body.data.score).toBeNull();
    expect((await api("GET", `/api/matches/${matchId}`, { token: maysha.token })).status).toBe(404);
  });

  it("temuan diverifikasi → pemilik laporan hilang (masih menunggu verifikasi) sudah melihat match; penemu belum; belum ada notifikasi", async () => {
    expect((await verify(foundR.id)).body.data.status).toBe("menunggu_klaim");
    expect((await matchesOf(lostR.id, maysha.token)).body.data.total).toBe(1);
    expect((await matchesOf(foundR.id, dimas.token)).body.data.total).toBe(0);
    expect(await matchNotifs(maysha.token, foundR.id)).toHaveLength(0);
    expect(await matchNotifs(dimas.token, lostR.id)).toHaveLength(0);
    // Lawan belum terverifikasi → belum potensi_cocok.
    expect(await statusOf(foundR.id)).toBe("menunggu_klaim");
  });

  it("kedua laporan terverifikasi → potensi_cocok di kedua sisi + satu notifikasi untuk masing-masing pihak", async () => {
    const v = await verify(lostR.id);
    expect(v.body.data.status).toBe("potensi_cocok");
    expect(await statusOf(foundR.id)).toBe("potensi_cocok");
    expect((await matchesOf(foundR.id, dimas.token)).body.data.total).toBe(1);

    const nm = await matchNotifs(maysha.token, foundR.id);
    const nd = await matchNotifs(dimas.token, lostR.id);
    expect(nm).toHaveLength(1);
    expect(nd).toHaveLength(1);
    expect(nm[0].title).toMatch(/^Kecocokan baru \d+%$/);
    expect(nm[0].text).toMatch(/rekomendasi/);

    const h = (await api("GET", `/api/reports/${lostR.id}/history`, { token: maysha.token })).body.data;
    expect(h.map((x: { to: string }) => x.to)).toEqual(["menunggu_verifikasi", "aktif", "potensi_cocok"]);
    expect(h[2]).toMatchObject({ by: "Sistem", reason: expect.stringMatching(/otomatis/) });
  });

  it("dihitung ulang (laporan diedit) → notifikasi tidak dobel", async () => {
    const edit = await api("PATCH", `/api/reports/${lostR.id}`, {
      token: maysha.token,
      json: { description: "Hilang setelah kuliah pagi di ruang 2.3." },
    });
    expect(edit.status).toBe(200);
    expect(edit.body.data.status).toBe("potensi_cocok");
    expect(await matchNotifs(maysha.token, foundR.id)).toHaveLength(1);
    expect(await matchNotifs(dimas.token, lostR.id)).toHaveLength(1);
  });

  it("detail match untuk pelapor: perbandingan tanpa ciri khusus/nomor seri; pihak lain 404", async () => {
    const res = await api("GET", `/api/matches/${matchId}`, { token: maysha.token });
    expect(res.status).toBe(200);
    const d = res.body.data;
    expect(d.lost.id).toBe(lostR.id);
    expect(d.found.id).toBe(foundR.id);
    expect(d.found.owner).toBe("Dimas A.");
    expect(d.disclaimer).toMatch(/bukan bukti kepemilikan/);
    const json = JSON.stringify(res.body);
    expect(json).not.toContain(secret);
    expect(json).not.toContain("SN-CALC-777");
    expect(json).not.toMatch(/ciriKhusus|nomorSeri/);
    expect((await api("GET", `/api/matches/${matchId}`, { token: rani.token })).status).toBe(404);
    expect((await api("GET", "/api/matches/abc", { token: rani.token })).status).toBe(404);
  });

  it("field score: skor relevan bagi penonton; pihak ketiga null", async () => {
    const forMaysha = (await api("GET", `/api/reports/${foundR.id}`, { token: maysha.token })).body.data.score;
    expect(forMaysha).toBeGreaterThanOrEqual(75);
    expect((await api("GET", `/api/reports/${foundR.id}`, { token: rani.token })).body.data.score).toBeNull();
    expect((await api("GET", `/api/reports/${lostR.id}`, { token: maysha.token })).body.data.score).toBe(forMaysha);
  });

  it("rekomendasi berisi laporan lawan, urut skor", async () => {
    const recM = (await api("GET", "/api/reports/recommendations", { token: maysha.token })).body.data;
    expect(recM.items.map((r: { id: string }) => r.id)).toContain(foundR.id);
    expect(recM.items.every((r: { isMine: boolean; score: number }) => !r.isMine && r.score >= 75)).toBe(true);
    const scores = recM.items.map((r: { score: number }) => r.score);
    expect([...scores].sort((a, b) => b - a)).toEqual(scores);
    const recD = (await api("GET", "/api/reports/recommendations", { token: dimas.token })).body.data;
    expect(recD.items.map((r: { id: string }) => r.id)).toContain(lostR.id);
  });

  it("sort=score: laporan berskor di depan, menurun; null di belakang", async () => {
    const list = (await api("GET", "/api/reports?sort=score&limit=100", { token: maysha.token })).body.data.items;
    const scores: (number | null)[] = list.map((r: { score: number | null }) => r.score);
    expect(scores[0]).not.toBeNull();
    const firstNull = scores.indexOf(null);
    const scored = (firstNull === -1 ? scores : scores.slice(0, firstNull)) as number[];
    expect([...scored].sort((a, b) => b - a)).toEqual(scored);
    if (firstNull !== -1) expect(scores.slice(firstNull).every((s) => s === null)).toBe(true);
    expect(list.map((r: { id: string }) => r.id)).toContain(foundR.id);
  });

  it("match-config: non-super 403, validasi 422, ubah bobot → skor berubah, ubah ambang → band & visibilitas berubah", async () => {
    const cfg = await api("GET", "/api/admin/match-config", { token: admin.token });
    expect(cfg.status).toBe(200);
    expect(cfg.body.data).toMatchObject(DEFAULT_CONFIG);
    expect((await api("GET", "/api/admin/match-config", { token: maysha.token })).status).toBe(403);
    expect((await api("PUT", "/api/admin/match-config", { token: admin.token, json: DEFAULT_CONFIG })).status).toBe(403);

    const bad = [
      { ...DEFAULT_CONFIG, weights: { ...DEFAULT_CONFIG.weights, time: 0.5 } }, // total ≠ 1
      { ...DEFAULT_CONFIG, highScore: 75 }, // high ≤ min
      { ...DEFAULT_CONFIG, minScore: 40 },
    ];
    for (const json of bad) {
      expect((await api("PUT", "/api/admin/match-config", { token: superAdmin.token, json })).status).toBe(422);
    }

    const before = (await api("GET", `/api/matches/${matchId}`, { token: admin.token })).body.data;

    const attrOnly = { ...DEFAULT_CONFIG, weights: { semantic: 0, attribute: 1, visual: 0, location: 0, time: 0 } };
    const put = await api("PUT", "/api/admin/match-config", { token: superAdmin.token, json: attrOnly });
    expect(put.status).toBe(200);
    expect(put.body.data).toMatchObject({ weights: attrOnly.weights, updatedBy: "Bambang Setiawan" });
    expect(put.body.data.recomputed.matches).toBeGreaterThan(0);
    const after = (await api("GET", `/api/matches/${matchId}`, { token: admin.token })).body.data;
    expect(after.score).toBe(100); // kategori & warna sama
    expect(after.score).not.toBe(before.score);

    await api("PUT", "/api/admin/match-config", { token: superAdmin.token, json: DEFAULT_CONFIG });
    expect((await api("PATCH", "/api/admin/match-config", {
      token: maysha.token, json: { minScore: 95 },
    })).status).toBe(403);
    expect((await api("PATCH", "/api/admin/match-config", {
      token: admin.token, json: { minScore: 40 },
    })).status).toBe(422);
    const strict = await api("PATCH", "/api/admin/match-config", { token: admin.token, json: { minScore: 95 } });
    expect(strict.status).toBe(200);
    expect(strict.body.data).toMatchObject({ minScore: 95, highScore: 96, weights: DEFAULT_CONFIG.weights });
    const m2 = (await api("GET", `/api/matches/${matchId}`, { token: admin.token })).body.data;
    expect(m2.score).toBe(before.score);
    expect(m2.band).toBe("rendah");
    expect((await matchesOf(lostR.id, maysha.token)).body.data.total).toBe(0);
    expect(await statusOf(lostR.id)).toBe("aktif");

    await api("PUT", "/api/admin/match-config", { token: superAdmin.token, json: DEFAULT_CONFIG });
    const m3 = (await api("GET", `/api/matches/${matchId}`, { token: admin.token })).body.data;
    expect(m3.band).toBe(before.band);
    expect(await statusOf(lostR.id)).toBe("potensi_cocok");
    // Pasangan sudah pernah dinotifikasi → tidak ada notifikasi baru setelah ambang dikembalikan.
    expect(await matchNotifs(maysha.token, foundR.id)).toHaveLength(1);
  });
});

describe("laporan dibatalkan → match diabaikan, status kembali", () => {
  it("pasangan potensi_cocok; pelapor hilang membatalkan → temuan kembali menunggu_klaim & match diabaikan", async () => {
    const l = await lost(rani.token, {
      name: "Payung lipat ungu",
      categoryId: ids.category("Lainnya"),
      colorCode: "ungu",
      locationId: ids.location("Fakultas Hukum"),
    });
    const f = await found(satria.token, {
      name: "Umbrella ungu",
      description: "Payung lipat warna ungu di rak sepatu.",
      categoryId: ids.category("Lainnya"),
      colorCode: "ungu",
      locationId: ids.location("Fakultas Hukum"),
      ciriKhusus: "Gagang retak",
    });
    await verify(l.id);
    await verify(f.id);
    expect(await statusOf(l.id)).toBe("potensi_cocok");
    expect(await statusOf(f.id)).toBe("potensi_cocok");

    const cancel = await api("POST", `/api/reports/${l.id}/cancel`, { token: rani.token, json: {} });
    expect(cancel.status).toBe(200);
    expect(await statusOf(f.id)).toBe("menunggu_klaim");
    expect((await matchesOf(f.id, satria.token)).body.data.total).toBe(0);
    expect((await api("GET", `/api/reports/${f.id}`, { token: satria.token })).body.data.score).toBeNull();
    const ignored = (await matchesOf(f.id, admin.token, "?status=diabaikan")).body.data.items;
    expect(ignored.map((m: { lost: { id: string } }) => m.lost.id)).toContain(l.id);

    const h = (await api("GET", `/api/reports/${f.id}/history`, { token: satria.token })).body.data;
    expect(h.map((x: { to: string }) => x.to).slice(-2)).toEqual(["potensi_cocok", "menunggu_klaim"]);
  });
});

describe("admin matching: monitoring & wilayah", () => {
  it("admin luar wilayah tidak bisa PATCH match (403); super admin bisa; diabaikan → status turunan kembali", async () => {
    // FST UNAIR ada di Kampus C, di luar wilayah admin Kampus B.
    const l = await lost(rani.token, {
      name: "Kacamata minus hitam",
      categoryId: ids.category("Aksesori"),
      colorCode: "hitam",
      locationId: ids.location("FST UNAIR"),
    });
    const f = await found(dimas.token, {
      name: "Kacamata hitam",
      description: "Kacamata dalam kotak hitam.",
      categoryId: ids.category("Aksesori"),
      colorCode: "hitam",
      locationId: ids.location("FST UNAIR"),
      ciriKhusus: "Lensa kiri tergores",
    });
    await verify(l.id, superAdmin.token);
    await verify(f.id, superAdmin.token);
    const m = (await matchesOf(l.id, superAdmin.token)).body.data.items.find((x: { found: { id: string } }) => x.found.id === f.id);
    expect(m).toBeDefined();

    // Monitoring: admin boleh melihat semua; scope=mine menyaring wilayahnya.
    const all = (await api("GET", "/api/admin/matches?limit=100", { token: admin.token })).body.data.items;
    expect(all.map((x: { id: number }) => x.id)).toContain(m.id);
    const mine = (await api("GET", "/api/admin/matches?scope=mine&limit=100", { token: admin.token })).body.data.items;
    expect(mine.map((x: { id: number }) => x.id)).not.toContain(m.id);
    const high = (await api("GET", "/api/admin/matches?band=tinggi&limit=100", { token: admin.token })).body.data.items;
    expect(high.every((x: { band: string }) => x.band === "tinggi")).toBe(true);
    expect((await api("GET", "/api/admin/matches", { token: rani.token })).status).toBe(403);

    const denied = await api("PATCH", `/api/admin/matches/${m.id}`, { token: admin.token, json: { status: "ditinjau" } });
    expect(denied.status).toBe(403);
    expect(denied.body.error).toBe("Di luar lokasi penugasan Anda.");
    expect((await api("PATCH", `/api/admin/matches/${m.id}`, { token: superAdmin.token, json: { status: "salah" } })).status).toBe(422);

    const ok = await api("PATCH", `/api/admin/matches/${m.id}`, { token: superAdmin.token, json: { status: "diabaikan" } });
    expect(ok.status).toBe(200);
    expect(ok.body.data).toMatchObject({ status: "diabaikan", statusLabel: "Diabaikan" });
    expect(await statusOf(l.id)).toBe("aktif");
    expect(await statusOf(f.id)).toBe("menunggu_klaim");

    const back = await api("PATCH", `/api/admin/matches/${m.id}`, { token: superAdmin.token, json: { status: "ditinjau" } });
    expect(back.body.data.status).toBe("ditinjau");
    expect(await statusOf(l.id)).toBe("potensi_cocok");
    expect(await matchNotifs(rani.token, f.id)).toHaveLength(1); // tetap satu
  });

  it("admin di wilayahnya bisa PATCH match laporan Kampus B", async () => {
    const m = (await matchesOf("TMU-2458", admin.token)).body.data.items[0];
    expect(m.found.id).toBe("TMU-2459");
    const res = await api("PATCH", `/api/admin/matches/${m.id}`, { token: admin.token, json: { status: "ditinjau" } });
    expect(res.status).toBe(200);
  });
});

describe("data seed punya skor dari mesin matching", () => {
  it("TMU-2481 (AirPods temuan) cocok dengan laporan hilang Maysha TMU-2480", async () => {
    const res = await api("GET", "/api/reports/TMU-2481", { token: maysha.token });
    expect(res.body.data.score).toBeGreaterThanOrEqual(85);
    const pairs = (await matchesOf("TMU-2480", maysha.token)).body.data.items;
    expect(pairs.map((m: { found: { id: string } }) => m.found.id)).toContain("TMU-2481");
  });
});
