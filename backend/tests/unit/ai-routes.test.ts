import { beforeEach, describe, expect, it, vi } from "vitest";
import { NextRequest } from "next/server";

const mocks = vi.hoisted(() => ({
  aiConfigured: vi.fn(), aiAutofill: vi.fn(), searchReports: vi.fn(), query: vi.fn(),
  findUploadById: vi.fn(), canAccessUpload: vi.fn(),
}));
vi.mock("@/lib/ai", async (importOriginal) => ({ ...await importOriginal<typeof import("../../src/lib/ai")>(), aiConfigured: mocks.aiConfigured, aiAutofill: mocks.aiAutofill }));
vi.mock("@/lib/auth", () => ({ requireUser: async () => ({ id: "1", role: "user" }) }));
vi.mock("@/lib/db", () => ({ query: mocks.query }));
vi.mock("@/lib/matching/search", () => ({ searchReports: mocks.searchReports }));
vi.mock("@/lib/uploads", () => ({
  findUploadById: mocks.findUploadById, canAccessUpload: mocks.canAccessUpload,
  fileUrl: (key: string) => `https://backend.example/uploads/${key}`,
}));

import { POST as autofill } from "../../src/app/api/ai/autofill/route";
import { POST as photoSearch } from "../../src/app/api/ai/search-by-photo/route";

const aiResult = { name: "Tas ransel", category: "Tas", color: null, attributes: [], description: "Tas ransel", confidence: 0.8 };
const results = { items: [{ id: "TMU-1", searchScore: 100 }], page: 1, limit: 20, total: 1, method: "lexical" };
const call = async (handler: typeof autofill) => {
  const response = await handler(new NextRequest("http://localhost/api/ai/test", { method: "POST", body: JSON.stringify({ uploadId: 7 }) }), { params: Promise.resolve({}) });
  return { status: response.status, body: await response.json() };
};

beforeEach(() => {
  vi.resetAllMocks();
  mocks.aiConfigured.mockReturnValue(true);
  mocks.aiAutofill.mockResolvedValue(aiResult);
  mocks.findUploadById.mockResolvedValue({ id: "7", file_key: "abcdef1234567890.jpg", visibility: "public" });
  mocks.canAccessUpload.mockResolvedValue(true);
  mocks.query.mockResolvedValue([{ id: "3", name: "Tas", slug: "tas" }]);
  mocks.searchReports.mockResolvedValue(results);
});

describe("AI routes (aktif dan degradasi)", () => {
  it("autofill aktif memetakan kategori tanpa menciptakan warna yang abstain", async () => {
    const { status, body } = await call(autofill);
    expect(status).toBe(200);
    expect(body.data).toMatchObject({ available: true, suggestions: { name: "Tas ransel", categoryId: 3, colorCode: null, color: null }, confidence: 0.8 });
  });

  it("foto aktif memanggil pencarian dengan deskripsi AI dan filter found", async () => {
    const { status, body } = await call(photoSearch);
    expect(status).toBe(200);
    expect(body.data).toMatchObject({ available: true, description: "Tas ransel", results });
    expect(mocks.searchReports).toHaveBeenCalledWith(expect.objectContaining({ id: "1" }), { q: "Tas ransel", type: "found", page: 1, limit: 20 });
  });

  it.each([autofill, photoSearch])("AI mati memberikan alasan eksplisit dan tidak memanggil AI", async (handler) => {
    mocks.aiConfigured.mockReturnValue(false);
    const { body } = await call(handler);
    expect(body.data).toMatchObject({ available: false, reason: "disabled" });
    expect(body.data.message).toBeTruthy();
    expect(mocks.aiAutofill).not.toHaveBeenCalled();
    expect(mocks.searchReports).not.toHaveBeenCalled();
  });

  it.each([autofill, photoSearch])("timeout/error tidak mengirim hasil palsu", async (handler) => {
    mocks.aiAutofill.mockResolvedValue(null);
    const { body } = await call(handler);
    expect(body.data).toMatchObject({ available: false, reason: "unavailable" });
    expect(mocks.searchReports).not.toHaveBeenCalled();
  });

  it.each([autofill, photoSearch])("abstention menghasilkan uncertain, bukan pencarian dengan warna saja", async (handler) => {
    mocks.aiAutofill.mockResolvedValue({ name: null, category: null, color: null, attributes: [], description: null, confidence: 0.3 });
    const { body } = await call(handler);
    expect(body.data).toMatchObject({ available: false, reason: "uncertain" });
    expect(mocks.searchReports).not.toHaveBeenCalled();
  });

  it.each([autofill, photoSearch])("foto private ditolak sebelum AI dipanggil", async (handler) => {
    mocks.findUploadById.mockResolvedValue({ id: "7", visibility: "private" });
    expect((await call(handler)).status).toBe(422);
    expect(mocks.aiAutofill).not.toHaveBeenCalled();
  });

  it("provider AI yang hanya mengirim warna tidak memicu pencarian foto warna-saja", async () => {
    mocks.aiAutofill.mockResolvedValue({ name: null, category: null, color: "merah", attributes: ["warna merah"], description: "berwarna merah", confidence: 0.9 });
    expect((await call(photoSearch)).body.data).toMatchObject({ available: false, reason: "uncertain" });
    expect(mocks.searchReports).not.toHaveBeenCalled();
  });
});
