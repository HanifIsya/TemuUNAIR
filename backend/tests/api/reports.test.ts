import { beforeAll, describe, expect, it } from "vitest";
import { api, DEMO_ACCOUNTS, login, metaIds, unique, uploadFile, type MetaIds } from "./helpers";

type Session = Awaited<ReturnType<typeof login>>;

let maysha: Session;
let dimas: Session;
let rani: Session;
let admin: Session; // wilayah Kampus B
let superAdmin: Session;
let ids: MetaIds;

beforeAll(async () => {
  [maysha, dimas, rani, admin, superAdmin] = await Promise.all([
    login(DEMO_ACCOUNTS.maysha),
    login(DEMO_ACCOUNTS.dimas),
    login(DEMO_ACCOUNTS.rani),
    login(DEMO_ACCOUNTS.admin),
    login(DEMO_ACCOUNTS.superAdmin),
  ]);
  ids = await metaIds(maysha.token);
});

const today = () => new Date(Date.now() + 7 * 3600_000).toISOString().slice(0, 10);

function lostBody(overrides: Record<string, unknown> = {}) {
  return {
    type: "lost",
    name: unique("Dompet Uji"),
    categoryId: ids.category("Dompet"),
    colorCode: "hitam",
    locationId: ids.location("Perpustakaan Kampus B"),
    occurredDate: today(),
    occurredTime: "08:15",
    description: "Dompet kulit hitam berisi KTM.",
    ciriKhusus: unique("RAHASIA"),
    ...overrides,
  };
}

async function foundBody(token: string, overrides: Record<string, unknown> = {}) {
  const up = await uploadFile(token, { purpose: "report" });
  expect(up.status).toBe(201);
  return {
    type: "found",
    name: unique("Payung Uji"),
    categoryId: ids.category("Lainnya"),
    colorCode: "lainnya",
    colorOther: "Hijau toska",
    locationId: ids.location("Fakultas Vokasi"),
    locationText: "Lobi gedung A",
    occurredDate: today(),
    description: "Payung lipat tertinggal di lobi.",
    ciriKhusus: unique("RAHASIA"),
    nomorSeri: "SN-12345",
    condition: "baik",
    imageUploadId: up.body.data.id,
    ...overrides,
  };
}

async function createReport(token: string, body: Record<string, unknown>) {
  const res = await api("POST", "/api/reports", { token, json: body });
  if (res.status !== 201) throw new Error(`Buat laporan gagal: ${res.status} ${JSON.stringify(res.body)}`);
  return res.body.data;
}

async function search(token: string, q: string) {
  return (await api("GET", `/api/reports?q=${encodeURIComponent(q)}&limit=100`, { token })).body.data;
}

describe("POST /api/reports", () => {
  it("laporan hilang tanpa foto → 201, menunggu_verifikasi, ciriKhusus terlihat oleh pelapor", async () => {
    const body = lostBody();
    const res = await api("POST", "/api/reports", { token: maysha.token, json: body });
    expect(res.status).toBe(201);
    const d = res.body.data;
    expect(d.id).toMatch(/^TMU-\d+$/);
    expect(d).toMatchObject({
      type: "lost",
      name: body.name,
      category: "Dompet",
      color: "Hitam",
      colorCode: "hitam",
      location: "Perpustakaan Kampus B",
      status: "menunggu_verifikasi",
      statusLabel: "Menunggu Verifikasi",
      score: null,
      image: null,
      owner: "Maysha Putri",
      source: "user",
      isMine: true,
      occurredTime: "08:15",
      ciriKhusus: body.ciriKhusus,
      canEdit: true,
      canCancel: true,
      canClaim: false,
    });
  });

  it("laporan temuan dengan foto → 201, warna 'Lainnya' memakai teks bebas", async () => {
    const body = await foundBody(dimas.token);
    const d = await createReport(dimas.token, body);
    expect(d).toMatchObject({ type: "found", color: "Hijau toska", colorCode: "lainnya", condition: "baik", conditionLabel: "Baik" });
    expect(d.image).toMatch(/\/uploads\/[a-f0-9]{32}\.png$/);
  });

  it("laporan temuan tanpa foto / ciriKhusus / kondisi → 422 dengan issue per field", async () => {
    const body = await foundBody(dimas.token);
    for (const field of ["imageUploadId", "ciriKhusus", "condition"]) {
      const res = await api("POST", "/api/reports", { token: dimas.token, json: { ...body, [field]: undefined } });
      expect(res.status, field).toBe(422);
      expect(res.body.details.issues.map((i: { path: string }) => i.path)).toContain(field);
    }
  });

  it("validasi lain → 422 (warna Lainnya tanpa teks, tanggal masa depan, kategori tak ada, foto milik orang lain)", async () => {
    const future = new Date(Date.now() + 3 * 86400_000).toISOString().slice(0, 10);
    const othersUpload = (await uploadFile(rani.token, { purpose: "report" })).body.data.id;
    const cases: [Record<string, unknown>, string][] = [
      [{ colorCode: "lainnya" }, "colorOther"],
      [{ occurredDate: future }, "occurredDate"],
      [{ categoryId: 999999 }, "categoryId"],
      [{ imageUploadId: othersUpload }, "imageUploadId"],
      [{ colorCode: "emas" }, "colorCode"],
      [{ type: "hilang" }, "type"],
    ];
    for (const [patch, path] of cases) {
      const res = await api("POST", "/api/reports", { token: maysha.token, json: lostBody(patch) });
      expect(res.status, path).toBe(422);
      expect(res.body.details.issues.map((i: { path: string }) => i.path)).toContain(path);
    }
  });

  it("field yang tidak dikenal (status, source, reporterId) ditolak → 422", async () => {
    const res = await api("POST", "/api/reports", { token: maysha.token, json: lostBody({ status: "aktif" }) });
    expect(res.status).toBe(422);
  });

  it("tanpa token → 401", async () => {
    expect((await api("POST", "/api/reports", { json: lostBody() })).status).toBe(401);
  });
});

describe("visibilitas & verifikasi admin", () => {
  it("laporan baru tidak muncul di GET /api/reports sampai diverifikasi; pihak lain mendapat 404", async () => {
    const d = await createReport(maysha.token, lostBody());
    expect((await search(rani.token, d.name)).total).toBe(0);
    expect((await api("GET", `/api/reports/${d.id}`, { token: rani.token })).status).toBe(404);

    const v = await api("POST", `/api/admin/reports/${d.id}/verify`, { token: admin.token });
    expect(v.status).toBe(200);
    expect(v.body.data).toMatchObject({ status: "aktif", statusLabel: "Aktif", canManage: true });

    const found = await search(rani.token, d.name);
    expect(found.total).toBe(1);
    expect(found.items[0].id).toBe(d.id);
    expect((await api("GET", `/api/reports/${d.id}`, { token: rani.token })).status).toBe(200);
  });

  it("laporan temuan terverifikasi → menunggu_klaim; verifikasi kedua → 409", async () => {
    const d = await createReport(dimas.token, await foundBody(dimas.token));
    const v = await api("POST", `/api/admin/reports/${d.id}/verify`, { token: admin.token });
    expect(v.body.data.status).toBe("menunggu_klaim");
    expect((await api("POST", `/api/admin/reports/${d.id}/verify`, { token: admin.token })).status).toBe(409);
  });

  it("admin di luar wilayah → 403; super admin → 200", async () => {
    // FST UNAIR ada di Kampus C, admin demo bertugas di Kampus B.
    const d = await createReport(rani.token, lostBody({ locationId: ids.location("FST UNAIR") }));
    const res = await api("POST", `/api/admin/reports/${d.id}/verify`, { token: admin.token });
    expect(res.status).toBe(403);
    expect(res.body.error).toBe("Di luar lokasi penugasan Anda.");
    // Admin tetap boleh MELIHAT laporan di luar wilayah.
    const view = await api("GET", `/api/reports/${d.id}`, { token: admin.token });
    expect(view.status).toBe(200);
    expect(view.body.data.canManage).toBe(false);
    expect((await api("POST", `/api/admin/reports/${d.id}/verify`, { token: superAdmin.token })).status).toBe(200);
  });

  it("user biasa ke endpoint verify → 403", async () => {
    const d = await createReport(maysha.token, lostBody());
    expect((await api("POST", `/api/admin/reports/${d.id}/verify`, { token: maysha.token })).status).toBe(403);
  });

  it("reject wajib alasan; laporan ditolak tidak publik & pelapor mendapat notifikasi", async () => {
    const d = await createReport(maysha.token, lostBody());
    expect((await api("POST", `/api/admin/reports/${d.id}/reject`, { token: admin.token, json: {} })).status).toBe(422);
    const res = await api("POST", `/api/admin/reports/${d.id}/reject`, {
      token: admin.token,
      json: { reason: "Foto dan deskripsi tidak sesuai." },
    });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ status: "ditolak", rejectReason: "Foto dan deskripsi tidak sesuai." });
    expect((await api("GET", `/api/reports/${d.id}`, { token: rani.token })).status).toBe(404);
    const notifs = (await api("GET", "/api/notifications?type=report", { token: maysha.token })).body.data.items;
    expect(notifs.some((n: { title: string }) => n.title === "Laporan ditolak")).toBe(true);
    // Final → tidak bisa ditolak / diverifikasi lagi.
    expect(
      (await api("POST", `/api/admin/reports/${d.id}/reject`, { token: admin.token, json: { reason: "lagi lagi" } })).status,
    ).toBe(409);
  });
});

describe("privasi ciri khusus & nama pelapor", () => {
  it("ciriKhusus/nomorSeri tidak bocor ke user lain (detail, list, pencarian); admin & pelapor melihatnya", async () => {
    const body = await foundBody(dimas.token);
    const d = await createReport(dimas.token, body);
    await api("POST", `/api/admin/reports/${d.id}/verify`, { token: admin.token });

    const other = await api("GET", `/api/reports/${d.id}`, { token: rani.token });
    expect(other.status).toBe(200);
    expect(other.body.data).not.toHaveProperty("ciriKhusus");
    expect(other.body.data).not.toHaveProperty("nomorSeri");
    expect(other.body.data).not.toHaveProperty("openClaimsCount");
    expect(JSON.stringify(other.body)).not.toContain(body.ciriKhusus);
    expect(JSON.stringify(other.body)).not.toContain("SN-12345");
    expect(other.body.data.canClaim).toBe(true);
    expect(other.body.data.adminNotes).toBeNull();

    // Nama publik "Dimas A." untuk orang lain; nama lengkap untuk pelapor & admin.
    expect(other.body.data.owner).toBe("Dimas A.");
    expect(other.body.data.reporter).toMatchObject({ name: "Dimas A.", initials: "DA", affiliation: "Fakultas Vokasi" });
    expect(other.body.data.reporter).not.toHaveProperty("nimNip");

    const list = await search(rani.token, d.name);
    expect(list.total).toBe(1);
    expect(JSON.stringify(list)).not.toContain(body.ciriKhusus);

    // Pencarian tidak pernah mencocokkan isi ciri khusus.
    expect((await search(rani.token, body.ciriKhusus)).total).toBe(0);
    expect((await search(dimas.token, body.ciriKhusus)).total).toBe(0);

    const own = await api("GET", `/api/reports/${d.id}`, { token: dimas.token });
    expect(own.body.data).toMatchObject({ ciriKhusus: body.ciriKhusus, nomorSeri: "SN-12345", owner: "Dimas Arya Pratama" });
    const adm = await api("GET", `/api/reports/${d.id}`, { token: admin.token });
    expect(adm.body.data).toMatchObject({
      ciriKhusus: body.ciriKhusus,
      reporter: { name: "Dimas Arya Pratama", nimNip: DEMO_ACCOUNTS.dimas.nimNip },
    });
  });

  it("laporan titipan admin tampil sebagai 'Admin L&F' untuk user", async () => {
    const res = await api("GET", "/api/reports/TMU-2466", { token: maysha.token });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ owner: "Admin L&F", source: "admin_titip", inventoryId: "INV-079" });
    expect(res.body.data).not.toHaveProperty("ciriKhusus");
  });
});

describe("GET /api/reports (feed & filter)", () => {
  it("hanya status publik; laporan seed menunggu_verifikasi tidak tampil", async () => {
    const all = (await api("GET", "/api/reports?limit=100", { token: rani.token })).body.data;
    const kodes = all.items.map((r: { id: string }) => r.id);
    expect(kodes).toContain("TMU-2481");
    expect(kodes).not.toContain("TMU-2490");
    for (const r of all.items) expect(["menunggu_verifikasi", "ditolak", "dibatalkan"]).not.toContain(r.status);
  });

  it("filter type, kategori, warna, lokasi (termasuk turunan), tanggal, paginasi", async () => {
    const found = (await api("GET", "/api/reports?type=found&limit=100", { token: rani.token })).body.data;
    expect(found.items.every((r: { type: string }) => r.type === "found")).toBe(true);

    const tas = (await api("GET", `/api/reports?categoryId=${ids.category("Tas")}&limit=100`, { token: rani.token })).body.data;
    expect(tas.items.map((r: { id: string }) => r.id)).toEqual(expect.arrayContaining(["TMU-2458", "TMU-2459"]));
    expect(tas.items.every((r: { category: string }) => r.category === "Tas")).toBe(true);

    const navy = (await api("GET", "/api/reports?colorCode=navy", { token: rani.token })).body.data;
    expect(navy.items.every((r: { colorCode: string }) => r.colorCode === "navy")).toBe(true);

    // Kampus C mencakup FST UNAIR (turunan).
    const kampusC = (await api("GET", `/api/reports?locationId=${ids.location("Kampus C")}&limit=100`, { token: rani.token })).body.data;
    const locs = new Set(kampusC.items.map((r: { location: string }) => r.location));
    expect(locs.has("FST UNAIR")).toBe(true);
    expect(locs.has("Perpustakaan Kampus B")).toBe(false);

    const future = new Date(Date.now() + 86400_000 * 2).toISOString().slice(0, 10);
    expect((await api("GET", `/api/reports?dateFrom=${future}`, { token: rani.token })).body.data.total).toBe(0);

    const page = (await api("GET", "/api/reports?limit=2&page=1", { token: rani.token })).body.data;
    expect(page.items.length).toBe(2);
    expect(page.total).toBeGreaterThan(2);
    const page2 = (await api("GET", "/api/reports?limit=2&page=2", { token: rani.token })).body.data;
    expect(page2.items[0].id).not.toBe(page.items[0].id);
  });

  it("pencarian teks pada nama, warna, dan lokasi; karakter wildcard di-escape", async () => {
    expect((await search(rani.token, "airpods")).items.map((r: { id: string }) => r.id)).toContain("TMU-2481");
    expect((await search(rani.token, "putih")).items.map((r: { id: string }) => r.id)).toContain("TMU-2481");
    expect((await search(rani.token, "FISIP")).items.map((r: { id: string }) => r.id)).toContain("TMU-2449");
    expect((await search(rani.token, "%")).total).toBe(0);
  });

  it("query tidak valid → 422", async () => {
    expect((await api("GET", "/api/reports?limit=1000", { token: rani.token })).status).toBe(422);
    expect((await api("GET", "/api/reports?status=menunggu_verifikasi", { token: rani.token })).status).toBe(422);
  });
});

describe("edit & batal sesuai status", () => {
  it("pelapor mengedit laporan menunggu_verifikasi → 200; orang lain → 403 (atau 404 bila belum publik)", async () => {
    const d = await createReport(maysha.token, lostBody());
    const res = await api("PATCH", `/api/reports/${d.id}`, {
      token: maysha.token,
      json: { description: "Deskripsi diperbarui.", occurredTime: null, colorCode: "cokelat" },
    });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ description: "Deskripsi diperbarui.", occurredTime: null, color: "Cokelat" });

    expect((await api("PATCH", `/api/reports/${d.id}`, { token: rani.token, json: { name: "Ubah" } })).status).toBe(404);
    await api("POST", `/api/admin/reports/${d.id}/verify`, { token: admin.token });
    expect((await api("PATCH", `/api/reports/${d.id}`, { token: rani.token, json: { name: "Ubah" } })).status).toBe(403);
  });

  it("PATCH laporan temuan tidak boleh menghapus ciriKhusus → 422; field identitas/type → 422", async () => {
    const d = await createReport(dimas.token, await foundBody(dimas.token));
    expect((await api("PATCH", `/api/reports/${d.id}`, { token: dimas.token, json: { ciriKhusus: null } })).status).toBe(422);
    expect((await api("PATCH", `/api/reports/${d.id}`, { token: dimas.token, json: { type: "lost" } })).status).toBe(422);
  });

  it("laporan terjadwal / menunggu_pertemuan tidak bisa diedit atau dibatalkan → 409", async () => {
    const satria = await login(DEMO_ACCOUNTS.satria);
    const edit = await api("PATCH", "/api/reports/TMU-2449", { token: satria.token, json: { name: "KTM" } });
    expect(edit.status).toBe(409);
    expect(edit.body.error).toMatch(/Terjadwal/);
    expect((await api("POST", "/api/reports/TMU-2481/cancel", { token: dimas.token, json: {} })).status).toBe(409);
    const detail = await api("GET", "/api/reports/TMU-2481", { token: dimas.token });
    expect(detail.body.data).toMatchObject({ canEdit: false, canCancel: false });
  });

  it("pelapor membatalkan → dibatalkan; batal kedua → 409; orang lain → 403", async () => {
    const d = await createReport(maysha.token, lostBody());
    await api("POST", `/api/admin/reports/${d.id}/verify`, { token: admin.token });
    expect((await api("POST", `/api/reports/${d.id}/cancel`, { token: rani.token, json: {} })).status).toBe(403);
    const res = await api("POST", `/api/reports/${d.id}/cancel`, { token: maysha.token, json: { reason: "Sudah ketemu" } });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ status: "dibatalkan", canEdit: false, canCancel: false });
    expect((await api("POST", `/api/reports/${d.id}/cancel`, { token: maysha.token, json: {} })).status).toBe(409);
    expect((await search(rani.token, d.name)).total).toBe(0);
  });

  it("riwayat status tercatat lengkap; hanya pelapor & admin", async () => {
    const d = await createReport(maysha.token, lostBody());
    await api("POST", `/api/admin/reports/${d.id}/verify`, { token: admin.token });
    await api("POST", `/api/reports/${d.id}/cancel`, { token: maysha.token, json: { reason: "Sudah ketemu" } });

    const h = await api("GET", `/api/reports/${d.id}/history`, { token: maysha.token });
    expect(h.status).toBe(200);
    expect(h.body.data.map((x: { to: string }) => x.to)).toEqual(["menunggu_verifikasi", "aktif", "dibatalkan"]);
    expect(h.body.data[1]).toMatchObject({ from: "menunggu_verifikasi", toLabel: "Aktif", by: "Putri Rahmawati" });
    expect(h.body.data[2]).toMatchObject({ reason: "Sudah ketemu", by: "Maysha Putri" });

    expect((await api("GET", `/api/reports/${d.id}/history`, { token: admin.token })).status).toBe(200);
    // Laporan dibatalkan tidak publik → pihak lain 404.
    expect((await api("GET", `/api/reports/${d.id}/history`, { token: rani.token })).status).toBe(404);
    // Laporan publik milik orang lain → 403.
    expect((await api("GET", "/api/reports/TMU-2481/history", { token: rani.token })).status).toBe(403);
  });
});

describe("GET /api/me/reports & flags", () => {
  it("Laporan Saya memuat status non-publik dan bisa difilter jenis", async () => {
    const d = await createReport(rani.token, lostBody());
    const mine = (await api("GET", "/api/me/reports?limit=100", { token: rani.token })).body.data;
    expect(mine.items.map((r: { id: string }) => r.id)).toContain(d.id);
    expect(mine.items.every((r: { isMine: boolean }) => r.isMine)).toBe(true);
    const found = (await api("GET", "/api/me/reports?type=found", { token: rani.token })).body.data;
    expect(found.items.every((r: { type: string }) => r.type === "found")).toBe(true);
  });

  it("laporkan informasi: 201, duplikat → 409, alasan pendek → 422, laporan tak terlihat → 404", async () => {
    expect((await api("POST", "/api/reports/TMU-2481/flags", { token: rani.token, json: { reason: "pendek" } })).status).toBe(422);
    const res = await api("POST", "/api/reports/TMU-2481/flags", {
      token: rani.token,
      json: { reason: "Foto tampak diambil dari internet." },
    });
    expect(res.status).toBe(201);
    expect(res.body.data).toMatchObject({ status: "baru" });
    expect(
      (await api("POST", "/api/reports/TMU-2481/flags", { token: rani.token, json: { reason: "Foto tampak diambil dari internet." } })).status,
    ).toBe(409);
    expect(
      (await api("POST", "/api/reports/TMU-2490/flags", { token: rani.token, json: { reason: "Laporan ini mencurigakan sekali." } })).status,
    ).toBe(404);
  });

  it("kode tidak valid → 404", async () => {
    expect((await api("GET", "/api/reports/INV-091", { token: rani.token })).status).toBe(404);
    expect((await api("GET", "/api/reports/TMU-999999", { token: rani.token })).status).toBe(404);
  });
});
