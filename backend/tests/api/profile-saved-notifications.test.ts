import { beforeAll, describe, expect, it } from "vitest";
import { api, DEMO_ACCOUNTS, login } from "./helpers";

type Session = Awaited<ReturnType<typeof login>>;
let maysha: Session;
let rani: Session;
let dimas: Session;

beforeAll(async () => {
  [maysha, rani, dimas] = await Promise.all([
    login(DEMO_ACCOUNTS.maysha),
    login(DEMO_ACCOUNTS.rani),
    login(DEMO_ACCOUNTS.dimas),
  ]);
});

describe("GET /api/meta", () => {
  it("kategori, warna, lokasi berhierarki, titik temu, label status, ambang matching", async () => {
    const res = await api("GET", "/api/meta", { token: maysha.token });
    expect(res.status).toBe(200);
    const m = res.body.data;
    expect(m.categories.map((c: { name: string }) => c.name)).toEqual(
      expect.arrayContaining(["Elektronik", "Dokumen", "Aksesori", "Botol minum", "Tas", "Dompet", "Kunci", "Lainnya"]),
    );
    expect(m.categories.at(-1).name).toBe("Lainnya");
    expect(m.colors).toHaveLength(14);
    expect(m.colors).toContainEqual({ code: "abu_abu", label: "Abu-abu" });
    expect(m.locations.find((l: { name: string }) => l.name === "FST UNAIR").path).toBe("Kampus C › FST UNAIR");
    expect(m.meetingPoints.map((l: { name: string }) => l.name)).toEqual(
      expect.arrayContaining(["Pos Satpam Kampus B", "Lobby Perpustakaan", "Kantor Lost & Found Kampus B"]),
    );
    expect(m.conditions).toContainEqual({ code: "rusak_ringan", label: "Rusak ringan" });
    expect(m.statusLabels.report.tersimpan_lnf).toBe("Tersimpan di Lost & Found");
    expect(m.statusLabels.handover.menunggu_konfirmasi).toBe("Menunggu Konfirmasi");
    expect(m.matchMinScore).toBe(75);
    expect(m.suggestedKeywords).not.toContain("Lainnya");
  });

  it("tanpa token → 401", async () => {
    expect((await api("GET", "/api/meta")).status).toBe(401);
  });
});

describe("GET /api/me/summary & PATCH /api/me/settings", () => {
  it("ringkasan konsisten dengan data klaim, percakapan, dan laporan (tidak bergantung urutan file uji)", async () => {
    const res = await api("GET", "/api/me/summary", { token: maysha.token });
    expect(res.status).toBe(200);
    const s = res.body.data;
    const claims = (await api("GET", "/api/me/claims?role=claimant&limit=100", { token: maysha.token })).body.data.items;
    const convs = (await api("GET", "/api/conversations", { token: maysha.token })).body.data;
    const reports = (await api("GET", "/api/me/reports?limit=100", { token: maysha.token })).body.data;
    expect(s.openClaims).toBe(claims.filter((c: { status: string }) => ["menunggu_verifikasi", "disetujui"].includes(c.status)).length);
    expect(s.openClaims).toBeGreaterThanOrEqual(2); // minimal KLM-0001 & KLM-0003 dari seed
    expect(s.activeConversations).toBe(convs.filter((c: { locked: boolean }) => !c.locked).length);
    expect(s.totalReports).toBe(reports.total);
    expect(s.totalReports).toBe(s.lostReports + s.foundReports);
    expect(s.completed).toBe(reports.items.filter((r: { status: string }) => r.status === "selesai").length);
  });

  it("preferensi notifikasi digabung, field asing → 422", async () => {
    const res = await api("PATCH", "/api/me/settings", { token: dimas.token, json: { notificationPrefs: { chat: false } } });
    expect(res.status).toBe(200);
    expect(res.body.data.notificationPrefs).toEqual({ match: true, chat: false, handoverReminder: true });
    expect(
      (await api("PATCH", "/api/me/settings", { token: dimas.token, json: { notificationPrefs: { sms: true } } })).status,
    ).toBe(422);
    expect((await api("PATCH", "/api/me/settings", { token: dimas.token, json: { notificationPrefs: { chat: "ya" } } })).status).toBe(422);
  });
});

describe("simpanan /api/me/saved", () => {
  it("PUT & DELETE idempoten; daftar tanpa duplikat; isSaved ikut berubah", async () => {
    for (let i = 0; i < 2; i++) {
      const res = await api("PUT", "/api/me/saved/TMU-2481", { token: rani.token });
      expect(res.status).toBe(200);
      expect(res.body.data).toEqual({ saved: true });
    }
    const list = (await api("GET", "/api/me/saved", { token: rani.token })).body.data;
    expect(list.items.filter((r: { id: string }) => r.id === "TMU-2481")).toHaveLength(1);
    expect((await api("GET", "/api/reports/TMU-2481", { token: rani.token })).body.data.isSaved).toBe(true);

    for (let i = 0; i < 2; i++) {
      const res = await api("DELETE", "/api/me/saved/TMU-2481", { token: rani.token });
      expect(res.status).toBe(200);
      expect(res.body.data).toEqual({ saved: false });
    }
    const after = (await api("GET", "/api/me/saved", { token: rani.token })).body.data;
    expect(after.items.some((r: { id: string }) => r.id === "TMU-2481")).toBe(false);
  });

  it("menyimpan laporan yang tidak terlihat (menunggu verifikasi milik orang lain) → 404", async () => {
    expect((await api("PUT", "/api/me/saved/TMU-2490", { token: rani.token })).status).toBe(404);
    expect((await api("PUT", "/api/me/saved/TMU-0", { token: rani.token })).status).toBe(404);
  });

  it("simpanan seed Maysha (TMU-2466) muncul", async () => {
    const list = (await api("GET", "/api/me/saved", { token: maysha.token })).body.data;
    expect(list.items.map((r: { id: string }) => r.id)).toContain("TMU-2466");
  });
});

describe("notifikasi", () => {
  it("list (terbaru dulu, bentuk AppNotification), filter type, unread-count, read, read-all", async () => {
    const list = await api("GET", "/api/notifications", { token: maysha.token });
    expect(list.status).toBe(200);
    const items = list.body.data.items;
    expect(items.length).toBeGreaterThanOrEqual(3);
    expect(items[0]).toEqual({
      id: expect.any(Number),
      type: expect.any(String),
      title: expect.any(String),
      text: expect.any(String),
      unread: expect.any(Boolean),
      createdAt: expect.any(String),
      link: expect.anything(),
    });
    const times = items.map((n: { createdAt: string }) => Date.parse(n.createdAt));
    expect([...times].sort((a, b) => b - a)).toEqual(times);

    const chat = (await api("GET", "/api/notifications?type=chat", { token: maysha.token })).body.data.items;
    expect(chat.length).toBeGreaterThan(0);
    expect(chat.every((n: { type: string }) => n.type === "chat")).toBe(true);

    const before = (await api("GET", "/api/notifications/unread-count", { token: maysha.token })).body.data.count;
    expect(before).toBeGreaterThan(0);
    const target = items.find((n: { unread: boolean }) => n.unread);
    const read = await api("POST", `/api/notifications/${target.id}/read`, { token: maysha.token });
    expect(read.status).toBe(200);
    expect(read.body.data.unread).toBe(false);
    expect((await api("GET", "/api/notifications/unread-count", { token: maysha.token })).body.data.count).toBe(before - 1);

    // Notifikasi milik orang lain → 404.
    expect((await api("POST", `/api/notifications/${target.id}/read`, { token: rani.token })).status).toBe(404);
    expect((await api("POST", "/api/notifications/abc/read", { token: rani.token })).status).toBe(404);

    const all = await api("POST", "/api/notifications/read-all", { token: maysha.token });
    expect(all.status).toBe(200);
    expect(all.body.data.updated).toBe(before - 1);
    expect((await api("GET", "/api/notifications/unread-count", { token: maysha.token })).body.data.count).toBe(0);
    expect((await api("GET", "/api/notifications?unread=true", { token: maysha.token })).body.data.total).toBe(0);
  });

  it("membuat laporan memunculkan notifikasi 'Laporan berhasil dikirim'", async () => {
    const meta = (await api("GET", "/api/meta", { token: rani.token })).body.data;
    const before = (await api("GET", "/api/notifications/unread-count", { token: rani.token })).body.data.count;
    const res = await api("POST", "/api/reports", {
      token: rani.token,
      json: {
        type: "lost",
        name: "Jam Tangan Notifikasi",
        categoryId: meta.categories[0].id,
        colorCode: "silver",
        locationId: meta.locations[0].id,
        occurredDate: new Date(Date.now() + 7 * 3600_000).toISOString().slice(0, 10),
        description: "Jam tangan silver.",
      },
    });
    expect(res.status).toBe(201);
    const after = (await api("GET", "/api/notifications?type=report", { token: rani.token })).body.data.items;
    expect(after[0]).toMatchObject({ title: "Laporan berhasil dikirim", unread: true, link: { route: "item", refId: res.body.data.id } });
    expect((await api("GET", "/api/notifications/unread-count", { token: rani.token })).body.data.count).toBe(before + 1);
  });
});
