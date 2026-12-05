import { beforeAll, describe, expect, it } from "vitest";
import { api, craftToken, DEMO_ACCOUNTS, login, testDb } from "./helpers";

const INVALID_LOGIN = "Identitas atau kata sandi tidak sesuai. Coba kembali.";

describe("health", () => {
  it("GET /api/health → 200", async () => {
    const res = await api("GET", "/api/health");
    expect(res.status).toBe(200);
    expect(res.body.data.status).toBe("ok");
  });
});

describe("POST /api/auth/login", () => {
  it("login user sukses → token + profil tanpa data rahasia", async () => {
    const res = await api("POST", "/api/auth/login", { json: DEMO_ACCOUNTS.maysha });
    expect(res.status).toBe(200);
    const { token, expiresAt, user } = res.body.data;
    expect(token).toMatch(/^[\w-]+\.[\w-]+\.[\w-]+$/);
    expect(new Date(expiresAt).getTime()).toBeGreaterThan(Date.now());
    expect(user).toMatchObject({
      nimNip: DEMO_ACCOUNTS.maysha.nimNip,
      name: "Maysha Putri",
      initials: "MP",
      role: "user",
      isSuperAdmin: false,
      status: "aktif",
      statusLabel: "Aktif",
      faculty: "Fakultas Sains dan Teknologi",
      lokasiPenugasan: null,
    });
    expect(JSON.stringify(res.body)).not.toMatch(/password|token_version|passwordHash/i);
  });

  it("remember=true → masa berlaku ~30 hari, default ~12 jam", async () => {
    const short = await login(DEMO_ACCOUNTS.dimas);
    const long = await login(DEMO_ACCOUNTS.dimas, { remember: true });
    const hours = (iso: string) => (new Date(iso).getTime() - Date.now()) / 3_600_000;
    expect(hours(short.expiresAt)).toBeGreaterThan(11);
    expect(hours(short.expiresAt)).toBeLessThanOrEqual(12);
    expect(hours(long.expiresAt)).toBeGreaterThan(24 * 29);
  });

  it("login admin dengan NIP → role admin + lokasi penugasan", async () => {
    const res = await api("POST", "/api/auth/login", { json: { ...DEMO_ACCOUNTS.admin, portal: "admin" } });
    expect(res.status).toBe(200);
    expect(res.body.data.user).toMatchObject({
      role: "admin",
      isSuperAdmin: false,
      lokasiPenugasan: { name: "Kampus B", path: "Kampus B" },
    });
  });

  it("kata sandi salah → 401", async () => {
    const res = await api("POST", "/api/auth/login", {
      json: { nimNip: DEMO_ACCOUNTS.maysha.nimNip, password: "salah-sandi" },
    });
    expect(res.status).toBe(401);
    expect(res.body).toEqual({ error: INVALID_LOGIN });
  });

  it("NIM/NIP tidak terdaftar → 401 dengan pesan yang sama (tidak membocorkan akun)", async () => {
    const res = await api("POST", "/api/auth/login", { json: { nimNip: "999999999999", password: "password123" } });
    expect(res.status).toBe(401);
    expect(res.body).toEqual({ error: INVALID_LOGIN });
  });

  it("akun ditangguhkan → 403", async () => {
    const res = await api("POST", "/api/auth/login", { json: DEMO_ACCOUNTS.suspended });
    expect(res.status).toBe(403);
    expect(res.body.error).toMatch(/ditangguhkan/i);
  });

  it("akun ditangguhkan + sandi salah → tetap 401 (status tidak dibocorkan)", async () => {
    const res = await api("POST", "/api/auth/login", {
      json: { nimNip: DEMO_ACCOUNTS.suspended.nimNip, password: "salah-sandi" },
    });
    expect(res.status).toBe(401);
  });

  it("portal admin dengan akun user → 403 (role tidak pernah dari input UI)", async () => {
    const res = await api("POST", "/api/auth/login", { json: { ...DEMO_ACCOUNTS.maysha, portal: "admin" } });
    expect(res.status).toBe(403);
    expect(res.body.error).toBe("Akun ini tidak terdaftar sebagai admin.");
  });

  it("input tidak valid → 422 dengan details.issues", async () => {
    const res = await api("POST", "/api/auth/login", { json: { nimNip: "123", password: "" } });
    expect(res.status).toBe(422);
    const paths = res.body.details.issues.map((i: { path: string }) => i.path);
    expect(paths).toEqual(expect.arrayContaining(["nimNip", "password"]));
  });

  it("field role di body diabaikan", async () => {
    const res = await api("POST", "/api/auth/login", { json: { ...DEMO_ACCOUNTS.maysha, role: "admin" } });
    expect(res.status).toBe(200);
    expect(res.body.data.user.role).toBe("user");
  });

  it("body bukan JSON → 400", async () => {
    const res = await api("POST", "/api/auth/login", { rawBody: "{nimNip:" });
    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/JSON/);
  });
});

describe("GET /api/auth/me & token", () => {
  let maysha: Awaited<ReturnType<typeof login>>;
  beforeAll(async () => {
    maysha = await login(DEMO_ACCOUNTS.maysha);
  });

  it("token valid → 200 profil", async () => {
    const res = await api("GET", "/api/auth/me", { token: maysha.token });
    expect(res.status).toBe(200);
    expect(res.body.data.nimNip).toBe(DEMO_ACCOUNTS.maysha.nimNip);
  });

  it("tanpa token → 401", async () => {
    const res = await api("GET", "/api/auth/me");
    expect(res.status).toBe(401);
    expect(res.body.error).toBeTruthy();
  });

  it("token rusak → 401", async () => {
    const res = await api("GET", "/api/auth/me", { token: "bukan.token.valid" });
    expect(res.status).toBe(401);
  });

  it("header Authorization bukan Bearer → 401", async () => {
    const res = await api("GET", "/api/auth/me", { headers: { Authorization: `Basic ${maysha.token}` } });
    expect(res.status).toBe(401);
  });

  it("token kedaluwarsa → 401", async () => {
    const expired = await craftToken({ sub: String(maysha.user.id), expSecondsFromNow: -60 });
    const res = await api("GET", "/api/auth/me", { token: expired });
    expect(res.status).toBe(401);
    expect(res.body.error).toMatch(/berakhir/);
  });

  it("tanda tangan dengan rahasia lain → 401", async () => {
    const forged = await craftToken({ sub: String(maysha.user.id), secret: "x".repeat(48) });
    const res = await api("GET", "/api/auth/me", { token: forged });
    expect(res.status).toBe(401);
  });

  it("issuer salah → 401", async () => {
    const wrongIss = await craftToken({ sub: String(maysha.user.id), issuer: "orang-lain" });
    const res = await api("GET", "/api/auth/me", { token: wrongIss });
    expect(res.status).toBe(401);
  });

  it("user tidak ada → 401", async () => {
    const ghost = await craftToken({ sub: "999999" });
    const res = await api("GET", "/api/auth/me", { token: ghost });
    expect(res.status).toBe(401);
  });

  it("token sah milik akun ditangguhkan → 403", async () => {
    // Token ditandatangani benar & token_version terkini, tetapi akunnya ditangguhkan → 403.
    // (token_version dibaca dari DB uji karena file uji lain bisa menaikkannya.)
    const u = await testDb(async (c) =>
      (await c.query("SELECT id, token_version FROM users WHERE nim_nip = $1", [DEMO_ACCOUNTS.suspended.nimNip])).rows[0],
    );
    const res = await api("GET", "/api/auth/me", { token: await craftToken({ sub: String(u.id), tv: u.token_version }) });
    expect(res.status).toBe(403);
  });
});

describe("otorisasi role", () => {
  it("user ke endpoint admin → 403", async () => {
    const { token } = await login(DEMO_ACCOUNTS.maysha);
    const res = await api("GET", "/api/admin/health", { token });
    expect(res.status).toBe(403);
  });

  it("tanpa token ke endpoint admin → 401", async () => {
    const res = await api("GET", "/api/admin/health");
    expect(res.status).toBe(401);
  });

  it("admin ke endpoint admin → 200", async () => {
    const { token } = await login(DEMO_ACCOUNTS.admin);
    const res = await api("GET", "/api/admin/health", { token });
    expect(res.status).toBe(200);
    expect(res.body.data.role).toBe("admin");
  });

  it("token sah dengan klaim role=admin palsu milik user → tetap 403 (role dibaca dari DB)", async () => {
    const { user } = await login(DEMO_ACCOUNTS.maysha);
    const forgedRole = await craftToken({ sub: String(user.id), role: "admin" });
    const res = await api("GET", "/api/admin/health", { token: forgedRole });
    expect(res.status).toBe(403);
  });
});

describe("GET/PATCH /api/me", () => {
  it("GET /api/me → profil", async () => {
    const { token } = await login(DEMO_ACCOUNTS.satria);
    const res = await api("GET", "/api/me", { token });
    expect(res.status).toBe(200);
    expect(res.body.data.name).toBe("Satria Wibowo");
  });

  it("ubah email, telepon, avatar → 200", async () => {
    const { token } = await login(DEMO_ACCOUNTS.satria);
    const res = await api("PATCH", "/api/me", {
      token,
      json: { email: "satria.baru@unair.ac.id", phone: "0812-3456-7890", avatarUrl: "http://localhost:3000/uploads/abc.png" },
    });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({
      email: "satria.baru@unair.ac.id",
      phone: "081234567890",
      avatarUrl: "http://localhost:3000/uploads/abc.png",
    });
    const again = await api("GET", "/api/me", { token });
    expect(again.body.data.email).toBe("satria.baru@unair.ac.id");
  });

  it("mengubah nama / NIM / role → 422", async () => {
    const { token } = await login(DEMO_ACCOUNTS.satria);
    for (const json of [{ name: "Nama Baru" }, { nimNip: "000000" }, { role: "admin" }]) {
      const res = await api("PATCH", "/api/me", { token, json });
      expect(res.status).toBe(422);
      expect(res.body.error).toBe("Field identitas tidak dapat diubah.");
    }
    const me = await api("GET", "/api/me", { token });
    expect(me.body.data).toMatchObject({ name: "Satria Wibowo", role: "user" });
  });

  it("email tidak valid / field tak dikenal → 422", async () => {
    const { token } = await login(DEMO_ACCOUNTS.satria);
    expect((await api("PATCH", "/api/me", { token, json: { email: "bukan-email" } })).status).toBe(422);
    expect((await api("PATCH", "/api/me", { token, json: { hobi: "catur" } })).status).toBe(422);
  });

  it("tanpa token → 401", async () => {
    expect((await api("PATCH", "/api/me", { json: { phone: "081200000000" } })).status).toBe(401);
  });
});

describe("POST /api/auth/logout", () => {
  it("logout → 204 dan token lama (semua sesi) langsung 401", async () => {
    const a = await login(DEMO_ACCOUNTS.rani);
    const b = await login(DEMO_ACCOUNTS.rani, { remember: true });
    const res = await api("POST", "/api/auth/logout", { token: a.token });
    expect(res.status).toBe(204);
    expect((await api("GET", "/api/auth/me", { token: a.token })).status).toBe(401);
    expect((await api("GET", "/api/auth/me", { token: b.token })).status).toBe(401);
    // Login ulang tetap bisa.
    const c = await login(DEMO_ACCOUNTS.rani);
    expect((await api("GET", "/api/auth/me", { token: c.token })).status).toBe(200);
  });

  it("logout tanpa token → 401", async () => {
    expect((await api("POST", "/api/auth/logout")).status).toBe(401);
  });
});

describe("CORS", () => {
  it("preflight dari origin yang diizinkan → 204 + header CORS", async () => {
    const res = await api("OPTIONS", "/api/auth/login", {
      headers: { Origin: "http://localhost:5000", "Access-Control-Request-Method": "POST" },
    });
    expect(res.status).toBe(204);
    expect(res.headers.get("access-control-allow-origin")).toBe("http://localhost:5000");
    expect(res.headers.get("access-control-allow-headers")).toMatch(/Authorization/);
  });

  it("origin tidak diizinkan → tanpa Access-Control-Allow-Origin", async () => {
    const res = await api("OPTIONS", "/api/auth/login", {
      headers: { Origin: "http://evil.example", "Access-Control-Request-Method": "POST" },
    });
    expect(res.headers.get("access-control-allow-origin")).toBeNull();
  });

  it("request biasa dari origin diizinkan → header CORS ikut", async () => {
    const res = await api("GET", "/api/health", { headers: { Origin: "http://localhost:5000" } });
    expect(res.status).toBe(200);
    expect(res.headers.get("access-control-allow-origin")).toBe("http://localhost:5000");
  });
});
