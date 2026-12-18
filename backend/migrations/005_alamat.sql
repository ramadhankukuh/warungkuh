-- Alamat pengiriman tersimpan per konsumen (gaya marketplace):
-- satu konsumen boleh punya beberapa alamat, satu ditandai utama.
CREATE TABLE alamat (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  konsumen_id INTEGER NOT NULL REFERENCES konsumen(id) ON DELETE CASCADE,
  nama TEXT NOT NULL,
  telepon TEXT NOT NULL,
  alamat TEXT NOT NULL,
  destination_id INTEGER NOT NULL,
  destination_label TEXT NOT NULL,
  utama INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE INDEX idx_alamat_konsumen ON alamat(konsumen_id, utama);
