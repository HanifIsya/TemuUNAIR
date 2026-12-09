import { beforeAll, describe, expect, it } from "vitest";
import { api, DEMO_ACCOUNTS, login, metaIds, testDb, unique, uploadFile, wibDate, type MetaIds } from "./helpers";

type Session = Awaited<ReturnType<typeof login>>;
let maysha: Session;
let dimas: Session;
let rani: Session;
let satria: Session;
let admin: Session; // wilayah Kampus B
let superAdmin: Session;
let ids: MetaIds;

beforeAll(async () => {
  [maysha, dimas, rani, satria, admin, superAdmin] = await Promise.all([
    login(DEMO_ACCOUNTS.maysha),
    login(DEMO_ACCOUNTS.dimas),
    login(DEMO_ACCOUNTS.rani),
    login(DEMO_ACCOUNTS.satria),
    login(DEMO_ACCOUNTS.admin),
    login(DEMO_ACCOUNTS.superAdmin),
  ]);
  ids = await metaIds(admin.token);
});

const OUT = "Di luar lokasi penugasan Anda.";

async function adminPhoto(token: string) {
  return (await uploadFile(token, { purpose: "report" })).body.data.id as number;
}

async function titipBody(token: string, o: Record<string, unknown> = {}) {
  return {
    type: "found",
    source: "admin_titip",
    name: unique("Payung Titipan"),
    categoryId: ids.category("Lainnya"),
    colorCode: "merah",
    locationId: ids.location("Perpustakaan Pusat"),
    occurredDate: wibDate(0),
    occurredTime: "08:00",
    description: "Payung lipat merah diserahkan satpam.",
    ciriKhusus: unique("CIRI-TITIP"),
    condition: "baik",
    imageUploadId: await adminPhoto(token),
    adminNotes: "Diterima shift pagi",
    depositor: { name: "Pak Budi (Satpam)", nimNip: null, phone: "081200000000" },
    storage: { locationId: ids.location("Kantor Lost & Found Kampus B"), room: "R. 104", cabinet: "Rak D", storageCode: "D-01" },
    ...o,
  };
}

async function logs(token: string, qs = "adminId=me&limit=100") {
  return (await api("GET", `/api/admin/activity-logs?${qs}`, { token })).body.data.items as { action: string; entityRef: string; description: string }[];
}

async function userReport(token: string, o: Record<string, unknown> = {}) {
  const res = await api("POST", "/api/reports", {
    token,
    json: {
      type: "lost",
      name: unique("Botol Uji Admin"),
      categoryId: ids.category("Botol minum"),
      colorCode: "biru",
      locationId: ids.location("Fakultas Hukum"),
      occurredDate: wibDate(0),
      description: "Botol minum biru.",
      ...o,
    },
  });
  if (res.status !== 201) throw new Error(JSON.stringify(res.body));
  return res.body.data as { id: string };
}

// ---------------------------------------------------------------------------
describe("POST /api/admin/reports — barang titipan & atas nama pengguna", () => {
  it("admin_titip → laporan tersimpan_lnf + inventory tersimpan terhubung, riwayat & log tercatat", async () => {
    const body = await titipBody(admin.token);
    const res = await api("POST", "/api/admin/reports", { token: admin.token, json: body });
    expect(res.status).toBe(201);
    const { report, inventory } = res.body.data;
    expect(report).toMatchObject({
      type: "found",
      source: "admin_titip",
      status: "tersimpan_lnf",
      statusLabel: "Tersimpan di Lost & Found",
      description: body.description,
      ciriKhusus: body.ciriKhusus,
      adminNotes: "Diterima shift pagi",
      depositor: { name: "Pak Budi (Satpam)", phone: "081200000000" },
      canManage: true,
    });
    expect(report.description).not.toContain(body.ciriKhusus); // ciri khusus tidak digabung ke deskripsi
    expect(report.verifiedAt).toBeTruthy();
    expect(inventory).toMatchObject({ reportId: report.id, status: "tersimpan", storage: "Kantor Lost & Found Kampus B • Rak D D-01" });
    expect(report.inventoryId).toBe(inventory.id);

    const hist = (await api("GET", `/api/reports/${report.id}/history`, { token: admin.token })).body.data;
    expect(hist.map((h: { to: string }) => h.to)).toEqual(["tersimpan_lnf"]);
    const invHist = (await api("GET", `/api/admin/inventory/${inventory.id}/history`, { token: admin.token })).body.data;
    expect(invHist[0]).toMatchObject({ action: "diterima", by: "Putri Rahmawati" });
    expect((await logs(admin.token)).some((l) => l.action === "report.create_titip" && l.entityRef === report.id)).toBe(true);
    // Publik melihat sebagai titipan tanpa ciri khusus.
    const pub = (await api("GET", `/api/reports/${report.id}`, { token: rani.token })).body.data;
    expect(pub).toMatchObject({ owner: "Admin L&F", status: "tersimpan_lnf" });
    expect(pub).not.toHaveProperty("ciriKhusus");
  });

  it("validasi titipan: lost 422, tanpa storage 422, lokasi bukan tempat simpan 422, gudang luar wilayah 403 (super lolos)", async () => {
    expect((await api("POST", "/api/admin/reports", { token: admin.token, json: await titipBody(admin.token, { type: "lost" }) })).status).toBe(422);
    expect((await api("POST", "/api/admin/reports", { token: admin.token, json: await titipBody(admin.token, { storage: null }) })).status).toBe(422);
    const notStorage = await titipBody(admin.token, { storage: { locationId: ids.location("Pos Satpam Kampus B") } });
    expect((await api("POST", "/api/admin/reports", { token: admin.token, json: notStorage })).status).toBe(422);
    const kampusC = { locationId: ids.location("Kantor Lost & Found Kampus C"), cabinet: "Rak A" };
    const out = await api("POST", "/api/admin/reports", { token: admin.token, json: await titipBody(admin.token, { storage: kampusC, locationId: ids.location("FST UNAIR") }) });
    expect(out.status).toBe(403);
    expect(out.body.error).toBe(OUT);
    const sup = await api("POST", "/api/admin/reports", { token: superAdmin.token, json: await titipBody(superAdmin.token, { storage: kampusC, locationId: ids.location("FST UNAIR") }) });
    expect(sup.status).toBe(201);
    expect((await api("POST", "/api/admin/reports", { token: maysha.token, json: await titipBody(maysha.token) })).status).toBe(403);
  });

  it("kegagalan di tengah transaksi (insert inventory gagal) → tidak ada laporan setengah jadi", async () => {
    const body = await titipBody(admin.token, { storage: { locationId: ids.location("Kantor Lost & Found Kampus B"), storageCode: "GAGAL-TX" } });
    await testDb((c) =>
      c.query(`
        CREATE OR REPLACE FUNCTION test_fail_inventory() RETURNS trigger AS $$
        BEGIN
          IF NEW.storage_code = 'GAGAL-TX' THEN RAISE EXCEPTION 'simulasi kegagalan inventory'; END IF;
          RETURN NEW;
        END; $$ LANGUAGE plpgsql;
        DROP TRIGGER IF EXISTS test_fail_inventory ON inventory_items;
        CREATE TRIGGER test_fail_inventory BEFORE INSERT ON inventory_items FOR EACH ROW EXECUTE FUNCTION test_fail_inventory();`),
    );
    try {
      const res = await api("POST", "/api/admin/reports", { token: admin.token, json: body });
      expect(res.status).toBe(500);
    } finally {
      await testDb((c) => c.query("DROP TRIGGER IF EXISTS test_fail_inventory ON inventory_items; DROP FUNCTION IF EXISTS test_fail_inventory();"));
    }
    const found = (await api("GET", `/api/admin/reports?q=${encodeURIComponent(body.name as string)}`, { token: admin.token })).body.data;
    expect(found.total).toBe(0);
    const orphan = await testDb(async (c) => (await c.query("SELECT count(*)::int AS n FROM reports WHERE name = $1", [body.name])).rows[0].n);
    expect(orphan).toBe(0);
  });

  it("source=user → atas nama pengguna (reporter = pengguna, created_by = admin), langsung terverifikasi & notifikasi", async () => {
    const base = {
      type: "lost",
      source: "user",
      name: unique("Charger Laptop"),
      categoryId: ids.category("Elektronik"),
      colorCode: "hitam",
      locationId: ids.location("Fakultas Vokasi"),
      occurredDate: wibDate(0),
      description: "Charger laptop hitam tertinggal di lab.",
    };
    expect((await api("POST", "/api/admin/reports", { token: admin.token, json: base })).status).toBe(422); // tanpa reporterNimNip
    expect((await api("POST", "/api/admin/reports", { token: admin.token, json: { ...base, reporterNimNip: DEMO_ACCOUNTS.superAdmin.nimNip } })).status).toBe(422);
    expect((await api("POST", "/api/admin/reports", { token: admin.token, json: { ...base, reporterNimNip: DEMO_ACCOUNTS.maysha.nimNip, locationId: ids.location("FST UNAIR") } })).status).toBe(403);
    const res = await api("POST", "/api/admin/reports", { token: admin.token, json: { ...base, reporterNimNip: DEMO_ACCOUNTS.maysha.nimNip } });
    expect(res.status).toBe(201);
    const r = res.body.data.report;
    expect(r).toMatchObject({ status: "aktif", source: "user", reporter: { nimNip: DEMO_ACCOUNTS.maysha.nimNip }, createdBy: { name: "Putri Rahmawati" } });
    expect(res.body.data.inventory).toBeNull();
    const mine = (await api("GET", "/api/me/reports?limit=100", { token: maysha.token })).body.data.items;
    expect(mine.map((x: { id: string }) => x.id)).toContain(r.id);
    const n = (await api("GET", "/api/notifications?type=report", { token: maysha.token })).body.data.items;
    expect(n.some((x: { title: string; link: { refId: string } }) => x.title === "Laporan dicatat petugas" && x.link.refId === r.id)).toBe(true);
  });
});

describe("GET/PATCH /api/admin/reports — daftar, wilayah, transisi status", () => {
  let fst: string; // laporan di Kampus C (di luar wilayah admin)
  let local: string; // laporan di Kampus B

  beforeAll(async () => {
    fst = (await userReport(rani.token, { locationId: ids.location("FST UNAIR") })).id;
    local = (await userReport(rani.token)).id;
  });

  it("daftar admin memuat semua status + canManage; scope=mine menyaring wilayah", async () => {
    const all = (await api("GET", "/api/admin/reports?limit=100", { token: admin.token })).body.data.items;
    const byId = new Map(all.map((r: { id: string }) => [r.id, r]));
    expect(byId.get(fst)).toMatchObject({ status: "menunggu_verifikasi", canManage: false });
    expect(byId.get(local)).toMatchObject({ canManage: true });
    expect(byId.has("TMU-2490")).toBe(true);
    const mine = (await api("GET", "/api/admin/reports?scope=mine&limit=100", { token: admin.token })).body.data.items;
    expect(mine.some((r: { id: string }) => r.id === fst)).toBe(false);
    expect(mine.every((r: { canManage: boolean }) => r.canManage)).toBe(true);
    const sup = (await api("GET", `/api/admin/reports?q=${fst}`, { token: superAdmin.token })).body.data.items;
    expect(sup[0]).toMatchObject({ id: fst, canManage: true });
    const filtered = (await api("GET", "/api/admin/reports?status=menunggu_verifikasi&type=lost&limit=100", { token: admin.token })).body.data.items;
    expect(filtered.every((r: { status: string; type: string }) => r.status === "menunggu_verifikasi" && r.type === "lost")).toBe(true);
    expect((await api("GET", "/api/admin/reports", { token: maysha.token })).status).toBe(403);
  });

  it("PATCH: edit data + catatan, log tercatat; luar wilayah 403; pindah lokasi ke luar wilayah 403", async () => {
    const res = await api("PATCH", `/api/admin/reports/${local}`, { token: admin.token, json: { name: "Botol minum biru (dikoreksi)", adminNotes: "Dicek ulang" } });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ name: "Botol minum biru (dikoreksi)", adminNotes: "Dicek ulang" });
    expect((await logs(admin.token)).some((l) => l.action === "report.update" && l.entityRef === local)).toBe(true);

    const denied = await api("PATCH", `/api/admin/reports/${fst}`, { token: admin.token, json: { adminNotes: "x" } });
    expect(denied.status).toBe(403);
    expect(denied.body.error).toBe(OUT);
    expect((await api("PATCH", `/api/admin/reports/${local}`, { token: admin.token, json: { locationId: ids.location("FST UNAIR") } })).status).toBe(403);
    expect((await api("PATCH", `/api/admin/reports/${fst}`, { token: superAdmin.token, json: { adminNotes: "Dicek super admin" } })).status).toBe(200);
  });

  it("transisi status: verifikasi lewat endpoint verify, batal wajib alasan, buka kembali wajib alasan, status turunan 409", async () => {
    expect((await api("PATCH", `/api/admin/reports/${local}`, { token: admin.token, json: { status: "aktif" } })).status).toBe(409); // masih menunggu verifikasi
    await api("POST", `/api/admin/reports/${local}/verify`, { token: admin.token });
    expect((await api("PATCH", `/api/admin/reports/${local}`, { token: admin.token, json: { status: "menunggu_klaim" } })).status).toBe(422); // bukan status dasar laporan hilang
    expect((await api("PATCH", `/api/admin/reports/${local}`, { token: admin.token, json: { status: "dibatalkan" } })).status).toBe(422);
    const cancel = await api("PATCH", `/api/admin/reports/${local}`, { token: admin.token, json: { status: "dibatalkan", statusReason: "Laporan ganda" } });
    expect(cancel.status).toBe(200);
    expect(cancel.body.data.status).toBe("dibatalkan");
    expect((await api("PATCH", `/api/admin/reports/${local}`, { token: admin.token, json: { status: "aktif" } })).status).toBe(422);
    const reopen = await api("PATCH", `/api/admin/reports/${local}`, { token: admin.token, json: { status: "aktif", statusReason: "Ternyata bukan laporan ganda" } });
    expect(reopen.status).toBe(200);
    expect(reopen.body.data.status).toBe("aktif");
    const h = (await api("GET", `/api/reports/${local}/history`, { token: admin.token })).body.data;
    expect(h.slice(-2).map((x: { to: string; reason: string }) => [x.to, x.reason])).toEqual([
      ["dibatalkan", "Laporan ganda"],
      ["aktif", "Ternyata bukan laporan ganda"],
    ]);
    // Status turunan tidak bisa diubah manual (TMU-2458 potensi_cocok → aktif).
    const derived = await api("PATCH", "/api/admin/reports/TMU-2458", { token: admin.token, json: { status: "aktif" } });
    expect(derived.status).toBe(409);
    // Dalam proses serah terima tidak bisa dibatalkan.
    expect((await api("PATCH", "/api/admin/reports/TMU-2481", { token: admin.token, json: { status: "dibatalkan", statusReason: "uji batal" } })).status).toBe(409);
  });
});

describe("inventory admin", () => {
  let titipInv: string;
  let kampusCInv: string;

  beforeAll(async () => {
    titipInv = (await api("POST", "/api/admin/reports", { token: admin.token, json: await titipBody(admin.token) })).body.data.inventory.id;
    kampusCInv = (
      await api("POST", "/api/admin/reports", {
        token: superAdmin.token,
        json: await titipBody(superAdmin.token, {
          locationId: ids.location("FST UNAIR"),
          storage: { locationId: ids.location("Kantor Lost & Found Kampus C"), cabinet: "Rak C" },
        }),
      })
    ).body.data.inventory.id;
  });

  it("GET daftar: incoming, scope, canManage, detail + report", async () => {
    const incoming = (await api("GET", "/api/admin/inventory?incoming=true&limit=100", { token: admin.token })).body.data.items;
    const byId = new Map(incoming.map((i: { id: string }) => [i.id, i]));
    expect(byId.get(titipInv)).toMatchObject({ status: "tersimpan", canManage: true, overdue: false });
    expect(byId.get(kampusCInv)).toMatchObject({ canManage: false });
    const mine = (await api("GET", "/api/admin/inventory?scope=mine&limit=100", { token: admin.token })).body.data.items;
    expect(mine.some((i: { id: string }) => i.id === kampusCInv)).toBe(false);
    const detail = (await api("GET", `/api/admin/inventory/${titipInv}`, { token: admin.token })).body.data;
    expect(detail.report.inventoryId).toBe(titipInv);
    expect((await api("GET", "/api/admin/inventory?overdue=true", { token: admin.token })).status).toBe(200);
  });

  it("POST: laporan temuan pengguna dibawa ke kantor → 201; duplikat 409; laporan hilang 409; gudang luar wilayah 403", async () => {
    const up = await uploadFile(dimas.token, { purpose: "report" });
    const f = await api("POST", "/api/reports", {
      token: dimas.token,
      json: {
        type: "found", name: unique("Kunci motor"), categoryId: ids.category("Kunci"), colorCode: "hitam",
        locationId: ids.location("Fakultas Hukum"), occurredDate: wibDate(0), description: "Kunci motor di parkiran.",
        ciriKhusus: "Gantungan bola", condition: "baik", imageUploadId: up.body.data.id,
      },
    });
    const kode = f.body.data.id;
    const storage = { locationId: ids.location("Kantor Lost & Found Kampus B"), cabinet: "Rak E" };
    expect((await api("POST", "/api/admin/inventory", { token: admin.token, json: { reportId: kode, condition: "baik", storage } })).status).toBe(409); // belum terverifikasi
    await api("POST", `/api/admin/reports/${kode}/verify`, { token: admin.token });
    expect(
      (await api("POST", "/api/admin/inventory", { token: admin.token, json: { reportId: kode, condition: "baik", storage: { locationId: ids.location("Kantor Lost & Found Kampus C") } } })).status,
    ).toBe(403);
    const res = await api("POST", "/api/admin/inventory", { token: admin.token, json: { reportId: kode, condition: "baik", storage } });
    expect(res.status).toBe(201);
    expect(res.body.data).toMatchObject({ reportId: kode, status: "tersimpan", source: "user" });
    expect((await api("POST", "/api/admin/inventory", { token: admin.token, json: { reportId: kode, condition: "baik", storage } })).status).toBe(409);
    expect((await api("POST", "/api/admin/inventory", { token: admin.token, json: { reportId: "TMU-2458", condition: "baik", storage } })).status).toBe(409);
    expect((await logs(admin.token)).some((l) => l.action === "inventory.create" && l.entityRef === res.body.data.id)).toBe(true);
  });

  it("PATCH: kondisi & pindah rak → riwayat; sudah_diambil 409; status otomatis 409; tidak_aktif wajib note → laporan ikut dibatalkan", async () => {
    const res = await api("PATCH", `/api/admin/inventory/${titipInv}`, {
      token: admin.token,
      json: { condition: "rusak_ringan", storage: { cabinet: "Rak F", storageCode: "F-09" }, note: "Gagang patah sedikit" },
    });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ condition: "Rusak ringan", conditionCode: "rusak_ringan", storage: "Kantor Lost & Found Kampus B • Rak F F-09" });
    const hist = (await api("GET", `/api/admin/inventory/${titipInv}/history`, { token: admin.token })).body.data;
    expect(hist.map((h: { action: string }) => h.action)).toEqual(["diterima", "ubah_kondisi", "pindah_lokasi"]);

    expect((await api("PATCH", `/api/admin/inventory/${titipInv}`, { token: admin.token, json: { status: "sudah_diambil" } })).status).toBe(409);
    expect((await api("PATCH", `/api/admin/inventory/${titipInv}`, { token: admin.token, json: { status: "menunggu_pengambilan" } })).status).toBe(409);
    expect((await api("PATCH", `/api/admin/inventory/${titipInv}`, { token: admin.token, json: { status: "selesai" } })).status).toBe(409);
    expect((await api("PATCH", `/api/admin/inventory/${titipInv}`, { token: admin.token, json: { status: "tidak_aktif" } })).status).toBe(422);
    const off = await api("PATCH", `/api/admin/inventory/${titipInv}`, { token: admin.token, json: { status: "tidak_aktif", note: "Didonasikan setelah 90 hari" } });
    expect(off.status).toBe(200);
    expect(off.body.data.status).toBe("tidak_aktif");
    const detail = (await api("GET", `/api/admin/inventory/${titipInv}`, { token: admin.token })).body.data;
    expect(detail.report.status).toBe("dibatalkan");
    expect((await logs(admin.token)).filter((l) => l.action === "inventory.update" && l.entityRef === titipInv).length).toBeGreaterThanOrEqual(2);
  });

  it("wilayah: admin luar wilayah 403 (PATCH & pindah ke gudang luar wilayah); super admin lolos", async () => {
    const denied = await api("PATCH", `/api/admin/inventory/${kampusCInv}`, { token: admin.token, json: { condition: "rusak_berat" } });
    expect(denied.status).toBe(403);
    expect(denied.body.error).toBe(OUT);
    const anotherLocal = (await api("POST", "/api/admin/reports", { token: admin.token, json: await titipBody(admin.token) })).body.data.inventory.id;
    expect(
      (await api("PATCH", `/api/admin/inventory/${anotherLocal}`, { token: admin.token, json: { storage: { locationId: ids.location("Kantor Lost & Found Kampus C") } } })).status,
    ).toBe(403);
    expect((await api("PATCH", `/api/admin/inventory/${kampusCInv}`, { token: superAdmin.token, json: { condition: "rusak_berat" } })).status).toBe(200);
  });
});

describe("flag konten", () => {
  it("daftar flag; PATCH luar wilayah 403, super lolos, wilayah sendiri 200 + log", async () => {
    const fstR = (await userReport(maysha.token, { locationId: ids.location("FST UNAIR") })).id;
    await api("POST", `/api/admin/reports/${fstR}/verify`, { token: superAdmin.token });
    const localR = (await userReport(maysha.token)).id;
    await api("POST", `/api/admin/reports/${localR}/verify`, { token: admin.token });
    const f1 = (await api("POST", `/api/reports/${fstR}/flags`, { token: dimas.token, json: { reason: "Foto tidak sesuai deskripsi barang." } })).body.data.id;
    const f2 = (await api("POST", `/api/reports/${localR}/flags`, { token: dimas.token, json: { reason: "Laporan ini kemungkinan ganda." } })).body.data.id;

    const list = (await api("GET", "/api/admin/flags?status=baru&limit=100", { token: admin.token })).body.data.items;
    const byId = new Map(list.map((f: { id: number }) => [f.id, f]));
    expect(byId.get(f1)).toMatchObject({ canManage: false, reporter: { name: "Dimas Arya Pratama" } });
    expect(byId.get(f2)).toMatchObject({ canManage: true, statusLabel: "Baru" });

    const denied = await api("PATCH", `/api/admin/flags/${f1}`, { token: admin.token, json: { status: "ditinjau" } });
    expect(denied.status).toBe(403);
    expect((await api("PATCH", `/api/admin/flags/${f1}`, { token: superAdmin.token, json: { status: "ditolak" } })).body.data.status).toBe("ditolak");
    const okRes = await api("PATCH", `/api/admin/flags/${f2}`, { token: admin.token, json: { status: "ditinjau" } });
    expect(okRes.status).toBe(200);
    expect(okRes.body.data).toMatchObject({ status: "ditinjau", statusLabel: "Ditinjau" });
    expect((await logs(admin.token)).some((l) => l.action === "flag.review" && l.entityRef === String(f2))).toBe(true);
  });
});

describe("kategori", () => {
  it("non-super 403; slug otomatis; duplikat 409; Lainnya tidak bisa dinonaktifkan; kategori nonaktif hilang dari meta", async () => {
    const list = (await api("GET", "/api/admin/categories", { token: admin.token })).body.data;
    expect(list.some((c: { slug: string }) => c.slug === "lainnya")).toBe(true);
    expect((await api("POST", "/api/admin/categories", { token: admin.token, json: { name: "Jam Tangan" } })).status).toBe(403);
    const created = await api("POST", "/api/admin/categories", { token: superAdmin.token, json: { name: "Jam Tangan Pintar" } });
    expect(created.status).toBe(201);
    expect(created.body.data).toMatchObject({ slug: "jam-tangan-pintar", name: "Jam Tangan Pintar", active: true });
    expect((await api("POST", "/api/admin/categories", { token: superAdmin.token, json: { name: "jam tangan pintar" } })).status).toBe(409);
    expect((await api("POST", "/api/admin/categories", { token: superAdmin.token, json: { name: "Jam-Tangan Pintar!" } })).status).toBe(409); // slug sama

    const lainnya = list.find((c: { slug: string }) => c.slug === "lainnya");
    const off = await api("PATCH", `/api/admin/categories/${lainnya.id}`, { token: superAdmin.token, json: { active: false } });
    expect(off.status).toBe(409);
    expect((await api("PATCH", `/api/admin/categories/${created.body.data.id}`, { token: admin.token, json: { active: false } })).status).toBe(403);
    const deact = await api("PATCH", `/api/admin/categories/${created.body.data.id}`, { token: superAdmin.token, json: { active: false, sortOrder: 50 } });
    expect(deact.body.data).toMatchObject({ active: false, sortOrder: 50, slug: "jam-tangan-pintar" });
    const meta = (await api("GET", "/api/meta", { token: maysha.token })).body.data;
    expect(meta.categories.some((c: { slug: string }) => c.slug === "jam-tangan-pintar")).toBe(false);
    const superLogs = await logs(superAdmin.token);
    expect(superLogs.some((l) => l.action === "category.create")).toBe(true);
    expect(superLogs.some((l) => l.action === "category.update")).toBe(true);
  });
});

describe("dashboard & log aktivitas", () => {
  it("dashboard sesuai bentuk kontrak; scope mine vs all", async () => {
    const res = await api("GET", "/api/admin/dashboard", { token: admin.token });
    expect(res.status).toBe(200);
    const d = res.body.data;
    expect(d.admin).toMatchObject({ name: "Putri Rahmawati", lokasiPenugasan: "Kampus B", isSuperAdmin: false });
    for (const k of ["reports", "lost", "found", "activeReports", "pendingVerification", "inventoryStored", "claimsPending", "claimsDisputed", "returned", "users"]) {
      expect(typeof d.totals[k], k).toBe("number");
    }
    expect(d.totals.reports).toBe(d.totals.lost + d.totals.found);
    expect(d.matches).toEqual({ new: expect.any(Number), needsReview: expect.any(Number) });
    expect(d.monthlyTrend).toHaveLength(6);
    expect(d.incomingDeposits.count).toBeGreaterThanOrEqual(1);
    expect(d.recentActivity.length).toBeGreaterThan(0);
    expect(d.tools).toMatchObject({ matchMinScore: 75, registeredUsers: expect.any(Number) });
    const all = (await api("GET", "/api/admin/dashboard?scope=all", { token: admin.token })).body.data;
    expect(all.totals.reports).toBeGreaterThan(d.totals.reports); // ada laporan Kampus C
    expect((await api("GET", "/api/admin/dashboard", { token: maysha.token })).status).toBe(403);
  });

  it("log aktivitas: default milik sendiri, adminId=all, filter action & tanggal", async () => {
    const mine = await logs(admin.token);
    expect(mine.length).toBeGreaterThan(0);
    const all = (await api("GET", "/api/admin/activity-logs?adminId=all&limit=100", { token: admin.token })).body.data;
    expect(all.items.some((l: { admin: string }) => l.admin === "Bambang Setiawan")).toBe(true);
    const verify = await logs(admin.token, "adminId=me&action=report.verify&limit=100");
    expect(verify.every((l) => l.action === "report.verify")).toBe(true);
    const future = (await api("GET", `/api/admin/activity-logs?adminId=all&from=${wibDate(5)}`, { token: admin.token })).body.data;
    expect(future.total).toBe(0);
  });
});

describe("analitik (dataset terkendali, period=custom)", () => {
  // Rentang khusus jauh di masa lalu supaya tidak tercampur data uji/seed lain.
  const FROM = "2024-03-04";
  const TO = "2024-03-10";
  const at = (date: string, time: string) => Date.parse(`${date}T${time}:00+07:00`);

  async function make(token: string, body: Record<string, unknown>) {
    const res = await api("POST", "/api/reports", { token, json: body });
    if (res.status !== 201) throw new Error(JSON.stringify(res.body));
    return res.body.data.id as string;
  }
  async function found(token: string, o: Record<string, unknown>) {
    const up = await uploadFile(token, { purpose: "report" });
    return make(token, { type: "found", condition: "baik", ciriKhusus: unique("CIRI"), imageUploadId: up.body.data.id, locationId: ids.location("Fakultas Hukum"), description: "Barang uji analitik.", ...o });
  }
  async function lost(token: string, o: Record<string, unknown>) {
    return make(token, { type: "lost", locationId: ids.location("Fakultas Hukum"), description: "Barang uji analitik.", ...o });
  }
  async function complete(claimant: Session, holder: Session, foundKode: string, lostKode?: string) {
    const c = (await api("POST", `/api/reports/${foundKode}/claims`, {
      token: claimant.token,
      json: { proofText: "Barang ini milik saya, hilang saat kuliah pagi.", ciriAnswer: "Ada stiker kecil", ...(lostKode ? { lostReportId: lostKode } : {}) },
    })).body.data;
    const conv = (await api("POST", `/api/claims/${c.id}/approve`, { token: holder.token, json: {} })).body.data.claim.conversationId;
    const h = (await api("POST", `/api/conversations/${conv}/handovers`, { token: claimant.token, json: { scheduledDate: wibDate(1), scheduledTime: "10:00", meetingLocationId: ids.location("Pos Satpam Kampus B") } })).body.data;
    await api("POST", `/api/handovers/${h.id}/accept`, { token: holder.token });
    const qr = (await api("GET", `/api/handovers/${h.id}/qr`, { token: claimant.token })).body.data.qrPayload;
    const scan = await api("POST", "/api/handovers/scan", { token: holder.token, json: { qrPayload: qr } });
    if (scan.status !== 200) throw new Error(JSON.stringify(scan.body));
  }

  let L1: string, L2: string, F1: string, F2: string, F3: string;

  beforeAll(async () => {
    L1 = await lost(maysha.token, { name: "Speaker bluetooth JBL", categoryId: ids.category("Elektronik"), colorCode: "hitam", occurredDate: "2024-03-04", occurredTime: "09:00" });
    L2 = await lost(rani.token, { name: "Tas selempang", categoryId: ids.category("Tas"), colorCode: "cokelat", occurredDate: "2024-03-05", occurredTime: "09:00" });
    F1 = await found(dimas.token, { name: "Speaker bluetooth JBL hitam", categoryId: ids.category("Elektronik"), colorCode: "hitam", occurredDate: "2024-03-05", occurredTime: "10:00" });
    F2 = await found(satria.token, { name: "Tas selempang cokelat", categoryId: ids.category("Tas"), colorCode: "cokelat", occurredDate: "2024-03-06", occurredTime: "10:00" });
    F3 = await found(dimas.token, { name: "Dompet kulit", categoryId: ids.category("Dompet"), colorCode: "ungu", occurredDate: "2024-03-08", occurredTime: "15:00" });
    const rejected = await lost(rani.token, { name: "Laporan palsu", categoryId: ids.category("Kunci"), colorCode: "hitam", occurredDate: "2024-03-07" });
    await lost(rani.token, { name: "Belum diverifikasi", categoryId: ids.category("Kunci"), colorCode: "hitam", occurredDate: "2024-03-07" });
    for (const k of [L1, L2, F1, F2, F3]) await api("POST", `/api/admin/reports/${k}/verify`, { token: admin.token });
    await api("POST", `/api/admin/reports/${rejected}/reject`, { token: admin.token, json: { reason: "Laporan tidak valid" } });

    await complete(maysha, dimas, F1, L1); // berasal dari match L1↔F1
    await complete(rani, satria, F2); // klaim tanpa laporan hilang tertaut → bukan dari match
    await api("POST", "/api/admin/inventory", {
      token: admin.token,
      json: { reportId: F3, condition: "baik", storage: { locationId: ids.location("Kantor Lost & Found Kampus B"), cabinet: "Rak Z" } },
    });
  });

  it("angka cocok dengan perhitungan manual", async () => {
    const res = await api("GET", `/api/admin/analytics?period=custom&from=${FROM}&to=${TO}`, { token: admin.token });
    expect(res.status).toBe(200);
    const a = res.body.data;
    expect(a.period).toEqual({ from: FROM, to: TO, label: `${FROM} s.d. ${TO}` });
    // Laporan sah: L1, L2 (lost), F1, F2, F3 (found). Ditolak & menunggu verifikasi tidak dihitung.
    expect(a.totals).toMatchObject({ lost: 2, found: 3, returned: 2 });
    expect(a.successHandoverRate).toEqual({ value: Math.round((100 * 2) / 3), deltaVsPrev: null }); // 67; periode sebelumnya kosong
    const now = Date.now();
    const expectedDays = ((now - at("2024-03-05", "10:00")) + (now - at("2024-03-06", "10:00"))) / 2 / 86_400_000;
    expect(Math.abs(a.avgReturnDays - expectedDays)).toBeLessThanOrEqual(0.1);
    expect(a.matchingEffectiveness).toBe(50); // 1 dari 2 serah terima berasal dari match
    expect(a.byCategory).toEqual([
      { category: "Elektronik", count: 2 },
      { category: "Tas", count: 2 },
      { category: "Dompet", count: 1 },
    ]);
    expect(a.byLocation).toEqual([{ location: "Fakultas Hukum", count: 5 }]);
    expect(a.trend).toEqual([
      { bucket: "2024-03-04", label: "4 Mar", lost: 1, found: 0 },
      { bucket: "2024-03-05", label: "5 Mar", lost: 1, found: 1 },
      { bucket: "2024-03-06", label: "6 Mar", lost: 0, found: 1 },
      { bucket: "2024-03-07", label: "7 Mar", lost: 0, found: 0 },
      { bucket: "2024-03-08", label: "8 Mar", lost: 0, found: 1 },
      { bucket: "2024-03-09", label: "9 Mar", lost: 0, found: 0 },
      { bucket: "2024-03-10", label: "10 Mar", lost: 0, found: 0 },
    ]);
    expect(a.inventoryActivity).toEqual({ received: 1, retrieved: 0 });
    expect(a.claims).toEqual({ submitted: 2, approved: 2, rejected: 0, disputed: 0 });
    expect(a.matching.leadingToHandover).toBe(1);
    expect(a.matching.generated).toBe(a.matching.high + a.matching.review + a.matching.low);
  });

  it("filter lokasi: Kampus B (induk Fakultas Hukum) sama; Kampus C kosong", async () => {
    const b = (await api("GET", `/api/admin/analytics?period=custom&from=${FROM}&to=${TO}&locationId=${ids.location("Kampus B")}`, { token: admin.token })).body.data;
    expect(b.totals).toMatchObject({ lost: 2, found: 3, returned: 2 });
    const c = (await api("GET", `/api/admin/analytics?period=custom&from=${FROM}&to=${TO}&locationId=${ids.location("Kampus C")}`, { token: admin.token })).body.data;
    expect(c.totals).toMatchObject({ lost: 0, found: 0, returned: 0 });
    expect(c.successHandoverRate.value).toBeNull();
    expect(c.avgReturnDays).toBeNull();
    expect(c.matchingEffectiveness).toBeNull();
  });

  it("periode preset & validasi; tren bulanan untuk rentang panjang; ekspor 501", async () => {
    for (const period of ["7d", "30d", "1y", "semester"]) {
      const r = await api("GET", `/api/admin/analytics?period=${period}`, { token: admin.token });
      expect(r.status, period).toBe(200);
    }
    const sem = (await api("GET", "/api/admin/analytics?period=semester", { token: admin.token })).body.data.period;
    expect(sem.label).toMatch(/^Semester (Ganjil|Genap) \d{4}\/\d{4}$/);
    const year = (await api("GET", "/api/admin/analytics?period=custom&from=2024-01-01&to=2024-12-31", { token: admin.token })).body.data;
    expect(year.trend).toHaveLength(12);
    expect(year.trend[2]).toMatchObject({ bucket: "2024-03", label: "Mar", lost: 2, found: 3 });
    expect((await api("GET", "/api/admin/analytics?period=custom&from=2024-03-10", { token: admin.token })).status).toBe(422);
    expect((await api("GET", "/api/admin/analytics?period=custom&from=2024-03-10&to=2024-03-01", { token: admin.token })).status).toBe(422);
    expect((await api("GET", "/api/admin/analytics?period=custom&from=2020-01-01&to=2024-01-01", { token: admin.token })).status).toBe(422);
    const exp = await api("GET", "/api/admin/analytics/export?format=pdf", { token: admin.token });
    expect(exp.status).toBe(501);
    expect(exp.body).toEqual({ error: "Ekspor belum tersedia." });
    expect((await api("GET", "/api/admin/analytics", { token: maysha.token })).status).toBe(403);
  });
});

describe("pengguna & status akun (dijalankan terakhir: mengubah sesi admin)", () => {
  it("daftar tanpa kontak, detail dengan counts & rating", async () => {
    const list = (await api("GET", "/api/admin/users?q=Maysha", { token: admin.token })).body.data.items;
    const mayshaAccount = list.find((account: { nimNip: string }) => account.nimNip === DEMO_ACCOUNTS.maysha.nimNip);
    expect(mayshaAccount).toMatchObject({ name: "Maysha Putri", nimNip: DEMO_ACCOUNTS.maysha.nimNip, role: "user", statusLabel: "Aktif" });
    expect(mayshaAccount).not.toHaveProperty("email");
    expect(mayshaAccount).not.toHaveProperty("phone");
    const admins = (await api("GET", "/api/admin/users?role=admin", { token: admin.token })).body.data.items;
    expect(admins.map((u: { name: string }) => u.name).sort()).toEqual(["Bambang Setiawan", "Putri Rahmawati"]);
    const byNim = (await api("GET", `/api/admin/users?q=${DEMO_ACCOUNTS.dimas.nimNip}`, { token: admin.token })).body.data.items;
    const detail = (await api("GET", `/api/admin/users/${byNim[0].id}`, { token: admin.token })).body.data;
    expect(detail).toMatchObject({ name: "Dimas Arya Pratama", email: "dimas.arya@unair.ac.id" });
    expect(detail.counts.reports).toBeGreaterThan(0);
    expect(detail.counts.handoversCompleted).toBeGreaterThanOrEqual(1); // analitik: Dimas menyerahkan F1
    expect(detail.rating === null || typeof detail.rating === "number").toBe(true);
    expect(detail.recentActivity.length).toBeGreaterThan(0);
    expect((await api("GET", "/api/admin/users/999999", { token: admin.token })).status).toBe(404);
  });

  it("aktifkan → login; tangguhkan → token lama 401 & login 403; alasan wajib; diri sendiri 409; admin lain hanya super", async () => {
    const andi = (await api("GET", `/api/admin/users?q=${DEMO_ACCOUNTS.suspended.nimNip}`, { token: admin.token })).body.data.items[0];
    expect(andi.status).toBe("ditangguhkan");
    expect((await api("POST", `/api/admin/users/${andi.id}/status`, { token: admin.token, json: { status: "aktif" } })).status).toBe(200);
    const s = await login(DEMO_ACCOUNTS.suspended);
    expect((await api("GET", "/api/auth/me", { token: s.token })).status).toBe(200);

    expect((await api("POST", `/api/admin/users/${andi.id}/status`, { token: admin.token, json: { status: "ditangguhkan" } })).status).toBe(422);
    const sus = await api("POST", `/api/admin/users/${andi.id}/status`, { token: admin.token, json: { status: "ditangguhkan", reason: "Membuat laporan palsu berulang." } });
    expect(sus.status).toBe(200);
    expect(sus.body.data).toMatchObject({ status: "ditangguhkan", statusReason: "Membuat laporan palsu berulang." });
    expect((await api("GET", "/api/auth/me", { token: s.token })).status).toBe(401);
    expect((await api("POST", "/api/auth/login", { json: DEMO_ACCOUNTS.suspended })).status).toBe(403);
    expect((await logs(admin.token)).some((l) => l.action === "user.suspend" && l.entityRef === String(andi.id))).toBe(true);

    expect((await api("POST", `/api/admin/users/${admin.user.id}/status`, { token: admin.token, json: { status: "diblokir", reason: "uji diri sendiri" } })).status).toBe(409);
    expect((await api("POST", `/api/admin/users/${superAdmin.user.id}/status`, { token: admin.token, json: { status: "ditangguhkan", reason: "uji admin lain" } })).status).toBe(403);
    expect((await api("POST", `/api/admin/users/${andi.id}/status`, { token: maysha.token, json: { status: "aktif" } })).status).toBe(403);

    // Super admin boleh menangguhkan admin lain → sesi admin itu langsung berakhir; lalu dipulihkan.
    const susAdmin = await api("POST", `/api/admin/users/${admin.user.id}/status`, { token: superAdmin.token, json: { status: "ditangguhkan", reason: "Uji penangguhan admin" } });
    expect(susAdmin.status).toBe(200);
    expect((await api("GET", "/api/admin/health", { token: admin.token })).status).toBe(401);
    expect((await api("POST", `/api/admin/users/${admin.user.id}/status`, { token: superAdmin.token, json: { status: "aktif" } })).status).toBe(200);
    expect((await api("GET", "/api/admin/health", { token: (await login(DEMO_ACCOUNTS.admin)).token })).status).toBe(200);
  });
});
