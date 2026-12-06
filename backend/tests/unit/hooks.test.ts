import { beforeEach, describe, expect, it, vi } from "vitest";

const mocks = vi.hoisted(() => ({
  query: vi.fn(), queryOne: vi.fn(), withTransaction: vi.fn(), aiConfigured: vi.fn(), aiEmbed: vi.fn(),
  processReportChange: vi.fn(),
}));
vi.mock("../../src/lib/db", () => mocks);
vi.mock("../../src/lib/ai", () => mocks);
vi.mock("../../src/lib/matching/engine", () => ({ MATCHING_LOCK_KEY: 1, processReportChange: mocks.processReportChange }));
vi.mock("../../src/lib/uploads", () => ({ fileUrl: (key: string | null) => key ? `https://backend.example/uploads/${key}` : null }));

import { onReportChanged } from "../../src/lib/hooks";

const snapshot = { name: "Dompet baru", description: "Deskripsi baru", image_upload_id: "7", image_key: "abcdef12.jpg" };

beforeEach(() => {
  vi.resetAllMocks();
  mocks.queryOne.mockResolvedValue(snapshot);
  mocks.query.mockResolvedValue([]);
  mocks.withTransaction.mockImplementation(async (fn) => fn({ query: vi.fn() }));
});

describe("embedding lifecycle", () => {
  it("update saat AI mati menghapus vektor lama lalu tetap menjalankan matching", async () => {
    mocks.aiConfigured.mockReturnValue(false);
    await onReportChanged("1", "updated");
    expect(mocks.query.mock.calls[0]![0]).toContain("text_embedding = NULL");
    expect(mocks.aiEmbed).not.toHaveBeenCalled();
    expect(mocks.processReportChange).toHaveBeenCalled();
  });

  it("AI gagal tidak membiarkan embedding stale", async () => {
    mocks.aiConfigured.mockReturnValue(true);
    mocks.aiEmbed.mockResolvedValue(null);
    await onReportChanged("1", "updated");
    expect(mocks.query).toHaveBeenCalledTimes(1);
    expect(mocks.query.mock.calls[0]![0]).toContain("image_embedding = NULL");
  });

  it("hasil hanya ditulis bila nama/deskripsi/foto masih sama dengan snapshot", async () => {
    mocks.aiConfigured.mockReturnValue(true);
    mocks.aiEmbed.mockResolvedValue({ textEmbedding: [1, 0], imageEmbedding: null, model: "v1" });
    await onReportChanged("1", "updated");
    const [sql, values] = mocks.query.mock.calls[1]!;
    expect(sql).toContain("image_upload_id IS NOT DISTINCT FROM $4::bigint");
    expect(sql).toContain("name = $2 AND description = $3");
    expect(values).toEqual(["1", snapshot.name, snapshot.description, "7", [1, 0], null, "v1"]);
    expect(mocks.aiEmbed).toHaveBeenCalledWith({ text: "Dompet baru. Deskripsi baru", imageUrl: "https://backend.example/uploads/abcdef12.jpg" });
  });

  it("verifikasi tidak menghapus embedding yang masih berlaku", async () => {
    await onReportChanged("1", "verified");
    expect(mocks.queryOne).not.toHaveBeenCalled();
    expect(mocks.query).not.toHaveBeenCalled();
    expect(mocks.processReportChange).toHaveBeenCalled();
  });
});
