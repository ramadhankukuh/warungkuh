-- 003: hapus provider 'facebook' dari tabel user (CHECK constraint).
-- SQLite tidak bisa mengubah CHECK secara langsung, jadi tabel dibangun ulang:
-- data disalin apa adanya, FK konsumen.user_id tetap menunjuk ke "user".
-- foreign_keys harus OFF selama rebuild agar DROP TABLE user tidak memicu
-- ON DELETE CASCADE ke konsumen (dan jual). Jalankan dalam satu koneksi.

PRAGMA foreign_keys = OFF;

BEGIN;

CREATE TABLE user_baru (
  id            INTEGER PRIMARY KEY AUTOINCREMENT,
  nama          TEXT NOT NULL,
  username      TEXT UNIQUE,                 -- null untuk akun sosial tanpa username
  email         TEXT UNIQUE,
  password_hash TEXT,                        -- null untuk akun sosial
  role          TEXT NOT NULL DEFAULT 'konsumen' CHECK (role IN ('admin','konsumen')),
  provider      TEXT NOT NULL DEFAULT 'local' CHECK (provider IN ('local','google')),
  provider_id   TEXT,                        -- sub Google
  foto_url      TEXT,
  created_at    TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE (provider, provider_id)
);

INSERT INTO user_baru (id, nama, username, email, password_hash, role, provider, provider_id, foto_url, created_at)
SELECT id, nama, username, email, password_hash, role, provider, provider_id, foto_url, created_at
FROM user;

DROP TABLE user;
ALTER TABLE user_baru RENAME TO user;

COMMIT;

PRAGMA foreign_keys = ON;
