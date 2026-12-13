import { beforeAll, describe, expect, it } from "vitest";
import { api, DEMO_ACCOUNTS, login, metaIds, rawGet, testDb, unique, uploadFile, wibDate, type MetaIds } from "./helpers";

type Session = Awaited<ReturnType<typeof login>>;
let maysha: Session;
let dimas: Session;
let rani: Session;
let satria: Session;
let admin: Session; // wilayah Kampus B
let superAdmin: Session;
let ids: MetaIds;
let posSatpam: number;
let lobbyPerpus: number;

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
  posSatpam = ids.location("Pos Satpam Kampus B");
  lobbyPerpus = ids.location("Lobby Perpustakaan");
});

// ---------------------------------------------------------------------------
// Helper alur
// ---------------------------------------------------------------------------
async function ok201(res: { status: number; body: any }, what: string) {
  if (res.status !== 201 && res.status !== 200) throw new Error(`${what} gagal: ${res.status} ${JSON.stringify(res.body)}`);
  return res.body.data;
}

async function newFound(token: string, o: Record<string, unknown> = {}) {
  const up = await uploadFile(token, { purpose: "report" });
  const secret = unique("CIRI-RAHASIA");
  const d = await ok201(
    await api("POST", "/api/reports", {
      token,
      json: {
        type: "found",
        name: unique("Powerbank Anker"),
        categoryId: ids.category("Elektronik"),
        colorCode: "hitam",
        locationId: ids.location("Fakultas Hukum"),
        occurredDate: wibDate(0),
        occurredTime: "07:00",
        description: "Powerbank tertinggal di meja kelas.",
        ciriKhusus: secret,
        condition: "baik",
        imageUploadId: up.body.data.id,
        ...o,
      },
    }),
    "buat laporan temuan",
  );
  if (!o.publish) await ok201(await api("POST", `/api/admin/reports/${d.id}/verify`, { token: admin.token }), "verifikasi");
  return { kode: d.id as string, secret };
}

async function newLost(token: string, o: Record<string, unknown> = {}) {
  const d = await ok201(
    await api("POST", "/api/reports", {
      token,
      json: {
        type: "lost",
        name: unique("Powerbank hilang"),
        categoryId: ids.category("Elektronik"),
        colorCode: "hitam",
        locationId: ids.location("Fakultas Hukum"),
        occurredDate: wibDate(0),
        occurredTime: "06:30",
        description: "Powerbank hitam.",
        ...o,
      },
    }),
    "buat laporan hilang",
  );
  if (!o.publish) await ok201(await api("POST", `/api/admin/reports/${d.id}/verify`, { token: admin.token }), "verifikasi");
  return d.id as string;
}

const claimBody = (o: Record<string, unknown> = {}) => ({
  proofText: "Barang ini milik saya, tertinggal setelah kuliah pagi di ruang kelas.",
  ciriAnswer: "Ada stiker kecil di sisi belakang",
  ...o,
});

async function claim(token: string, foundKode: string, o: Record<string, unknown> = {}) {
  return ok201(await api("POST", `/api/reports/${foundKode}/claims`, { token, json: claimBody(o) }), "klaim");
}

const statusOf = async (kode: string) => (await api("GET", `/api/reports/${kode}`, { token: superAdmin.token })).body.data.status;
const convOf = async (token: string, id: string) => (await api("GET", `/api/conversations/${id}`, { token })).body.data;
const schedule = (o: Record<string, unknown> = {}) => ({ scheduledDate: wibDate(1), scheduledTime: "10:00", meetingLocationId: posSatpam, ...o });

describe("alur Maysha: publikasi, kontak langsung, lalu QR", () => {
  it("pemilik menautkan laporan setelah chat dibuka; QR menutup pasangan itu saja", async () => {
    const found = await newFound(dimas.token, { publish: true });
    const lost = await newLost(maysha.token, { publish: true });
    const other = await newLost(maysha.token, { publish: true });
    const contact = (relatedReportId?: string) => api("POST", `/api/reports/${found.kode}/contact`, {
      token: maysha.token, json: { relatedReportId },
    });
    const chat = await ok201(await contact(), "chat tanpa laporan");
    expect((await api("POST", `/api/reports/${lost}/contact`, {
      token: dimas.token, json: { relatedReportId: found.kode },
    })).status).toBe(409);
    expect((await contact(lost)).body.data.id).toBe(chat.id);
    expect((await contact(other)).status).toBe(409);
    const h = await ok201(await api("POST", `/api/conversations/${chat.id}/handovers`, {
      token: dimas.token, json: schedule(),
    }), "jadwal");
    expect((await api("POST", `/api/handovers/${h.id}/accept`, { token: maysha.token })).status).toBe(200);
    const qr = await ok201(await api("GET", `/api/handovers/${h.id}/qr`, { token: maysha.token }), "QR");
    expect((await api("POST", "/api/handovers/scan", {
      token: dimas.token, json: { qrPayload: qr.qrPayload, handoverId: h.id },
    })).body.data.conversationLocked).toBe(true);
    expect(await statusOf(lost)).toBe("selesai");
    expect(await statusOf(found.kode)).toBe("selesai");
    expect(await statusOf(other)).not.toBe("selesai");
  });

  it("kedua arah masuk ke chat yang sama; QR menyelesaikan hanya satu transaksi", async () => {
    const found = await newFound(dimas.token, { publish: true });
    const lost = await newLost(maysha.token, { publish: true });
    const contact = (token: string, kode: string, relatedReportId?: string) =>
      api("POST", `/api/reports/${kode}/contact`, { token, json: { relatedReportId } });
    expect(["menunggu_klaim", "potensi_cocok"]).toContain(await statusOf(found.kode));
    expect(["aktif", "potensi_cocok"]).toContain(await statusOf(lost));
    expect((await contact(dimas.token, found.kode)).status).toBe(403);
    expect((await contact(dimas.token, lost)).status).toBe(422);

    const [fromFinder, fromSeeker] = await Promise.all([
      contact(dimas.token, lost, found.kode),
      contact(maysha.token, found.kode, lost),
    ]);
    expect([fromFinder.status, fromSeeker.status].sort()).toEqual([200, 201]);
    expect(fromFinder.body.data.id).toBe(fromSeeker.body.data.id);
    const conversation = fromSeeker.body.data;
    const other = await ok201(await contact(rani.token, found.kode), "percakapan kedua");
    const report = (await api("GET", `/api/reports/${found.kode}`, { token: maysha.token })).body.data;
    expect(report).not.toHaveProperty("ciriKhusus");
    expect((await api("GET", `/api/conversations/${conversation.id}/messages`, { token: rani.token })).status).toBe(403);
    expect((await api("POST", `/api/conversations/${conversation.id}/messages`, {
      token: dimas.token, json: { text: "Saya menemukan barangnya." },
    })).status).toBe(201);
    expect((await api("POST", `/api/claims/${conversation.claimId}/approve`, { token: dimas.token, json: {} })).status).toBe(409);

    const propose = (id: string, token: string) =>
      api("POST", `/api/conversations/${id}/handovers`, { token, json: schedule() });
    const primary = await ok201(await propose(conversation.id, maysha.token), "usul jadwal");
    const competing = await ok201(await propose(other.id, rani.token), "usul jadwal lain");
    const approve = (kode: string, token: string) => api("POST", `/api/handovers/${kode}/accept`, { token });
    expect((await approve(primary.id, maysha.token)).status).toBe(403);
    expect((await approve(primary.id, dimas.token)).status).toBe(200);
    expect((await approve(competing.id, dimas.token)).status).toBe(409);
    expect(await statusOf(found.kode)).toBe("terjadwal");
    expect((await api("GET", `/api/handovers/${primary.id}/qr`, { token: dimas.token })).status).toBe(403);
    const qr = await ok201(await api("GET", `/api/handovers/${primary.id}/qr`, { token: maysha.token }), "QR pemilik");
    const scan = (token: string) => api("POST", "/api/handovers/scan", {
      token, json: { qrPayload: qr.qrPayload, handoverId: primary.id },
    });
    expect((await scan(rani.token)).status).toBe(403);
    expect((await scan(dimas.token)).body.data.conversationLocked).toBe(true);
    expect((await scan(dimas.token)).body.details.reason).toBe("used");
    expect(await statusOf(found.kode)).toBe("selesai");
    expect(await statusOf(lost)).toBe("selesai");
    expect((await convOf(maysha.token, conversation.id)).locked).toBe(true);
    expect((await convOf(rani.token, other.id)).locked).toBe(false);
  });

  it("pembatalan jadwal membebaskan barang untuk percakapan lain", async () => {
    const found = await newFound(dimas.token, { publish: true });
    const reserve = async (token: string) => {
      const c = await ok201(await api("POST", `/api/reports/${found.kode}/contact`, { token, json: {} }), "chat");
      const h = await ok201(await api("POST", `/api/conversations/${c.id}/handovers`, { token, json: schedule() }), "usulan");
      expect((await api("POST", `/api/handovers/${h.id}/accept`, { token: dimas.token })).status).toBe(200);
      return h;
    };
    const first = await reserve(maysha.token);
    expect((await api("POST", `/api/handovers/${first.id}/reject`, { token: dimas.token, json: {} })).status).toBe(200);
    expect((await reserve(rani.token)).id).not.toBe(first.id);
  });

  it("admin yang mengunggah titipan menjadi penemu dan memindai QR tanpa persetujuan klaim", async () => {
    const upload = await uploadFile(admin.token, { purpose: "report" });
    const { report, inventory } = await ok201(await api("POST", "/api/admin/reports", {
      token: admin.token,
      json: {
        source: "admin_titip", type: "found", name: unique("Dompet titipan"),
        categoryId: ids.category("Elektronik"), colorCode: "hitam", locationId: ids.location("Fakultas Hukum"),
        occurredDate: wibDate(0), description: "Ditemukan di dekat loket.", ciriKhusus: "Tanda di bagian dalam.",
        condition: "baik", imageUploadId: upload.body.data.id,
        storage: { locationId: ids.location("Kantor Lost & Found Kampus B") },
      },
    }), "barang titipan");
    const chat = await ok201(await api("POST", `/api/reports/${report.id}/contact`, { token: maysha.token, json: {} }), "chat titipan");
    expect((await convOf(admin.token, chat.id)).myRole).toBe("holder");
    const h = await ok201(await api("POST", `/api/conversations/${chat.id}/handovers`, { token: maysha.token, json: schedule() }), "usulan");
    expect((await api("POST", `/api/handovers/${h.id}/accept`, { token: admin.token })).status).toBe(200);
    const qr = await ok201(await api("GET", `/api/handovers/${h.id}/qr`, { token: maysha.token }), "QR");
    expect((await api("POST", "/api/handovers/scan", {
      token: admin.token, json: { qrPayload: qr.qrPayload },
    })).status).toBe(200);
    const stored = await api("GET", `/api/admin/inventory/${inventory.id}`, { token: admin.token });
    expect(stored.body.data.status).toBe("sudah_diambil");
  });
});

/** Laporan temuan → klaim → approve → usulan → accept. Mengembalikan konteks transaksi terjadwal. */
async function scheduledTransaction(claimant: Session, holder: Session) {
  const found = await newFound(holder.token);
  const c = await claim(claimant.token, found.kode);
  const appr = await ok201(await api("POST", `/api/claims/${c.id}/approve`, { token: holder.token, json: {} }), "approve");
  const convId = appr.claim.conversationId as string;
  const h = await ok201(await api("POST", `/api/conversations/${convId}/handovers`, { token: claimant.token, json: schedule() }), "usulan");
  await ok201(await api("POST", `/api/handovers/${h.id}/accept`, { token: holder.token }), "accept");
  return { found, claimKode: c.id as string, convId, handoverKode: h.id as string };
}

async function notifs(token: string, type: string) {
  return (await api("GET", `/api/notifications?type=${type}&limit=100`, { token })).body.data.items as {
    title: string;
    text: string;
    unread: boolean;
    link: { route: string; refId: string } | null;
  }[];
}

// ---------------------------------------------------------------------------
describe("alur penuh: klaim → approve → chat → jadwal → QR → scan → terkunci → rating", () => {
  let found: { kode: string; secret: string };
  let lostKode: string;
  let claimKode: string;
  let convId: string;
  let handoverKode: string;
  let proofUrl: string;
  let qr1: string;
  let qr2: string;

  it("pengklaim mengajukan klaim (+ foto bukti): 201, tanpa referenceCiriKhusus; laporan → proses_verifikasi", async () => {
    found = await newFound(dimas.token);
    lostKode = await newLost(maysha.token);
    const proof = await uploadFile(maysha.token, { purpose: "claim_proof" });
    const res = await api("POST", `/api/reports/${found.kode}/claims`, {
      token: maysha.token,
      json: claimBody({ lostReportId: lostKode, proofUploadIds: [proof.body.data.id] }),
    });
    expect(res.status).toBe(201);
    const c = res.body.data;
    claimKode = c.id;
    expect(c).toMatchObject({ status: "menunggu_verifikasi", verifier: "penemu", disputed: false, onHold: false, canReview: false, canCancel: true });
    expect(c.claimant.name).toBe("Maysha Putri");
    expect(c.proofText).toBeTruthy();
    expect(c.proofImages).toHaveLength(1);
    proofUrl = c.proofImages[0];
    expect(c).not.toHaveProperty("referenceCiriKhusus");
    expect(JSON.stringify(res.body)).not.toContain(found.secret);
    expect(c.lostReport.id).toBe(lostKode);
    expect(await statusOf(found.kode)).toBe("proses_verifikasi");
    expect(await statusOf(lostKode)).toBe("proses_verifikasi");

    const rep = (await api("GET", `/api/reports/${found.kode}`, { token: maysha.token })).body.data;
    expect(rep.canClaim).toBe(false);
    expect(rep.myClaim).toMatchObject({ id: claimKode, status: "menunggu_verifikasi" });
  });

  it("validasi klaim: duplikat 409, klaim laporan sendiri 403, admin 403, bukti pendek 422, foto bukan milik sendiri 422", async () => {
    expect((await api("POST", `/api/reports/${found.kode}/claims`, { token: maysha.token, json: claimBody() })).status).toBe(409);
    expect((await api("POST", `/api/reports/${found.kode}/claims`, { token: dimas.token, json: claimBody() })).status).toBe(403);
    expect((await api("POST", `/api/reports/${found.kode}/claims`, { token: admin.token, json: claimBody() })).status).toBe(403);
    expect((await api("POST", `/api/reports/${found.kode}/claims`, { token: rani.token, json: claimBody({ proofText: "pendek" }) })).status).toBe(422);
    const othersProof = await uploadFile(maysha.token, { purpose: "claim_proof" });
    expect(
      (await api("POST", `/api/reports/${found.kode}/claims`, { token: rani.token, json: claimBody({ proofUploadIds: [othersProof.body.data.id] }) })).status,
    ).toBe(422);
    expect((await api("POST", "/api/reports/TMU-2490/claims", { token: rani.token, json: claimBody() })).status).toBe(404); // belum publik
  });

  it("penemu (verifikator) menerima notifikasi & melihat referenceCiriKhusus + bukti; nama pengklaim disamarkan", async () => {
    const n = await notifs(dimas.token, "claim");
    expect(n.some((x) => x.link?.route === "claim-review" && x.link.refId === claimKode)).toBe(true);
    const res = await api("GET", `/api/claims/${claimKode}`, { token: dimas.token });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ referenceCiriKhusus: found.secret, canReview: true, ciriAnswer: "Ada stiker kecil di sisi belakang" });
    expect(res.body.data.claimant.name).toBe("Maysha P.");
    // Foto bukti (private): penemu boleh, pihak lain 404.
    const path = new URL(proofUrl).pathname;
    expect((await rawGet(path, dimas.token)).status).toBe(200);
    expect((await rawGet(path, rani.token)).status).toBe(404);
    // Pihak ketiga tidak bisa membuka klaim.
    expect((await api("GET", `/api/claims/${claimKode}`, { token: rani.token })).status).toBe(404);
  });

  it("penemu menyetujui → chat dibuat (pesan pembuka + panduan aman), laporan menunggu_pertemuan, notifikasi ke pengklaim", async () => {
    expect((await api("POST", `/api/claims/${claimKode}/approve`, { token: maysha.token, json: {} })).status).toBe(403);
    const res = await api("POST", `/api/claims/${claimKode}/approve`, { token: dimas.token, json: { note: "Ciri cocok." } });
    expect(res.status).toBe(200);
    expect(res.body.data.claim).toMatchObject({ status: "disetujui", statusLabel: "Disetujui" });
    convId = res.body.data.claim.conversationId;
    expect(res.body.data.conversation).toMatchObject({ id: convId, myRole: "holder", name: "Maysha Putri", transactionStatus: "Aktif", locked: false });
    expect(await statusOf(found.kode)).toBe("menunggu_pertemuan");
    expect(await statusOf(lostKode)).toBe("menunggu_pertemuan");
    const n = await notifs(maysha.token, "claim");
    expect(n.some((x) => x.title === "Klaim disetujui" && x.link?.refId === convId)).toBe(true);

    const msgs = (await api("GET", `/api/conversations/${convId}/messages`, { token: maysha.token })).body.data;
    expect(msgs.items.map((m: { kind: string }) => m.kind)).toEqual(["system", "system"]);
    expect(msgs.items[1].text).toMatch(/Panduan aman/);
    expect(msgs.items.every((m: { mine: boolean }) => !m.mine)).toBe(true);

    // Setelah disetujui: penemu melihat nama lengkap; pengklaim TETAP tidak menerima referenceCiriKhusus.
    expect((await api("GET", `/api/claims/${claimKode}`, { token: dimas.token })).body.data.claimant.name).toBe("Maysha Putri");
    const mine = await api("GET", `/api/claims/${claimKode}`, { token: maysha.token });
    expect(mine.body.data).not.toHaveProperty("referenceCiriKhusus");
    const list = await api("GET", "/api/me/claims?role=claimant&limit=100", { token: maysha.token });
    expect(JSON.stringify(list.body)).not.toContain(found.secret);
    expect(JSON.stringify(list.body)).not.toContain("referenceCiriKhusus");
  });

  it("chat: kirim, unread, satu notifikasi per percakapan (diperbarui), polling after, paging before, read", async () => {
    const before = (await notifs(dimas.token, "chat")).filter((n) => n.link?.refId === convId);
    expect(before).toHaveLength(0);
    for (const text of ["Halo, kapan bisa ketemu?", "Saya di kampus sampai sore.", "Pesan ketiga"]) {
      const r = await api("POST", `/api/conversations/${convId}/messages`, { token: maysha.token, json: { text } });
      expect(r.status).toBe(201);
      expect(r.body.data).toMatchObject({ mine: true, kind: "text", text });
    }
    const chatN = (await notifs(dimas.token, "chat")).filter((n) => n.link?.refId === convId);
    expect(chatN).toHaveLength(1);
    expect(chatN[0]).toMatchObject({ unread: true, text: "Pesan ketiga", title: "Pesan dari Maysha" });

    const list = (await api("GET", "/api/conversations", { token: dimas.token })).body.data;
    const conv = list.find((c: { id: string }) => c.id === convId);
    expect(conv).toMatchObject({ unread: 5, preview: "Pesan ketiga", myRole: "holder", itemId: found.kode, claimId: claimKode });
    expect(list[0].id).toBe(convId); // urut pesan terbaru

    const all = (await api("GET", `/api/conversations/${convId}/messages`, { token: dimas.token })).body.data.items;
    const firstUserMsg = all[2].id;
    const polled = (await api("GET", `/api/conversations/${convId}/messages?after=${firstUserMsg}`, { token: dimas.token })).body.data;
    expect(polled.items.map((m: { text: string }) => m.text)).toEqual(["Saya di kampus sampai sore.", "Pesan ketiga"]);
    expect(polled.hasMore).toBe(false);
    const older = (await api("GET", `/api/conversations/${convId}/messages?before=${firstUserMsg}&limit=1`, { token: dimas.token })).body.data;
    expect(older.items).toHaveLength(1);
    expect(older.hasMore).toBe(true);
    expect((await api("GET", `/api/conversations/${convId}/messages?before=1&after=1`, { token: dimas.token })).status).toBe(422);

    const lastId = all[all.length - 1].id;
    expect((await api("POST", `/api/conversations/${convId}/read`, { token: dimas.token, json: { lastMessageId: lastId } })).status).toBe(204);
    expect((await convOf(dimas.token, convId)).unread).toBe(0);
    expect((await notifs(dimas.token, "chat")).filter((n) => n.link?.refId === convId && n.unread)).toHaveLength(0);

    // Bukan peserta → 403; pesan kosong → 422.
    expect((await api("GET", `/api/conversations/${convId}`, { token: rani.token })).status).toBe(403);
    expect((await api("POST", `/api/conversations/${convId}/messages`, { token: rani.token, json: { text: "x" } })).status).toBe(403);
    expect((await api("POST", `/api/conversations/${convId}/messages`, { token: maysha.token, json: { text: "  " } })).status).toBe(422);
  });

  it("lampiran chat private: peserta & admin bisa membuka, non-peserta 404", async () => {
    const up = await uploadFile(maysha.token, { purpose: "chat" });
    expect(up.body.data.visibility).toBe("private");
    const r = await api("POST", `/api/conversations/${convId}/messages`, { token: maysha.token, json: { attachmentUploadId: up.body.data.id } });
    expect(r.status).toBe(201);
    expect(r.body.data.kind).toBe("image");
    const path = new URL(r.body.data.attachmentUrl).pathname;
    expect((await rawGet(path, dimas.token)).status).toBe(200);
    expect((await rawGet(path, admin.token)).status).toBe(200);
    expect((await rawGet(path, rani.token)).status).toBe(404);
    expect((await rawGet(path)).status).toBe(404);
    // Lampiran milik orang lain / purpose salah → 422.
    const report = await uploadFile(maysha.token, { purpose: "report" });
    expect((await api("POST", `/api/conversations/${convId}/messages`, { token: maysha.token, json: { attachmentUploadId: report.body.data.id } })).status).toBe(422);
  });

  it("usulan jadwal → pengusul tidak bisa accept (403) → pihak lain accept → terjadwal", async () => {
    expect(
      (await api("POST", `/api/conversations/${convId}/handovers`, { token: maysha.token, json: schedule({ scheduledDate: wibDate(-1) }) })).status,
    ).toBe(422);
    expect(
      (await api("POST", `/api/conversations/${convId}/handovers`, { token: maysha.token, json: schedule({ meetingLocationId: ids.location("FST UNAIR") }) })).status,
    ).toBe(422);
    const res = await api("POST", `/api/conversations/${convId}/handovers`, { token: maysha.token, json: schedule({ note: "Jaket biru" }) });
    expect(res.status).toBe(201);
    handoverKode = res.body.data.id;
    expect(res.body.data).toMatchObject({ status: "menunggu_konfirmasi", myRole: "owner", proposedByMe: true, canAccept: false, location: "Pos Satpam Kampus B", timeLabel: "10.00 WIB" });
    expect((await convOf(maysha.token, convId)).transactionStatus).toBe("Menunggu Jadwal");
    expect((await api("POST", `/api/conversations/${convId}/handovers`, { token: dimas.token, json: schedule() })).status).toBe(409);
    expect((await notifs(dimas.token, "appointment")).some((n) => n.link?.refId === handoverKode)).toBe(true);

    expect((await api("POST", `/api/handovers/${handoverKode}/accept`, { token: maysha.token })).status).toBe(403);
    const acc = await api("POST", `/api/handovers/${handoverKode}/accept`, { token: dimas.token });
    expect(acc.status).toBe(200);
    expect(acc.body.data).toMatchObject({ status: "terjadwal", myRole: "holder", canScan: true, canShowQr: false });
    expect(await statusOf(found.kode)).toBe("terjadwal");
    expect(await statusOf(lostKode)).toBe("terjadwal");
    expect((await convOf(maysha.token, convId)).transactionStatus).toBe("Terjadwal");
    expect((await notifs(maysha.token, "appointment")).some((n) => n.title === "Jadwal disetujui")).toBe(true);
  });

  it("QR: hanya pemilik; dirotasi tiap dibuka; QR lama → invalid; pemindai lain → 403; transaksi lain → wrong_transaction", async () => {
    expect((await api("GET", `/api/handovers/${handoverKode}/qr`, { token: dimas.token })).status).toBe(403);
    expect((await api("GET", `/api/handovers/${handoverKode}/qr`, { token: rani.token })).status).toBe(404);
    const a = await api("GET", `/api/handovers/${handoverKode}/qr`, { token: maysha.token });
    expect(a.status).toBe(200);
    qr1 = a.body.data.qrPayload;
    expect(qr1).toMatch(new RegExp(`^temuunair:v1:${handoverKode}:[A-Za-z0-9_-]{32}$`));
    const ttl = Date.parse(a.body.data.expiresAt) - Date.now();
    expect(ttl).toBeGreaterThan(29 * 60_000);
    expect(ttl).toBeLessThanOrEqual(30 * 60_000);
    qr2 = (await api("GET", `/api/handovers/${handoverKode}/qr`, { token: maysha.token })).body.data.qrPayload;
    expect(qr2).not.toBe(qr1);

    // Token mentah tidak pernah disimpan — hanya hash.
    const stored = await testDb(async (c) => (await c.query("SELECT qr_token_hash FROM handovers WHERE kode = $1", [handoverKode])).rows[0]);
    expect(stored.qr_token_hash).toMatch(/^[a-f0-9]{64}$/);
    expect(stored.qr_token_hash).not.toBe(qr2.split(":")[3]);

    const old = await api("POST", "/api/handovers/scan", { token: dimas.token, json: { qrPayload: qr1 } });
    expect(old.status).toBe(422);
    expect(old.body).toEqual({ error: "QR tidak valid", details: { reason: "invalid" } });
    expect((await api("POST", "/api/handovers/scan", { token: rani.token, json: { qrPayload: qr2 } })).status).toBe(403);
    expect((await api("POST", "/api/handovers/scan", { token: maysha.token, json: { qrPayload: qr2 } })).status).toBe(403); // pemilik tidak memindai QR sendiri
    const wrong = await api("POST", "/api/handovers/scan", { token: dimas.token, json: { qrPayload: qr2, handoverId: "TRX-UNAIR-90241" } });
    expect(wrong.body.details?.reason).toBe("wrong_transaction");
    expect((await api("POST", "/api/handovers/scan", { token: dimas.token, json: { qrPayload: "bukan-qr" } })).body.details?.reason).toBe("invalid");
  });

  it("scan sukses → semua selesai, HANYA percakapan ini terkunci (pesan sistem waktu & lokasi), pindai ulang → used", async () => {
    const res = await api("POST", "/api/handovers/scan", { token: dimas.token, json: { qrPayload: qr2, handoverId: handoverKode } });
    expect(res.status).toBe(200);
    expect(res.body.data.conversationLocked).toBe(true);
    expect(res.body.data.handover).toMatchObject({ status: "selesai", method: "qr" });
    expect(res.body.data.handover.completedAt).toBeTruthy();
    expect(await statusOf(found.kode)).toBe("selesai");
    expect(await statusOf(lostKode)).toBe("selesai");
    expect((await api("GET", `/api/claims/${claimKode}`, { token: maysha.token })).body.data.status).toBe("selesai");

    const conv = await convOf(maysha.token, convId);
    expect(conv).toMatchObject({ transactionStatus: "Selesai", locked: true });
    const send = await api("POST", `/api/conversations/${convId}/messages`, { token: maysha.token, json: { text: "Terima kasih!" } });
    expect(send.status).toBe(409);
    expect(send.body.error).toBe("Percakapan telah dikunci karena serah terima selesai.");
    const msgs = (await api("GET", `/api/conversations/${convId}/messages`, { token: maysha.token })).body.data.items;
    const last = msgs[msgs.length - 1];
    expect(last.kind).toBe("system");
    expect(last.text).toMatch(/Serah terima berhasil diverifikasi pada .* WIB di Pos Satpam Kampus B/);

    // Percakapan lain (seed KLM-0001 & KLM-0003, laporan lain) tetap aktif & bisa menerima pesan.
    const others = (await api("GET", "/api/conversations", { token: maysha.token })).body.data.filter(
      (c: { id: string; claimId: string }) => c.id !== convId && ["KLM-0001", "KLM-0003"].includes(c.claimId),
    );
    expect(others).toHaveLength(2);
    expect(others.every((c: { locked: boolean }) => !c.locked)).toBe(true);
    expect((await api("POST", `/api/conversations/${others[0].id}/messages`, { token: maysha.token, json: { text: "Masih aktif?" } })).status).toBe(201);

    const again = await api("POST", "/api/handovers/scan", { token: dimas.token, json: { qrPayload: qr2 } });
    expect(again.status).toBe(422);
    expect(again.body.details.reason).toBe("used");
    expect((await notifs(maysha.token, "handover")).some((n) => n.title === "Serah terima selesai")).toBe(true);
  });

  it("rating hanya pemilik, sekali", async () => {
    expect((await api("POST", `/api/handovers/${handoverKode}/rating`, { token: dimas.token, json: { rating: 5 } })).status).toBe(403);
    expect((await api("POST", `/api/handovers/${handoverKode}/rating`, { token: maysha.token, json: { rating: 6 } })).status).toBe(422);
    const r = await api("POST", `/api/handovers/${handoverKode}/rating`, { token: maysha.token, json: { rating: 5, comment: "Cepat" } });
    expect(r.status).toBe(200);
    expect(r.body.data.rating).toBe(5);
    expect((await api("POST", `/api/handovers/${handoverKode}/rating`, { token: maysha.token, json: { rating: 4 } })).status).toBe(409);
    const mine = (await api("GET", "/api/me/handovers?status=selesai", { token: maysha.token })).body.data.items;
    expect(mine.map((h: { id: string }) => h.id)).toContain(handoverKode);
  });
});

describe("klaim ganda → sengketa → admin memutuskan; batal setelah approve; klaim tertahan ditolak otomatis", () => {
  it("alur sengketa lengkap", async () => {
    const found = await newFound(satria.token, { name: unique("Jam tangan Casio"), colorCode: "silver", categoryId: ids.category("Aksesori") });
    const cRani = await claim(rani.token, found.kode);
    expect(cRani.disputed).toBe(false);
    const cMaysha = await claim(maysha.token, found.kode);
    const cDimas = await claim(dimas.token, found.kode);
    expect(cDimas).toMatchObject({ disputed: true, verifier: "admin" });
    const raniView = (await api("GET", `/api/claims/${cRani.id}`, { token: rani.token })).body.data;
    expect(raniView).toMatchObject({ disputed: true, verifier: "admin" });
    // Penemu kehilangan hak memutuskan & tidak lagi melihat bukti/kunci pembanding saat sengketa.
    const satriaView = (await api("GET", `/api/claims/${cRani.id}`, { token: satria.token })).body.data;
    expect(satriaView.canReview).toBe(false);
    expect(satriaView).not.toHaveProperty("referenceCiriKhusus");
    expect(satriaView).not.toHaveProperty("proofText");
    const denied = await api("POST", `/api/claims/${cRani.id}/approve`, { token: satria.token, json: {} });
    expect(denied.status).toBe(403);
    expect((await notifs(satria.token, "claim")).some((n) => n.title === "Klaim ganda untuk barang temuanmu")).toBe(true);
    expect((await notifs(admin.token, "claim")).some((n) => n.title === "Klaim ganda perlu diputuskan")).toBe(true);

    // Antrian admin.
    const queue = (await api("GET", `/api/admin/claims?reportId=${found.kode}&verifier=admin`, { token: admin.token })).body.data;
    expect(queue.total).toBe(3);
    expect(queue.items[0]).toHaveProperty("referenceCiriKhusus", found.secret);

    const appr = await api("POST", `/api/claims/${cRani.id}/approve`, { token: admin.token, json: {} });
    expect(appr.status).toBe(200);
    const raniConv = appr.body.data.claim.conversationId;
    expect((await api("GET", `/api/claims/${cMaysha.id}`, { token: maysha.token })).body.data.onHold).toBe(true);
    expect((await notifs(maysha.token, "claim")).some((n) => n.title === "Klaim ditahan")).toBe(true);
    // Klaim baru selama ada yang disetujui → 409.
    const blocked = await api("POST", `/api/reports/${found.kode}/claims`, { token: rani.token, json: claimBody() });
    expect(blocked.status).toBe(409);

    // Pengklaim yang disetujui membatalkan → chat ditutup, klaim tertahan kembali ke antrian.
    const cancel = await api("POST", `/api/claims/${cRani.id}/cancel`, { token: rani.token });
    expect(cancel.status).toBe(200);
    expect(cancel.body.data.status).toBe("dibatalkan");
    const closed = await convOf(rani.token, raniConv);
    expect(closed).toMatchObject({ transactionStatus: "Ditutup", locked: true });
    const send = await api("POST", `/api/conversations/${raniConv}/messages`, { token: rani.token, json: { text: "x" } });
    expect(send.status).toBe(409);
    expect(send.body.error).toBe("Percakapan telah dikunci karena klaim dibatalkan.");
    expect((await api("GET", `/api/conversations/${raniConv}/messages`, { token: rani.token })).status).toBe(200);
    expect((await api("GET", `/api/claims/${cMaysha.id}`, { token: maysha.token })).body.data.onHold).toBe(false);
    expect(await statusOf(found.kode)).toBe("proses_verifikasi");
    expect((await notifs(maysha.token, "claim")).some((n) => n.title === "Klaim kembali diproses")).toBe(true);

    // Masih 2 klaim terbuka → tetap sengketa → admin menyetujui Maysha.
    expect((await api("POST", `/api/claims/${cMaysha.id}/approve`, { token: satria.token, json: {} })).status).toBe(403);
    const appr2 = await api("POST", `/api/claims/${cMaysha.id}/approve`, { token: admin.token, json: {} });
    expect(appr2.status).toBe(200);
    const convB = appr2.body.data.claim.conversationId;
    expect((await convOf(maysha.token, convB)).name).toBe("Satria Wibowo"); // lawan bicara tetap penemu

    // Jadwal: penemu menolak dan mengusulkan waktu lain → pengklaim menerima.
    const h1 = (await api("POST", `/api/conversations/${convB}/handovers`, { token: maysha.token, json: schedule() })).body.data;
    const rej = await api("POST", `/api/handovers/${h1.id}/reject`, {
      token: satria.token,
      json: { reason: "Ada kelas", proposeNew: schedule({ scheduledTime: "13:00", meetingLocationId: lobbyPerpus }) },
    });
    expect(rej.status).toBe(200);
    expect(rej.body.data).toMatchObject({ status: "menunggu_konfirmasi", proposedByMe: true, location: "Lobby Perpustakaan" });
    expect((await api("GET", `/api/handovers/${h1.id}`, { token: maysha.token })).body.data.status).toBe("dibatalkan");
    const h2 = rej.body.data.id;
    expect((await api("POST", `/api/handovers/${h2}/accept`, { token: maysha.token })).status).toBe(200);

    const qr = (await api("GET", `/api/handovers/${h2}/qr`, { token: maysha.token })).body.data.qrPayload;
    expect((await api("POST", "/api/handovers/scan", { token: satria.token, json: { qrPayload: qr } })).status).toBe(200);

    // Klaim yang masih tertahan (Dimas) ditolak otomatis + notifikasi.
    const dimasClaim = (await api("GET", `/api/claims/${cDimas.id}`, { token: dimas.token })).body.data;
    expect(dimasClaim).toMatchObject({ status: "ditolak", reviewNote: "Barang telah diserahkan kepada pemilik terverifikasi." });
    expect((await notifs(dimas.token, "claim")).some((n) => n.title === "Klaim ditolak otomatis")).toBe(true);

    // Percakapan lain untuk laporan yang SAMA tidak diubah oleh penguncian transaksi ini.
    expect(await convOf(rani.token, raniConv)).toMatchObject({ transactionStatusCode: "ditutup" });
    expect(await convOf(maysha.token, convB)).toMatchObject({ transactionStatusCode: "selesai", locked: true });
  });

  it("penolakan klaim: wajib catatan; sisa satu klaim → sengketa berakhir, verifikator kembali ke penemu", async () => {
    const found = await newFound(dimas.token);
    const a = await claim(maysha.token, found.kode);
    const b = await claim(rani.token, found.kode);
    expect((await api("POST", `/api/claims/${a.id}/reject`, { token: admin.token, json: {} })).status).toBe(422);
    const res = await api("POST", `/api/claims/${a.id}/reject`, { token: admin.token, json: { note: "Jawaban ciri tidak cocok." } });
    expect(res.status).toBe(200);
    expect(res.body.data.status).toBe("ditolak");
    const bView = (await api("GET", `/api/claims/${b.id}`, { token: dimas.token })).body.data;
    expect(bView).toMatchObject({ disputed: false, verifier: "penemu", canReview: true, referenceCiriKhusus: found.secret });
    expect((await notifs(maysha.token, "claim")).some((n) => n.title === "Klaim ditolak")).toBe(true);
    // Admin tidak memutuskan klaim biasa milik penemu.
    const adminTry = await api("POST", `/api/claims/${b.id}/approve`, { token: admin.token, json: {} });
    expect(adminTry.status).toBe(403);
    expect(adminTry.body.error).toBe("Klaim ini diverifikasi oleh penemu.");
  });
});

describe("konkurensi", () => {
  it("dua approve bersamaan (klaim berbeda, satu laporan) → hanya satu sukses", async () => {
    const found = await newFound(dimas.token);
    const a = await claim(maysha.token, found.kode);
    const b = await claim(rani.token, found.kode); // sengketa → admin
    const results = await Promise.all([
      api("POST", `/api/claims/${a.id}/approve`, { token: admin.token, json: {} }),
      api("POST", `/api/claims/${b.id}/approve`, { token: superAdmin.token, json: {} }),
    ]);
    const statuses = results.map((r) => r.status).sort();
    expect(statuses).toEqual([200, 409]);
    const approved = await testDb(async (c) =>
      (await c.query("SELECT count(*)::int AS n FROM claims cl JOIN reports r ON r.id = cl.found_report_id WHERE r.kode = $1 AND cl.status = 'disetujui'", [found.kode])).rows[0].n,
    );
    expect(approved).toBe(1);
    const convs = await testDb(async (c) =>
      (await c.query("SELECT count(*)::int AS n FROM conversations cv JOIN reports r ON r.id = cv.report_id WHERE r.kode = $1", [found.kode])).rows[0].n,
    );
    expect(convs).toBe(1);
  });

  it("approve klaim yang sama dua kali bersamaan → satu 200, satu 409", async () => {
    const found = await newFound(dimas.token);
    const a = await claim(maysha.token, found.kode);
    const results = await Promise.all([
      api("POST", `/api/claims/${a.id}/approve`, { token: dimas.token, json: {} }),
      api("POST", `/api/claims/${a.id}/approve`, { token: dimas.token, json: {} }),
    ]);
    expect(results.map((r) => r.status).sort()).toEqual([200, 409]);
  });

  it("dua scan bersamaan dengan QR yang sama → satu sukses, satu 422 used", async () => {
    const t = await scheduledTransaction(maysha, dimas);
    const qr = (await api("GET", `/api/handovers/${t.handoverKode}/qr`, { token: maysha.token })).body.data.qrPayload;
    const results = await Promise.all([
      api("POST", "/api/handovers/scan", { token: dimas.token, json: { qrPayload: qr } }),
      api("POST", "/api/handovers/scan", { token: dimas.token, json: { qrPayload: qr } }),
    ]);
    const sorted = [...results].sort((x, y) => x.status - y.status);
    expect(sorted.map((r) => r.status)).toEqual([200, 422]);
    expect(sorted[1]!.body.details.reason).toBe("used");
    const done = await testDb(async (c) =>
      (await c.query("SELECT count(*)::int AS n FROM messages WHERE conversation_id = $1 AND body LIKE 'Serah terima berhasil%'", [t.convId])).rows[0].n,
    );
    expect(done).toBe(1);
  });
});

describe("kedaluwarsa", () => {
  it("QR lewat 30 menit → 422 expired", async () => {
    const t = await scheduledTransaction(rani, dimas);
    const qr = (await api("GET", `/api/handovers/${t.handoverKode}/qr`, { token: rani.token })).body.data.qrPayload;
    await testDb((c) => c.query("UPDATE handovers SET qr_expires_at = now() - interval '1 minute' WHERE kode = $1", [t.handoverKode]));
    const res = await api("POST", "/api/handovers/scan", { token: dimas.token, json: { qrPayload: qr } });
    expect(res.status).toBe(422);
    expect(res.body.details.reason).toBe("expired");
    // QR baru setelah dibuka ulang tetap bisa dipakai.
    const fresh = (await api("GET", `/api/handovers/${t.handoverKode}/qr`, { token: rani.token })).body.data.qrPayload;
    expect((await api("POST", "/api/handovers/scan", { token: dimas.token, json: { qrPayload: fresh } })).status).toBe(200);
  });

  it("serah terima terjadwal lewat jadwal + 24 jam tanpa scan → kedaluwarsa (lazy) & status kembali", async () => {
    const t = await scheduledTransaction(satria, dimas);
    const qr = (await api("GET", `/api/handovers/${t.handoverKode}/qr`, { token: satria.token })).body.data.qrPayload;
    await testDb((c) => c.query("UPDATE handovers SET scheduled_at = now() - interval '25 hours' WHERE kode = $1", [t.handoverKode]));
    const h = (await api("GET", `/api/handovers/${t.handoverKode}`, { token: satria.token })).body.data;
    expect(h).toMatchObject({ status: "kedaluwarsa", statusLabel: "Kedaluwarsa" });
    expect((await convOf(satria.token, t.convId)).transactionStatusCode).toBe("aktif");
    expect(await statusOf(t.found.kode)).toBe("menunggu_pertemuan");
    const scan = await api("POST", "/api/handovers/scan", { token: dimas.token, json: { qrPayload: qr } });
    expect(scan.status).toBe(422);
    expect(["expired", "invalid"]).toContain(scan.body.details.reason);
    // Bisa mengajukan jadwal baru.
    expect((await api("POST", `/api/conversations/${t.convId}/handovers`, { token: satria.token, json: schedule() })).status).toBe(201);
  });
});

describe("barang titipan admin & pengambilan manual", () => {
  it("klaim barang titipan diverifikasi admin wilayah; retrieval manual menyelesaikan transaksi", async () => {
    // TMU-2466: titipan, inventory INV-079 di Kantor L&F Kampus B (wilayah admin demo).
    const c = await claim(maysha.token, "TMU-2466");
    expect(c.verifier).toBe("admin");
    expect((await notifs(admin.token, "claim")).some((n) => n.link?.refId === c.id)).toBe(true);
    const appr = await api("POST", `/api/claims/${c.id}/approve`, { token: admin.token, json: {} });
    expect(appr.status).toBe(200);
    const conv = await convOf(maysha.token, appr.body.data.claim.conversationId);
    expect(conv).toMatchObject({ name: "Putri Rahmawati", affiliation: "Petugas Lost & Found" });

    const base = { claimId: c.id, receiverNimNip: DEMO_ACCOUNTS.maysha.nimNip, identityVerified: true, ownershipVerified: true, note: "KTM dicek di loket." };
    expect((await api("POST", "/api/admin/inventory/INV-079/retrieval", { token: maysha.token, json: base })).status).toBe(403);
    expect((await api("POST", "/api/admin/inventory/INV-079/retrieval", { token: admin.token, json: { ...base, receiverNimNip: DEMO_ACCOUNTS.rani.nimNip } })).status).toBe(422);
    expect((await api("POST", "/api/admin/inventory/INV-079/retrieval", { token: admin.token, json: { ...base, identityVerified: false } })).status).toBe(422);
    expect((await api("POST", "/api/admin/inventory/INV-079/retrieval", { token: admin.token, json: { ...base, note: "x" } })).status).toBe(422);
    expect((await api("POST", "/api/admin/inventory/INV-082/retrieval", { token: admin.token, json: base })).status).toBe(422); // klaim bukan untuk barang ini

    const res = await api("POST", "/api/admin/inventory/INV-079/retrieval", { token: admin.token, json: base });
    expect(res.status).toBe(201);
    expect(res.body.data.handover).toMatchObject({ status: "selesai", method: "admin_manual" });
    expect(res.body.data.inventory).toMatchObject({ id: "INV-079", status: "sudah_diambil", statusLabel: "Sudah Diambil" });
    expect(await statusOf("TMU-2466")).toBe("selesai");
    expect((await convOf(maysha.token, appr.body.data.claim.conversationId)).locked).toBe(true);
    expect((await api("POST", "/api/admin/inventory/INV-079/retrieval", { token: admin.token, json: base })).status).toBe(409);
  });
});
