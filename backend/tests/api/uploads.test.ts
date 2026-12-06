import { beforeAll, describe, expect, it } from "vitest";
import { api, DEMO_ACCOUNTS, login, PNG_1PX, rawGet, uploadFile } from "./helpers";

type Session = Awaited<ReturnType<typeof login>>;
let maysha: Session;
let dimas: Session;
let admin: Session;

beforeAll(async () => {
  [maysha, dimas, admin] = await Promise.all([
    login(DEMO_ACCOUNTS.maysha),
    login(DEMO_ACCOUNTS.dimas),
    login(DEMO_ACCOUNTS.admin),
  ]);
});

const keyOf = (url: string) => url.split("/uploads/")[1]!;

describe("POST /api/uploads", () => {
  it("PNG purpose=report → 201 public, bisa diunduh tanpa token dengan header aman", async () => {
    const res = await uploadFile(maysha.token, { purpose: "report" });
    expect(res.status).toBe(201);
    expect(res.body.data).toMatchObject({ visibility: "public", mime: "image/png", sizeBytes: PNG_1PX.length });
    expect(res.body.data.url).toMatch(/\/uploads\/[a-f0-9]{32}\.png$/);

    const file = await rawGet(`/uploads/${keyOf(res.body.data.url)}`);
    expect(file.status).toBe(200);
    expect(file.headers.get("content-type")).toBe("image/png");
    expect(file.headers.get("x-content-type-options")).toBe("nosniff");
    expect(Buffer.from(await file.arrayBuffer()).equals(PNG_1PX)).toBe(true);
  });

  it("JPEG & WebP dikenali dari magic bytes, bukan dari nama/Content-Type", async () => {
    const jpeg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46, 0x49, 0x46, 0x00]);
    const webp = Buffer.concat([Buffer.from("RIFF"), Buffer.from([0x10, 0, 0, 0]), Buffer.from("WEBPVP8 ")]);
    const j = await uploadFile(maysha.token, { purpose: "report", bytes: jpeg, filename: "x.png", type: "image/png" });
    expect(j.status).toBe(201);
    expect(j.body.data.mime).toBe("image/jpeg");
    expect(j.body.data.url).toMatch(/\.jpg$/);
    const w = await uploadFile(maysha.token, { purpose: "report", bytes: webp, filename: "x.jpg" });
    expect(w.body.data.mime).toBe("image/webp");
  });

  it("berkas bukan gambar walau bernama .png → 422", async () => {
    const res = await uploadFile(maysha.token, {
      purpose: "report",
      bytes: Buffer.from("<script>alert(1)</script>"),
      filename: "evil.png",
      type: "image/png",
    });
    expect(res.status).toBe(422);
  });

  it("lebih dari 5 MB → 422", async () => {
    const big = Buffer.concat([PNG_1PX, Buffer.alloc(5 * 1024 * 1024)]);
    const res = await uploadFile(maysha.token, { purpose: "report", bytes: big });
    expect(res.status).toBe(422);
    expect(res.body.error).toMatch(/5 MB/);
  });

  it("purpose tidak valid / tanpa berkas → 422; tanpa token → 401", async () => {
    expect((await uploadFile(maysha.token, { purpose: "public" })).status).toBe(422);
    expect((await uploadFile(maysha.token, { purpose: "report", omitFile: true })).status).toBe(422);
    expect((await uploadFile(undefined, { purpose: "report" })).status).toBe(401);
  });
});

describe("GET /uploads/{fileKey} — berkas private", () => {
  it("bukti klaim (private): pengunggah & admin 200; tanpa token / user lain → 404", async () => {
    const res = await uploadFile(maysha.token, { purpose: "claim_proof" });
    expect(res.status).toBe(201);
    expect(res.body.data.visibility).toBe("private");
    const path = `/uploads/${keyOf(res.body.data.url)}`;

    const anon = await rawGet(path);
    expect(anon.status).toBe(404);
    expect((await rawGet(path, dimas.token)).status).toBe(404);
    expect((await rawGet(path, "token-rusak")).status).toBe(404);
    const own = await rawGet(path, maysha.token);
    expect(own.status).toBe(200);
    expect(own.headers.get("cache-control")).toMatch(/no-store/);
    expect((await rawGet(path, admin.token)).status).toBe(200);
  });

  it("path traversal & kunci tidak valid → 404", async () => {
    for (const p of [
      "/uploads/..%2F..%2Fpackage.json",
      "/uploads/..%2F.env",
      "/uploads/..%5C..%5C.env",
      "/uploads/%2e%2e%2fpackage.json",
      "/uploads/5eed0000000000000000000000000001.png%00.txt",
      "/uploads/ffffffffffffffffffffffffffffffff.png", // format valid tapi tidak ada
      "/uploads/.gitkeep",
    ]) {
      const res = await rawGet(p);
      expect(res.status, p).toBe(404);
      expect(await res.text(), p).not.toMatch(/temuunair-backend|JWT_SECRET|DATABASE_URL/);
    }
  });

  it("gambar seed (public) dapat diakses", async () => {
    expect((await rawGet("/uploads/5eed0000000000000000000000000001.png")).status).toBe(200);
  });
});

describe("POST /api/ai/autofill", () => {
  it("AI belum tersedia → 200 { available:false } untuk berkas sendiri", async () => {
    const up = await uploadFile(maysha.token, { purpose: "report" });
    const res = await api("POST", "/api/ai/autofill", { token: maysha.token, json: { uploadId: up.body.data.id } });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ available: false, suggestions: null, reason: "disabled" });
    expect(res.body.data.message).toBeTruthy();
  });

  it("berkas private orang lain → 404; body tidak valid → 422", async () => {
    const up = await uploadFile(maysha.token, { purpose: "claim_proof" });
    expect((await api("POST", "/api/ai/autofill", { token: dimas.token, json: { uploadId: up.body.data.id } })).status).toBe(404);
    expect((await api("POST", "/api/ai/autofill", { token: dimas.token, json: { uploadId: "x" } })).status).toBe(422);
  });
});
