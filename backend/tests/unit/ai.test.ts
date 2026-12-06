import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterAll, beforeAll, describe, expect, it } from "vitest";

// Env diset sebelum modul AI dimuat (env() di-cache per modul; vitest mengisolasi tiap file uji).
let server: Server;
let mode: "ok" | "invalid" | "error" | "slow" | "redirect" = "ok";
let lastAuth: string | undefined;
let lastBody: unknown;

beforeAll(async () => {
  server = createServer((req, res) => {
    lastAuth = req.headers.authorization;
    let raw = "";
    req.on("data", (c) => (raw += c));
    req.on("end", () => {
      lastBody = raw ? JSON.parse(raw) : null;
      const send = (status: number, body: unknown) => {
        res.writeHead(status, { "Content-Type": "application/json" });
        res.end(JSON.stringify(body));
      };
      if (mode === "error") return send(500, { detail: "boom" });
      if (mode === "redirect") {
        res.writeHead(302, { Location: "/autofill" });
        return res.end();
      }
      if (mode === "slow") return void setTimeout(() => send(200, { name: "telat" }), 20_000);
      if (req.url === "/autofill") {
        return send(200, mode === "invalid" ? { name: 123 } : { name: "Dompet", category: "dompet", color: "black", attributes: ["kulit"], confidence: 0.9 });
      }
      if (req.url === "/embed") {
        return send(200, mode === "invalid" ? { textEmbedding: [1, 2] } : { textEmbedding: Array(8).fill(0.5), imageEmbedding: null, model: "clip-test" });
      }
      send(404, {});
    });
  });
  await new Promise<void>((r) => server.listen(0, "127.0.0.1", r));
  const { port } = server.address() as AddressInfo;
  process.env.DATABASE_URL = "postgres://unused";
  process.env.JWT_SECRET = "x".repeat(40);
  process.env.AI_SERVICE_URL = `http://127.0.0.1:${port}/`;
  process.env.AI_SERVICE_TOKEN = "rahasia-ai-" + "x".repeat(32);
});

afterAll(() => {
  server.closeAllConnections();
  server.close();
});

const ai = () => import("../../src/lib/ai");

describe("AiService", () => {
  it("autofill: respons valid diteruskan, token & imageUrl dikirim", async () => {
    mode = "ok";
    const { aiAutofill, aiConfigured } = await ai();
    expect(aiConfigured()).toBe(true);
    const r = await aiAutofill("http://localhost:3000/uploads/abc.png");
    expect(r).toMatchObject({ name: "Dompet", category: "dompet", color: "black", confidence: 0.9 });
    expect(lastAuth).toBe(`Bearer ${process.env.AI_SERVICE_TOKEN}`);
    expect(lastBody).toEqual({ imageUrl: "http://localhost:3000/uploads/abc.png" });
  });

  it("embed: respons valid; tanpa input tidak memanggil layanan", async () => {
    mode = "ok";
    const { aiEmbed } = await ai();
    const r = await aiEmbed({ text: "Dompet hitam", imageUrl: null });
    expect(r?.model).toBe("clip-test");
    expect(r?.textEmbedding).toHaveLength(8);
    expect(lastBody).toEqual({ text: "Dompet hitam", imageUrl: null });
    expect(await aiEmbed({})).toBeNull();
  });

  it("respons tidak sesuai kontrak → null", async () => {
    mode = "invalid";
    const { aiAutofill, aiEmbed } = await ai();
    expect(await aiAutofill("http://x/y.png")).toBeNull();
    expect(await aiEmbed({ text: "x" })).toBeNull();
  });

  it("HTTP 500 → null (tidak melempar)", async () => {
    mode = "error";
    const { aiAutofill } = await ai();
    expect(await aiAutofill("http://x/y.png")).toBeNull();
  });

  it("redirect tidak diikuti dengan token layanan", async () => {
    mode = "redirect";
    const { aiAutofill } = await ai();
    expect(await aiAutofill("http://x/y.png")).toBeNull();
  });

  it("lebih dari 15 detik → timeout → null", async () => {
    mode = "slow";
    const { aiAutofill, AI_TIMEOUT_MS } = await ai();
    const t0 = Date.now();
    expect(await aiAutofill("http://x/y.png")).toBeNull();
    const elapsed = Date.now() - t0;
    expect(elapsed).toBeGreaterThanOrEqual(AI_TIMEOUT_MS - 100);
    expect(elapsed).toBeLessThan(AI_TIMEOUT_MS + 1_500);
  }, 25_000);
});
