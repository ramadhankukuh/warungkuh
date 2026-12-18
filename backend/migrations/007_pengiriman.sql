-- Waktu verifikasi pembayaran, pengemasan, dan penyerahan paket ke kurir.
-- Progres pengiriman (simulasi) dihitung dari dikirim_at, tanpa kolom tahap.
ALTER TABLE jual ADD COLUMN diverifikasi_at TEXT;
ALTER TABLE jual ADD COLUMN dikemas_at TEXT;
ALTER TABLE jual ADD COLUMN dikirim_at TEXT;
