# Draf Dokumentasi Mingguan 1–14 — RasaLoka POS

> Petunjuk: satu minggu = satu dokumen sesuai tugas mingguan di KULINO. Isi bagian
> **Materi mingguan** dengan judul tugas yang diberikan dosen, ganti `<…>` di tiap
> bagian, lalu sisipkan screenshot dari HP. Unggah ke KULINO dan Drive sebelum
> tanda tangan absensi UAS. Fakta proyek di bawah sudah final; tinggal
> dipadankan dengan urutan mingguan kelas.

## Identitas

- Mahasiswa: `<nama> — <NIM>` (varian soal: **NIM Genap**, UMKM **RasaLoka**, outlet di kampus UDINUS, Semarang)
- Mata kuliah: Pemrograman Perangkat Bergerak, UDINUS — Dosen: Ajib Susanto, M.Kom
- Produk: **RasaLoka POS** — aplikasi pemesanan oleh-oleh khas Semarang (Android, Flutter)
- Repo: `ramadhankukuh/warungkuh`, branch `redesain-ui`
- Catatan: ID aplikasi final `id.web.kuh.rasaloka`; tampilan sudah direbrand ke "RasaLoka", ID tidak berubah lagi.

## Garis waktu proyek (dari commit)

| Fase | Tanggal | Isi |
|---|---|---|
| 0 | 2026-12-17 | Siapkan branch, font PlusJakartaSans, foto produk, SharedPreferences |
| 1 | 2026-12-17 | Tema "kertas-terakota": token warna/typografi + komponen dasar |
| 2 | 2026-12-17 | Splash, login/register, katalog + riwayat + akun, menu pojok kanan atas |
| 3 | 2026-12-17 | Checkout: alamat & jenis paket, pembayaran + bukti, nota |
| 4 | 2026-12-17 | Area admin: kelola produk, kelola konsumen, laporan penjualan |
| 5 | 2026-12-17 | Aksesibilitas (label semantik, kontras), motion, pemolesan UI |
| 6 | 2026-12-18 | Backend Workers+Hono, database Turso, migrasi, katalog dari API |
| 7 | 2026-12-18 | Auth lokal di backend: PBKDF2 + JWT, register/login, update akun, guard admin |
| 8 | 2026-12-18 | Login Google (token diverifikasi di server; Facebook dihapus) |
| 9 | 2026-12-18 | Ongkir RajaOngkir: cari tujuan, opsi kurir/layanan, ETD; tabel lokal jadi fallback |
| 10 | 2026-12-18 | Pesanan dari backend, history belanja, upload bukti, nota PDF nyata |
| 11 | 2026-12-18 | Midtrans sandbox: Snap, webhook terverifikasi signature, stok dikembalikan bila batal |
| 12 | 2026-12-18 | Admin nyata: CRUD produk, konsumen, laporan global/periodik, export Excel & PDF |
| 13 | 2026-12-18 | Rename applicationId, ikon/splash final, build APK release, dokumen ini |

## Template per minggu (salin 14×)

```markdown
# Dokumentasi Minggu ke-<n> — <materi mingguan dari tugas KULINO>

## Materi mingguan
Ringkas materi/algoritma yang dipelajari minggu ini.

## Penerapan di RasaLoka
Tunjukkan bagian aplikasi yang memakainya (sebut file, mis. `lib/...`).

## Bukti / Screenshot
(Gambar dari emulator/HP, minimal 2.)

## Kesulitan & solusi
<…>
```

## Fakta yang bisa dikutip di bagian "Penerapan"

- **Database hosting (Turso/libSQL)**: skema `user, konsumen, produk, jual, detailjual` di `backend/migrations/001_init.sql`; klien `backend/src/db.ts`.
- **Splash screen**: logo + teks selamat datang di RasaLoka (`lib/screens/splash_screen.dart`).
- **Login tabel user + register + Google**: `lib/screens/login_screen.dart`, `backend/src/routes/auth.ts`; token sosial diverifikasi server (bukan dipercaya).
- **Dashboard produk dari DB**: `lib/screens/dashboard_screen.dart` + `lib/api/products_repository.dart`; offline → fallback `kProducts`.
- **Menu pojok kanan atas**: Call Center, SMS, Maps, Update User & Password, Logout (`lib/screens/dashboard_screen.dart`).
- **Tap nama → deskripsi; tap gambar → total; tap total → checkout**: `lib/widgets/product_detail_sheet.dart`, `lib/screens/shipping_screen.dart`, `lib/screens/payment_screen.dart`.
- **Ongkir sesuai jenis paket & tujuan**: RajaOngkir via backend (`backend/src/routes/shipping.ts`), fallback tabel lokal.
- **Cetak NOTA**: PDF PlusJakartaSans via `printing` (`lib/utils/nota_pdf.dart`).
- **Upload bukti pembayaran**: `image_picker` → `POST /orders/:id/proof` (≤2 MB, gambar saja).
- **History belanja**: `GET /orders` (`lib/screens/dashboard_screen.dart` tab Riwayat).
- **Admin**: login role admin, kelola produk/konsumen, laporan global & periodik + export Excel (`package:excel`) dan PDF.
- **Keamanan**: rahasia hanya di backend; server hitung ulang total; role dicek di backend; Midtrans sandbox saja.
