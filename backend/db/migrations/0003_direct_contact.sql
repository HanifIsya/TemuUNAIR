ALTER TABLE claims
  ADD COLUMN direct_contact BOOLEAN NOT NULL DEFAULT false,
  DROP CONSTRAINT claims_status_check,
  ADD CONSTRAINT claims_status_check CHECK (status IN (
    'kontak', 'menunggu_verifikasi', 'disetujui', 'ditolak', 'dibatalkan', 'selesai'
  )),
  ADD CONSTRAINT claims_contact_status_check CHECK (status <> 'kontak' OR direct_contact);

CREATE UNIQUE INDEX claims_one_direct_contact_per_pair
  ON claims(found_report_id, claimant_id)
  WHERE direct_contact AND status IN ('kontak', 'disetujui');

CREATE INDEX claims_direct_lost_reservation_idx ON claims(lost_report_id)
  WHERE direct_contact AND lost_report_id IS NOT NULL AND status IN ('disetujui', 'selesai');
