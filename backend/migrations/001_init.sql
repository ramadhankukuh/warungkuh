PRAGMA foreign_keys = ON;

CREATE TABLE user (
  id            INTEGER PRIMARY KEY AUTOINCREMENT,
  nama          TEXT NOT NULL,
  username      TEXT UNIQUE,                 -- null untuk akun sosial tanpa username
  email         TEXT UNIQUE,
  password_hash TEXT,                        -- null untuk akun sosial
  role          TEXT NOT NULL DEFAULT 'konsumen' CHECK (role IN ('admin','konsumen')),
  provider      TEXT NOT NULL DEFAULT 'local' CHECK (provider IN ('local','google','facebook')),
  provider_id   TEXT,                        -- sub Google / id Facebook
  foto_url      TEXT,
  created_at    TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE (provider, provider_id)
);

CREATE TABLE konsumen (
  id                INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id           INTEGER NOT NULL UNIQUE REFERENCES user(id) ON DELETE CASCADE,
  telepon           TEXT,
  alamat            TEXT,
  destination_id    INTEGER,                 -- id lokasi RajaOngkir
  destination_label TEXT,
  created_at        TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE produk (
  id             TEXT PRIMARY KEY,           -- 'p1'.. sesuai kode lama
  nama           TEXT NOT NULL,
  nama_lengkap   TEXT NOT NULL,
  subtitle       TEXT,
  kategori       TEXT NOT NULL,              -- 'minuman' | 'camilan'
  kategori_label TEXT,
  harga          INTEGER NOT NULL CHECK (harga >= 0),
  stok           INTEGER NOT NULL DEFAULT 0 CHECK (stok >= 0),
  berat_gram     INTEGER NOT NULL DEFAULT 250,   -- wajib untuk hitung ongkir
  deskripsi      TEXT,
  gambar         TEXT NOT NULL,              -- 'assets/products/x.jpg' (lokal) atau URL
  aktif          INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE jual (
  id                INTEGER PRIMARY KEY AUTOINCREMENT,
  invoice           TEXT NOT NULL UNIQUE,
  konsumen_id       INTEGER NOT NULL REFERENCES konsumen(id),
  tanggal           TEXT NOT NULL DEFAULT (datetime('now')),
  subtotal          INTEGER NOT NULL,
  ongkir            INTEGER NOT NULL DEFAULT 0,
  total             INTEGER NOT NULL,
  kurir             TEXT,                    -- jne/jnt/sicepat/pos/tiki/ambil
  layanan           TEXT,                    -- REG, YES, dst
  etd               TEXT,
  tujuan_id         INTEGER,
  tujuan_label      TEXT,
  alamat            TEXT,
  metode            TEXT NOT NULL CHECK (metode IN ('midtrans','transfer','cod')),
  status            TEXT NOT NULL DEFAULT 'menunggu_bayar'
                    CHECK (status IN ('menunggu_bayar','menunggu_verifikasi','diproses','selesai','dibatalkan','kedaluwarsa')),
  midtrans_order_id TEXT UNIQUE,
  snap_token        TEXT,
  redirect_url      TEXT,
  payment_type      TEXT,
  bukti_url         TEXT,
  updated_at        TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE detailjual (
  id        INTEGER PRIMARY KEY AUTOINCREMENT,
  jual_id   INTEGER NOT NULL REFERENCES jual(id) ON DELETE CASCADE,
  produk_id TEXT NOT NULL REFERENCES produk(id),
  nama      TEXT NOT NULL,                   -- snapshot nama saat transaksi
  harga     INTEGER NOT NULL,                -- snapshot harga saat transaksi
  qty       INTEGER NOT NULL CHECK (qty > 0),
  total     INTEGER NOT NULL
);

CREATE INDEX idx_jual_konsumen ON jual(konsumen_id, tanggal DESC);
CREATE INDEX idx_jual_tanggal  ON jual(tanggal);
CREATE INDEX idx_detail_jual   ON detailjual(jual_id);
