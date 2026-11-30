-- 0001_init.sql — skema awal TemuUNAIR (lihat docs/backend-design.md §2 & §4).
-- Kode status disimpan sebagai teks snake_case dengan CHECK; label Indonesia ada di src/lib/status.ts.

CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- ---------------------------------------------------------------------------
-- Utilitas
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION set_updated_at() RETURNS trigger AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Kode tampilan
CREATE SEQUENCE report_kode_seq START 2500;
CREATE SEQUENCE inventory_kode_seq START 100;
CREATE SEQUENCE claim_kode_seq START 1;
CREATE SEQUENCE handover_kode_seq START 90300;

-- ---------------------------------------------------------------------------
-- Master data
-- ---------------------------------------------------------------------------
CREATE TABLE locations (
  id               BIGSERIAL PRIMARY KEY,
  parent_id        BIGINT REFERENCES locations(id) ON DELETE RESTRICT,
  name             TEXT NOT NULL UNIQUE,
  kind             TEXT NOT NULL CHECK (kind IN ('kampus', 'gedung', 'titik')),
  is_meeting_point BOOLEAN NOT NULL DEFAULT false,
  is_storage       BOOLEAN NOT NULL DEFAULT false,
  active           BOOLEAN NOT NULL DEFAULT true,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (parent_id IS NULL OR parent_id <> id)
);
CREATE INDEX locations_parent_idx ON locations(parent_id);

CREATE TABLE categories (
  id         BIGSERIAL PRIMARY KEY,
  slug       TEXT NOT NULL UNIQUE,
  name       TEXT NOT NULL UNIQUE,
  sort_order INT NOT NULL DEFAULT 0,
  active     BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TRIGGER categories_updated_at BEFORE UPDATE ON categories
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- ---------------------------------------------------------------------------
-- Pengguna
-- ---------------------------------------------------------------------------
CREATE TABLE users (
  id                  BIGSERIAL PRIMARY KEY,
  nim_nip             TEXT NOT NULL UNIQUE,
  password_hash       TEXT NOT NULL,
  name                TEXT NOT NULL,
  email               TEXT,
  phone               TEXT,
  role                TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('user', 'admin')),
  is_super_admin      BOOLEAN NOT NULL DEFAULT false,
  lokasi_penugasan_id BIGINT REFERENCES locations(id) ON DELETE RESTRICT,
  civitas_type        TEXT CHECK (civitas_type IN ('mahasiswa', 'dosen', 'tendik')),
  faculty             TEXT,
  study_program       TEXT,
  position            TEXT,
  avatar_url          TEXT,
  status              TEXT NOT NULL DEFAULT 'aktif' CHECK (status IN ('aktif', 'ditangguhkan', 'diblokir')),
  status_reason       TEXT,
  notification_prefs  JSONB NOT NULL DEFAULT '{"match": true, "chat": true, "handoverReminder": true}'::jsonb,
  token_version       INT NOT NULL DEFAULT 0,
  last_login_at       TIMESTAMPTZ,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT users_admin_has_lokasi CHECK (role <> 'admin' OR lokasi_penugasan_id IS NOT NULL),
  CONSTRAINT users_super_admin_is_admin CHECK (NOT is_super_admin OR role = 'admin'),
  CONSTRAINT users_status_reason CHECK (status = 'aktif' OR status_reason IS NOT NULL)
);
CREATE INDEX users_name_trgm_idx ON users USING gin (name gin_trgm_ops);
CREATE INDEX users_status_idx ON users(status);
CREATE TRIGGER users_updated_at BEFORE UPDATE ON users
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- ---------------------------------------------------------------------------
-- Berkas unggahan (metadata; isi berkas di StorageDriver)
-- ---------------------------------------------------------------------------
CREATE TABLE uploads (
  id            BIGSERIAL PRIMARY KEY,
  file_key      TEXT NOT NULL UNIQUE CHECK (file_key ~ '^[a-f0-9]{16,64}\.(jpg|png|webp)$'),
  owner_id      BIGINT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  purpose       TEXT NOT NULL CHECK (purpose IN ('report', 'claim_proof', 'chat', 'avatar')),
  visibility    TEXT NOT NULL CHECK (visibility IN ('public', 'private')),
  mime          TEXT NOT NULL CHECK (mime IN ('image/jpeg', 'image/png', 'image/webp')),
  size_bytes    INT NOT NULL CHECK (size_bytes > 0 AND size_bytes <= 5242880),
  original_name TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX uploads_owner_idx ON uploads(owner_id);

-- ---------------------------------------------------------------------------
-- Laporan
-- ---------------------------------------------------------------------------
CREATE TABLE reports (
  id                BIGSERIAL PRIMARY KEY,
  kode              TEXT NOT NULL UNIQUE DEFAULT ('TMU-' || nextval('report_kode_seq')),
  type              TEXT NOT NULL CHECK (type IN ('lost', 'found')),
  source            TEXT NOT NULL DEFAULT 'user' CHECK (source IN ('user', 'admin_titip')),
  reporter_id       BIGINT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  created_by_id     BIGINT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  name              TEXT NOT NULL CHECK (char_length(name) BETWEEN 2 AND 120),
  category_id       BIGINT NOT NULL REFERENCES categories(id) ON DELETE RESTRICT,
  color_code        TEXT NOT NULL CHECK (color_code IN (
                      'hitam', 'putih', 'abu_abu', 'silver', 'biru', 'navy', 'merah', 'hijau',
                      'kuning', 'cokelat', 'pink', 'ungu', 'oranye', 'lainnya')),
  color_other       TEXT,
  location_id       BIGINT NOT NULL REFERENCES locations(id) ON DELETE RESTRICT,
  location_text     TEXT,
  occurred_date     DATE NOT NULL,
  occurred_time     TIME,
  description       TEXT NOT NULL,
  ciri_khusus       TEXT,
  nomor_seri        TEXT,
  additional_info   TEXT,
  condition         TEXT CHECK (condition IN ('baik', 'rusak_ringan', 'rusak_berat')),
  image_upload_id   BIGINT REFERENCES uploads(id) ON DELETE SET NULL,
  status            TEXT NOT NULL DEFAULT 'menunggu_verifikasi' CHECK (status IN (
                      'menunggu_verifikasi', 'aktif', 'menunggu_klaim', 'tersimpan_lnf', 'potensi_cocok',
                      'proses_verifikasi', 'menunggu_pertemuan', 'terjadwal', 'selesai', 'ditolak', 'dibatalkan')),
  admin_notes       TEXT,
  depositor_name    TEXT,
  depositor_nim_nip TEXT,
  depositor_phone   TEXT,
  reject_reason     TEXT,
  verified_at       TIMESTAMPTZ,
  verified_by_id    BIGINT REFERENCES users(id) ON DELETE SET NULL,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT reports_titip_is_found CHECK (source <> 'admin_titip' OR type = 'found'),
  CONSTRAINT reports_found_has_condition CHECK (type <> 'found' OR condition IS NOT NULL),
  CONSTRAINT reports_color_other CHECK (color_code <> 'lainnya' OR color_other IS NOT NULL),
  CONSTRAINT reports_rejected_has_reason CHECK (status <> 'ditolak' OR reject_reason IS NOT NULL)
);
CREATE INDEX reports_status_idx ON reports(status);
CREATE INDEX reports_type_status_idx ON reports(type, status);
CREATE INDEX reports_reporter_idx ON reports(reporter_id);
CREATE INDEX reports_category_idx ON reports(category_id);
CREATE INDEX reports_location_idx ON reports(location_id);
CREATE INDEX reports_occurred_idx ON reports(occurred_date DESC);
CREATE INDEX reports_name_trgm_idx ON reports USING gin (name gin_trgm_ops);
CREATE TRIGGER reports_updated_at BEFORE UPDATE ON reports
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE report_status_history (
  id            BIGSERIAL PRIMARY KEY,
  report_id     BIGINT NOT NULL REFERENCES reports(id) ON DELETE CASCADE,
  from_status   TEXT,
  to_status     TEXT NOT NULL,
  changed_by_id BIGINT REFERENCES users(id) ON DELETE SET NULL,
  reason        TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX report_status_history_report_idx ON report_status_history(report_id, created_at);

-- ---------------------------------------------------------------------------
-- Inventory fisik
-- ---------------------------------------------------------------------------
CREATE TABLE inventory_items (
  id             BIGSERIAL PRIMARY KEY,
  kode           TEXT NOT NULL UNIQUE DEFAULT ('INV-' || lpad(nextval('inventory_kode_seq')::text, 3, '0')),
  report_id      BIGINT NOT NULL UNIQUE REFERENCES reports(id) ON DELETE RESTRICT,
  location_id    BIGINT NOT NULL REFERENCES locations(id) ON DELETE RESTRICT,
  room           TEXT,
  cabinet        TEXT,
  storage_code   TEXT,
  condition      TEXT NOT NULL CHECK (condition IN ('baik', 'rusak_ringan', 'rusak_berat')),
  status         TEXT NOT NULL DEFAULT 'tersimpan' CHECK (status IN (
                   'tersimpan', 'menunggu_pengambilan', 'dijadwalkan_diambil', 'sudah_diambil', 'selesai', 'tidak_aktif')),
  status_reason  TEXT,
  received_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  received_by_id BIGINT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT inventory_inactive_has_reason CHECK (status <> 'tidak_aktif' OR status_reason IS NOT NULL)
);
CREATE INDEX inventory_items_status_idx ON inventory_items(status);
CREATE INDEX inventory_items_location_idx ON inventory_items(location_id);
CREATE TRIGGER inventory_items_updated_at BEFORE UPDATE ON inventory_items
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE inventory_history (
  id                BIGSERIAL PRIMARY KEY,
  inventory_item_id BIGINT NOT NULL REFERENCES inventory_items(id) ON DELETE CASCADE,
  action            TEXT NOT NULL CHECK (action IN ('diterima', 'pindah_lokasi', 'ubah_kondisi', 'ubah_status', 'diambil')),
  before            JSONB,
  after             JSONB,
  changed_by_id     BIGINT REFERENCES users(id) ON DELETE SET NULL,
  note              TEXT,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX inventory_history_item_idx ON inventory_history(inventory_item_id, created_at);

-- ---------------------------------------------------------------------------
-- Matching
-- ---------------------------------------------------------------------------
CREATE TABLE matches (
  id                   BIGSERIAL PRIMARY KEY,
  lost_report_id       BIGINT NOT NULL REFERENCES reports(id) ON DELETE CASCADE,
  found_report_id      BIGINT NOT NULL REFERENCES reports(id) ON DELETE CASCADE,
  score                SMALLINT NOT NULL CHECK (score BETWEEN 0 AND 100),
  components           JSONB NOT NULL DEFAULT '{}'::jsonb,
  matched_attributes   JSONB NOT NULL DEFAULT '[]'::jsonb,
  different_attributes JSONB NOT NULL DEFAULT '[]'::jsonb,
  band                 TEXT NOT NULL CHECK (band IN ('tinggi', 'tinjau', 'rendah')),
  status               TEXT NOT NULL DEFAULT 'baru' CHECK (status IN ('baru', 'ditinjau', 'diabaikan')),
  notified             BOOLEAN NOT NULL DEFAULT false,
  algorithm_version    TEXT NOT NULL DEFAULT 'rule-v1',
  computed_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (lost_report_id, found_report_id),
  CHECK (lost_report_id <> found_report_id)
);
CREATE INDEX matches_found_idx ON matches(found_report_id);
CREATE INDEX matches_score_idx ON matches(score DESC);

CREATE TABLE match_config (
  id               SMALLINT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  min_score        SMALLINT NOT NULL DEFAULT 75 CHECK (min_score BETWEEN 50 AND 95),
  high_score       SMALLINT NOT NULL DEFAULT 85 CHECK (high_score BETWEEN 51 AND 100),
  w_semantic       NUMERIC(4,3) NOT NULL DEFAULT 0.300 CHECK (w_semantic BETWEEN 0 AND 1),
  w_attribute      NUMERIC(4,3) NOT NULL DEFAULT 0.250 CHECK (w_attribute BETWEEN 0 AND 1),
  w_visual         NUMERIC(4,3) NOT NULL DEFAULT 0.200 CHECK (w_visual BETWEEN 0 AND 1),
  w_location       NUMERIC(4,3) NOT NULL DEFAULT 0.150 CHECK (w_location BETWEEN 0 AND 1),
  w_time           NUMERIC(4,3) NOT NULL DEFAULT 0.100 CHECK (w_time BETWEEN 0 AND 1),
  date_window_days INT NOT NULL DEFAULT 60 CHECK (date_window_days BETWEEN 1 AND 365),
  updated_by_id    BIGINT REFERENCES users(id) ON DELETE SET NULL,
  updated_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (high_score > min_score),
  CHECK (abs((w_semantic + w_attribute + w_visual + w_location + w_time) - 1) <= 0.001)
);

-- ---------------------------------------------------------------------------
-- Klaim verifikasi kepemilikan
-- ---------------------------------------------------------------------------
CREATE TABLE claims (
  id               BIGSERIAL PRIMARY KEY,
  kode             TEXT NOT NULL UNIQUE DEFAULT ('KLM-' || lpad(nextval('claim_kode_seq')::text, 4, '0')),
  found_report_id  BIGINT NOT NULL REFERENCES reports(id) ON DELETE RESTRICT,
  lost_report_id   BIGINT REFERENCES reports(id) ON DELETE SET NULL,
  claimant_id      BIGINT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  holder_id        BIGINT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  match_id         BIGINT REFERENCES matches(id) ON DELETE SET NULL,
  proof_text       TEXT NOT NULL,
  ciri_answer      TEXT NOT NULL,
  proof_upload_ids BIGINT[] NOT NULL DEFAULT '{}',
  status           TEXT NOT NULL DEFAULT 'menunggu_verifikasi' CHECK (status IN (
                     'menunggu_verifikasi', 'disetujui', 'ditolak', 'dibatalkan', 'selesai')),
  disputed         BOOLEAN NOT NULL DEFAULT false,
  reviewed_by_id   BIGINT REFERENCES users(id) ON DELETE SET NULL,
  review_note      TEXT,
  reviewed_at      TIMESTAMPTZ,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (claimant_id <> holder_id),
  CONSTRAINT claims_rejected_has_note CHECK (status <> 'ditolak' OR review_note IS NOT NULL)
);
-- Satu klaim terbuka per pengklaim per laporan; paling banyak satu klaim disetujui per laporan.
CREATE UNIQUE INDEX claims_one_open_per_claimant ON claims(found_report_id, claimant_id)
  WHERE status IN ('menunggu_verifikasi', 'disetujui');
CREATE UNIQUE INDEX claims_one_approved_per_report ON claims(found_report_id)
  WHERE status = 'disetujui';
CREATE INDEX claims_claimant_idx ON claims(claimant_id);
CREATE INDEX claims_holder_idx ON claims(holder_id);
CREATE INDEX claims_status_idx ON claims(status);
CREATE TRIGGER claims_updated_at BEFORE UPDATE ON claims
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- ---------------------------------------------------------------------------
-- Chat transaksi (dibuat saat klaim disetujui)
-- ---------------------------------------------------------------------------
CREATE TABLE conversations (
  id              BIGSERIAL PRIMARY KEY,
  claim_id        BIGINT NOT NULL UNIQUE REFERENCES claims(id) ON DELETE RESTRICT,
  report_id       BIGINT NOT NULL REFERENCES reports(id) ON DELETE RESTRICT,
  claimant_id     BIGINT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  holder_id       BIGINT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  status          TEXT NOT NULL DEFAULT 'aktif' CHECK (status IN ('aktif', 'menunggu_jadwal', 'terjadwal', 'selesai', 'ditutup')),
  locked_at       TIMESTAMPTZ,
  last_message_at TIMESTAMPTZ,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (claimant_id <> holder_id),
  CONSTRAINT conversations_locked_when_final CHECK (status NOT IN ('selesai', 'ditutup') OR locked_at IS NOT NULL)
);
CREATE INDEX conversations_claimant_idx ON conversations(claimant_id, last_message_at DESC);
CREATE INDEX conversations_holder_idx ON conversations(holder_id, last_message_at DESC);
CREATE TRIGGER conversations_updated_at BEFORE UPDATE ON conversations
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE messages (
  id              BIGSERIAL PRIMARY KEY,
  conversation_id BIGINT NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  sender_id       BIGINT REFERENCES users(id) ON DELETE SET NULL,
  kind            TEXT NOT NULL DEFAULT 'text' CHECK (kind IN ('text', 'image', 'system')),
  body            TEXT NOT NULL DEFAULT '',
  upload_id       BIGINT REFERENCES uploads(id) ON DELETE SET NULL,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (kind = 'system' OR sender_id IS NOT NULL),
  CHECK (body <> '' OR upload_id IS NOT NULL)
);
CREATE INDEX messages_conversation_idx ON messages(conversation_id, id);

CREATE TABLE conversation_reads (
  conversation_id      BIGINT NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  user_id              BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  last_read_message_id BIGINT,
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (conversation_id, user_id)
);

-- ---------------------------------------------------------------------------
-- Serah terima & QR
-- ---------------------------------------------------------------------------
CREATE TABLE handovers (
  id                  BIGSERIAL PRIMARY KEY,
  kode                TEXT NOT NULL UNIQUE DEFAULT ('TRX-UNAIR-' || nextval('handover_kode_seq')),
  claim_id            BIGINT NOT NULL REFERENCES claims(id) ON DELETE RESTRICT,
  conversation_id     BIGINT REFERENCES conversations(id) ON DELETE SET NULL,
  report_id           BIGINT NOT NULL REFERENCES reports(id) ON DELETE RESTRICT,
  inventory_item_id   BIGINT REFERENCES inventory_items(id) ON DELETE SET NULL,
  owner_id            BIGINT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  holder_id           BIGINT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  proposed_by_id      BIGINT REFERENCES users(id) ON DELETE SET NULL,
  scheduled_at        TIMESTAMPTZ,
  meeting_location_id BIGINT REFERENCES locations(id) ON DELETE RESTRICT,
  note                TEXT,
  status              TEXT NOT NULL DEFAULT 'menunggu_konfirmasi' CHECK (status IN (
                        'menunggu_konfirmasi', 'terjadwal', 'selesai', 'dibatalkan', 'kedaluwarsa')),
  method              TEXT NOT NULL DEFAULT 'qr' CHECK (method IN ('qr', 'admin_manual')),
  qr_token_hash       TEXT,
  qr_expires_at       TIMESTAMPTZ,
  verified_by_id      BIGINT REFERENCES users(id) ON DELETE SET NULL,
  completed_at        TIMESTAMPTZ,
  rating              SMALLINT CHECK (rating BETWEEN 1 AND 5),
  rating_comment      TEXT,
  cancel_reason       TEXT,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (owner_id <> holder_id),
  CONSTRAINT handovers_completed CHECK (status <> 'selesai' OR (completed_at IS NOT NULL AND verified_by_id IS NOT NULL)),
  CONSTRAINT handovers_rating_after_done CHECK (rating IS NULL OR status = 'selesai')
);
-- Paling banyak satu serah terima aktif per klaim.
CREATE UNIQUE INDEX handovers_one_active_per_claim ON handovers(claim_id)
  WHERE status IN ('menunggu_konfirmasi', 'terjadwal');
CREATE UNIQUE INDEX handovers_qr_token_idx ON handovers(qr_token_hash) WHERE qr_token_hash IS NOT NULL;
CREATE INDEX handovers_owner_idx ON handovers(owner_id);
CREATE INDEX handovers_holder_idx ON handovers(holder_id);
CREATE TRIGGER handovers_updated_at BEFORE UPDATE ON handovers
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- ---------------------------------------------------------------------------
-- Notifikasi, simpanan, flag konten, log admin
-- ---------------------------------------------------------------------------
CREATE TABLE notifications (
  id         BIGSERIAL PRIMARY KEY,
  user_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  type       TEXT NOT NULL CHECK (type IN ('match', 'chat', 'appointment', 'report', 'claim', 'handover', 'system')),
  title      TEXT NOT NULL,
  body       TEXT NOT NULL,
  link       JSONB,
  read_at    TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX notifications_user_idx ON notifications(user_id, created_at DESC);
CREATE INDEX notifications_unread_idx ON notifications(user_id) WHERE read_at IS NULL;

CREATE TABLE saved_items (
  user_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  report_id  BIGINT NOT NULL REFERENCES reports(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, report_id)
);

CREATE TABLE content_flags (
  id          BIGSERIAL PRIMARY KEY,
  report_id   BIGINT NOT NULL REFERENCES reports(id) ON DELETE CASCADE,
  reporter_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  reason      TEXT NOT NULL,
  status      TEXT NOT NULL DEFAULT 'baru' CHECK (status IN ('baru', 'ditinjau', 'ditolak')),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX content_flags_status_idx ON content_flags(status);

CREATE TABLE admin_activity_logs (
  id          BIGSERIAL PRIMARY KEY,
  admin_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  action      TEXT NOT NULL,
  entity_type TEXT,
  entity_ref  TEXT,
  description TEXT NOT NULL,
  metadata    JSONB,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX admin_activity_logs_admin_idx ON admin_activity_logs(admin_id, created_at DESC);
CREATE INDEX admin_activity_logs_created_idx ON admin_activity_logs(created_at DESC);
