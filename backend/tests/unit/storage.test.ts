import { afterEach, describe, expect, it, vi } from "vitest";
import { VpsStorageDriver } from "../../src/lib/storage";

const key = "abcdef0123456789abcdef0123456789.png";
const token = "test-only-" + "x".repeat(32);
const driver = () => new VpsStorageDriver("https://vps.example.edu/", token);
afterEach(() => vi.unstubAllGlobals());

describe("VpsStorageDriver", () => {
  it("put/get/delete preserve bytes and send the private token with no redirects", async () => {
    const bytes = new Uint8Array([1, 2, 3]);
    const fetch = vi.fn()
      .mockResolvedValueOnce(new Response(null, { status: 201 }))
      .mockResolvedValueOnce(new Response(bytes))
      .mockResolvedValueOnce(new Response(null, { status: 204 }));
    vi.stubGlobal("fetch", fetch);
    const storage = driver();
    await storage.put(key, bytes);
    expect(await storage.get(key)).toEqual(Buffer.from(bytes));
    await storage.delete(key);
    expect(fetch.mock.calls.map((c) => c[1].method)).toEqual(["PUT", "GET", "DELETE"]);
    for (const [url, opts] of fetch.mock.calls) {
      expect(url).toBe(`https://vps.example.edu/files/${key}`);
      expect(opts).toMatchObject({ redirect: "error", cache: "no-store", headers: { Authorization: `Bearer ${token}` } });
    }
  });

  it("404 means missing only for get/delete, never for put", async () => {
    vi.stubGlobal("fetch", vi.fn().mockImplementation(async () => new Response(null, { status: 404 })));
    expect(await driver().get(key)).toBeNull();
    await expect(driver().delete(key)).resolves.toBeUndefined();
    await expect(driver().put(key, new Uint8Array([1]))).rejects.toMatchObject({ status: 503 });
  });

  it.each([401, 409, 500, 503])("HTTP %s does not silently fall back to ephemeral disk", async (status) => {
    vi.stubGlobal("fetch", vi.fn().mockImplementation(async () => new Response(null, { status })));
    await expect(driver().put(key, new Uint8Array([1]))).rejects.toMatchObject({ status: 503 });
    await expect(driver().get(key)).rejects.toMatchObject({ status: 503 });
  });

  it("network failure is a safe 503 without disclosing secrets", async () => {
    vi.stubGlobal("fetch", vi.fn().mockRejectedValue(new Error(`private error ${token}`)));
    await expect(driver().get(key)).rejects.toMatchObject({ status: 503, message: "Penyimpanan VPS sedang tidak tersedia. Coba lagi nanti." });
  });

  it("invalid keys and invalid sizes never make network requests", async () => {
    const fetch = vi.fn();
    vi.stubGlobal("fetch", fetch);
    await expect(driver().get("../private.env")).rejects.toThrow();
    await expect(driver().put(key, new Uint8Array())).rejects.toThrow();
    await expect(driver().put(key, new Uint8Array(5 * 1024 * 1024 + 1))).rejects.toThrow();
    expect(fetch).not.toHaveBeenCalled();
  });

  it("oversized remote responses are bounded", async () => {
    vi.stubGlobal("fetch", vi.fn().mockResolvedValue(new Response(new Uint8Array(5 * 1024 * 1024 + 1))));
    await expect(driver().get(key)).rejects.toMatchObject({ status: 503 });
  });
});
