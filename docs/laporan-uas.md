# Laporan Proyek UAS — RasaLoka POS

> Draf. Isi `<…>` sebelum diunggah ke KULINO & Drive (sebelum tanda tangan absensi UAS).

## 1. Identitas

| | |
|---|---|
| Mahasiswa | `<nama>` (`<NIM>`, varian soal **NIM Genap**) |
| Mata kuliah | Pemrograman Perangkat Bergerak — UDINUS |
| Dosen | Ajib Susanto, M.Kom |
| Studi kasus | UMKM **RasaLoka**, outlet di kampus UDINUS, Jl. Imam Bonjol No. 207, Semarang |
| Aplikasi | RasaLoka POS (Android, Flutter) — ID aplikasi `id.web.kuh.rasaloka` |
| Repo | `ramadhankukuh/warungkuh`, branch `redesain-ui` |

## 2. Deskripsi Aplikasi

RasaLoka POS memindahkan pemesanan oleh-oleh khas Semarang (lumpia, bandeng presto,
wingko babat, tahu bakso, wedang rempah) ke aplikasi Android: konsumen login,
memilih produk, menghitung ongkir sungguhan, membayar online atau transfer/COD, dan
menerima nota PDF. Pemilik warung memakai halaman admin untuk mengelola produk,
mengonfirmasi pembayaran, dan mengunduh laporan penjualan.

## 3. Arsitektur

```
Flutter (Android) --HTTPS+JWT--> backend/ (Cloudflare Workers + Hono)
                                    |-- Turso (libSQL)  : data
                                    |-- RajaOngkir      : ongkir
                                    |-- Midtrans sandbox: pembayaran online
                                    '-- webhook Midtrans: status bayar
```

Prinsip keamanan: APK bisa dibongkar, jadi semua rahasia (Turso token, RajaOngkir key,
Midtrans server key) hanya ada di backend. Klien hanya memegang JWT sesi. Server
**menghitung ulang** harga, subtotal, ongkir, dan total untuk setiap pesanan; angka
dari klien tidak dipercaya. Role admin dicek di backend pada setiap rute `/admin/*`.

## 4. Database (Turso)

Tabel sesuai soal: `user`, `konsumen`, `produk`, `jual`, `detailjual` — detail kolom
dan relasi di [`docs/erd.md`](erd.md). Seed: katalog RasaLoka (5 produk aktif) + 1 akun admin
(password di-hash dari env `ADMIN_SEED_PASSWORD`).

## 5. Fitur (pemenuhan soal NIM Genap)

**Aplikasi**
1. Database MySQL/PostgreSQL di-hosting → Turso (libSQL/SQLite) via backend ✅
2. Splash screen logo + teks selamat datang di RasaLoka ✅
3. Login tabel `user` + register + login Google (diverifikasi server) ✅
4. Dashboard produk dari database ✅
5. Menu pojok kanan atas: Call Center, SMS Center, Maps, Update User & Password, Logout ✅
6. Tap nama produk → deskripsi ✅
7. Tap gambar → tambah ke Total Jual ✅
8. Tap Total → form ongkir per jenis paket & tujuan + cetak NOTA (PDF) ✅
9. Upload bukti pembayaran ✅
10. History belanja ✅

**Admin**
11. Login admin (tabel `user`, role `admin`, dicek di backend) ✅
12. Kelola produk ✅
13. Kelola konsumen ✅
14. Laporan penjualan global & periodik + export Excel/PDF ✅

## 6. Teknologi

Flutter (Dart), Cloudflare Workers + Hono, `@libsql/client` + Turso, JWT HS256 +
PBKDF2, RajaOngkir (Komerce), Midtrans Snap sandbox, `pdf`/`printing` (nota & laporan),
`excel` (export), `image_picker` (bukti), `google_sign_in`.

## 7. Pengujian

- `flutter analyze` bersih; `flutter test` 33 test hijau (checkout, admin, a11y, pesanan, dsb.).
- Backend: `tsc --noEmit` + 5 test node (hash PBKDF2, JWT, tarif lokal, signature webhook, mapping status Midtrans).
- Skenario e2e untuk demo: login → pilih produk → tujuan+kurir → bayar Midtrans sandbox → webhook mengubah status → nota PDF → history → laporan admin → export.

## 8. Setup & Build

1. `cd backend`: isi `.dev.vars` (lihat `.dev.vars.example`), jalankan migrasi, `npx wrangler dev` / `deploy`.
2. Panduan kredensial Google: [`docs/setup-auth.md`](setup-auth.md).
3. `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8787` (emulator).
4. APK release: `flutter build apk --release --dart-define=API_BASE_URL=https://<backend>`.

## 9. Kendala & Solusi

| Kendala | Solusi |
|---|---|
| `npm.ps1` diblokir execution policy | Pakai `npx.cmd` / `npm.cmd` |
| `share_plus`/`pdf` konflik versi win32 | Pin `share_plus ^13.3.1` |
| Plugin `pdf` tidak bisa `const` TextStyle | Hilangkan `const` pada style ber-`FontWeight.bold` |
| Async I/O dart:io & channel plugin macet di widget test | Tulis file sinkron + stub platform interface path_provider/share/printing |

## 10. Kesimpulan & Saran

`<…>` — mis. penjual oleh-oleh dapat catatan penjualan rapi pertama kalinya; saran lanjutan:
Midtrans produksi, notifikasi WhatsApp, multi-cabang.

## Lampiran

- ERD: [`docs/erd.md`](erd.md)
- Endpoint: [`docs/endpoints.md`](endpoints.md)
- Setup auth: [`docs/setup-auth.md`](setup-auth.md)
- Dokumentasi mingguan: [`docs/dokumentasi-mingguan.md`](dokumentasi-mingguan.md)
- Screenshot: `<tambahkan>`
