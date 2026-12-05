-- 0002_matching_embeddings.sql — kolom embedding dari layanan AI (opsional) + indeks matching.
-- Embedding diisi hanya bila AI_SERVICE_URL dikonfigurasi; null berarti komponen visual/semantic
-- memakai fallback (visual = null, semantic = leksikal). Sumber teks embedding: nama + deskripsi
-- (TIDAK PERNAH ciri_khusus / nomor_seri).

ALTER TABLE reports
  ADD COLUMN text_embedding  REAL[],
  ADD COLUMN image_embedding REAL[],
  ADD COLUMN embedding_model TEXT,
  ADD COLUMN embedded_at     TIMESTAMPTZ;

CREATE INDEX matches_status_idx ON matches(status);
CREATE INDEX matches_lost_idx ON matches(lost_report_id);
