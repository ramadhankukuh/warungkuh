# AGENTS.md — WarungKuh POS (UAS Pemrograman Perangkat Bergerak)

Panduan untuk AI coding agent (Claude Code, Codex, Cursor, dll). Baca seluruh file ini sebelum mengubah kode.

- Repo: `ramadhankukuh/warungkuh` (Flutter, package `warungkuh_pos`)
- Mata kuliah: Pemrograman Perangkat Bergerak, UDINUS, dosen Ajib Susanto, M.Kom
- Tugas: **UAS Ganjil 2026/2027, varian NIM GENAP** (UMKM Warung Ajib, Bandungrejo, Mranggen, Demak)
- Bahasa UI, komentar, dan pesan commit: **Bahasa Indonesia**. Identifier kode: Inggris/Indonesia campur seperti kode yang sudah ada.

---

## 1. Tujuan

Mengubah aplikasi UTS (lokal, data in-memory) menjadi aplikasi UAS yang memakai **database hosted**, **login Google/Facebook**, **ongkir sungguhan (RajaOngkir)**, dan **pembayaran Midtrans (sandbox)**, tanpa merusak desain UI yang sudah jadi.

### Keputusan stack (sudah final, jangan diganti tanpa diminta)

| Kebutuhan | Pilihan |
|---|---|
| Database (soal: MySQL/PostgreSQL di-hosting, tapi bebas) | **Turso (libSQL/SQLite)** |
| Login sosial | **Google Sign-In** + **Facebook Login** |
| Ongkos kirim | **RajaOngkir** (sekarang dioperasikan Komerce) |
| Pembayaran | **Midtrans Snap, SANDBOX saja** |
| Backend | Layanan HTTP tipis di folder `backend/` (default: **Cloudflare Workers + Hono + `@libsql/client`**) |
| Mobile | Flutter yang sudah ada |

Alasan backend wajib ada: aplikasi Flutter **tidak boleh** memegang Turso auth token, Midtrans Server Key, atau RajaOngkir API key. APK bisa dibongkar. Semua rahasia hanya hidup di backend. Flutter hanya memegang token sesi milik user dan Midtrans **Client** Key (itu memang publik, dan pada alur WebView pun tidak diperlukan).

---

## 2. Kondisi repo saat ini (hasil audit)

Flutter `sdk >=3.1.0 <4.0.0`, ±8.800 baris Dart, 5 file test. Riwayat commit memakai pola `Fase N: ...`.

Dependency sekarang: `shared_preferences`, `url_launcher`, `image_picker`, `cupertino_icons`. **Belum ada** paket HTTP, auth sosial, WebView, PDF, atau Excel.

```
lib/
  main.dart                  -> MaterialApp, home: SplashScreen
  config.dart                -> konstanta toko (nama, alamat, telepon, query maps)
  theme/                     -> tokens, app_theme, components, motion  (JANGAN diredesain)
  models/                    -> product, cart (ChangeNotifier), receipt, transaction_store (singleton in-memory)
  data/products.dart         -> kProducts (6 produk hardcode, list mutable global)
  data/shipping.dart         -> tarif lokal: paket Reguler/Ekspres/Ambil + 6 tujuan hardcode
  services/auth_service.dart -> login via SharedPreferences, admin hardcode admin/admin123
  screens/                   -> splash, login, dashboard, catalog_page, tab_pages, account_page,
                                shipping_screen (checkout 1), payment_screen (checkout 2), nota_screen
  widgets/                   -> product_card, product_detail_sheet, shell_widgets, common
  admin/                     -> admin_shell/home/products/customers/reports + admin_data (data dummy)
  utils/                     -> format (rupiah, tanggal, invoice), launcher (tel/sms/maps via url_launcher)
test/                        -> widget_test, fase2_smoke, fase3_checkout, fase4_admin, fase5_a11y
```

### Yang sudah jadi (pertahankan perilakunya)
- Splash -> Login/Register -> Dashboard (katalog, riwayat, akun) dengan menu pojok kanan atas: Call Center, SMS, Maps, Update Akun, Logout.
- Tap nama produk -> sheet deskripsi. Tap gambar -> tambah ke total. Tap total -> checkout (alamat/paket -> pembayaran -> nota).
- Admin: kelola produk, kelola konsumen, laporan global/periodik (tampilan saja).
- Aset lokal: logo, 6 foto produk, font PlusJakartaSans.

### Yang masih PALSU / belum memenuhi soal UAS
| Area | Kondisi sekarang | Lokasi |
|---|---|---|
| Database | Tidak ada. State hilang saat app ditutup | `transaction_store.dart`, `data/products.dart`, `admin/admin_data.dart` |
| Login | SharedPreferences, password plaintext, admin hardcode `admin/admin123` | `services/auth_service.dart` |
| Login Google/Facebook | Tombol hanya menampilkan toast "belum tersedia" | `screens/login_screen.dart` (~baris 258-265) |
| Ongkir | Tabel lokal 6 tujuan + faktor jarak | `data/shipping.dart` |
| Pembayaran | Simulasi: transfer BCA/QRIS/COD, rekening dummy | `screens/payment_screen.dart` |
| Bukti bayar | Foto dipilih tapi hanya path lokal, tidak diunggah | `payment_screen.dart`, `ReceiptData.proof` |
| Nota | Teks polos (`toPlainText`), belum dicetak/PDF | `models/receipt.dart`, `screens/nota_screen.dart` |
| Export Excel/PDF | Hanya simulasi | `admin/admin_reports.dart` (`_export`) |
| Riwayat belanja | Hanya sesi berjalan | `TransactionStore` |
| Identitas app | `applicationId = com.example.warungkuh` | `android/app/build.gradle*` |

> Catatan: agent yang menulis file ini tidak bisa menjalankan `flutter` (tidak terpasang di lingkungannya), jadi test belum pernah dijalankan dalam audit. Jalankan `flutter pub get && flutter analyze && flutter test` dulu sebagai baseline sebelum mengubah apa pun.

---

## 3. Persyaratan soal UAS (NIM Genap), checklist penilaian

Sumber: `UAS_PPB_ganjil_2026_TI_S1.pdf`, bagian **NIM Genap**. Dinilai lewat presentasi aplikasi yang terpasang di HP.

**Aplikasi (Android):**
- [ ] Database MySQL/PostgreSQL **di-hosting** (di sini: Turso)
- [ ] Splash screen (logo + teks selamat datang "Warung Ajib")
- [ ] Login memakai **tabel user**, ada **register**, bisa login **Facebook / Google**
- [ ] Dashboard daftar produk (data dari DB)
- [ ] Menu pojok kanan atas: Call Center, SMS Center, Lokasi/Maps, Update User & Password, **Logout** (Logout baru ada di versi Genap)
- [ ] Tap nama produk -> deskripsi
- [ ] Tap gambar -> tambah ke Total Jual di bawah
- [ ] Tap Total -> form pembayaran: **ongkos kirim sesuai jenis paket dan tujuan pengiriman**, bisa **cetak NOTA**
- [ ] **Upload bukti pembayaran**
- [ ] **History belanja**

**Halaman Admin:**
- [ ] Login admin (tabel user, role admin)
- [ ] Kelola Produk (tabel produk)
- [ ] Kelola Konsumen (tabel konsumen)
- [ ] Laporan penjualan global (tabel jual & detailjual), export **Excel/PDF**
- [ ] Laporan penjualan periodik (rentang tanggal), export **Excel/PDF**

**Non-kode (juga dinilai):**
- [ ] Dokumentasi 1-14 (sesuai tugas mingguan) + Laporan Proyek UAS, diunggah ke **KULINO dan Drive** sebelum tanda tangan absensi UAS. Simpan draf di `docs/`.

Nama tabel dari soal: `user`, `produk`, `konsumen`, `jual`, `detailjual`. Pakai nama ini persis.

---

## 4. Arsitektur target

```
Flutter app  --HTTPS+JWT-->  backend/ (Workers+Hono)  --libSQL-->  Turso
                                   |--> RajaOngkir API   (key di secret backend)
                                   |--> Midtrans Snap    (Server Key di secret backend)
                                   |<-- webhook Midtrans (notifikasi status bayar)
                                   '--> penyimpanan bukti bayar (R2, atau BLOB di Turso sebagai fallback)
```

Struktur yang ditambahkan (jangan memindahkan folder yang sudah ada):

```
backend/
  src/index.ts            (app Hono, routing)
  src/db.ts               (klien libSQL)
  src/routes/{auth,products,orders,shipping,payments,admin,uploads}.ts
  src/lib/{jwt,password,google,facebook,rajaongkir,midtrans}.ts
  migrations/001_init.sql, 002_seed.sql
  wrangler.toml, package.json, .dev.vars.example
lib/
  api/api_client.dart     (http + header Authorization + error handling)
  api/*_repository.dart   (products, orders, shipping, auth, admin)
  env.dart                (baseUrl backend via --dart-define=API_BASE_URL=...)
docs/                     (dokumentasi 1-14, laporan UAS, ERD, daftar endpoint)
```

Jika owner lebih memilih backend selain Workers (mis. Next.js route handlers), kontrak API di bagian 6 tetap sama.

---

## 5. Skema database (Turso / SQLite)

Simpan di `backend/migrations/001_init.sql`. Uang selalu **integer rupiah**. Waktu **ISO-8601 UTC** (`datetime('now')`).

```sql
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
```

`002_seed.sql`: pindahkan 6 produk dari `lib/data/products.dart` apa adanya (id, nama, harga, stok, deskripsi, path gambar) + isi `berat_gram`. Seed 1 akun admin dengan **password yang di-hash** (jangan `admin123` di produksi; ambil dari env saat seeding).

---

## 6. Kontrak API backend (ringkas)

Semua JSON. Auth: `Authorization: Bearer <JWT>`. Respons error: `{ "error": "pesan Indonesia" }` dengan status HTTP yang benar.

| Method & path | Auth | Fungsi |
|---|---|---|
| `POST /auth/register` | - | nama, username, password -> buat `user` + `konsumen` |
| `POST /auth/login` | - | username+password -> `{token, user}` |
| `POST /auth/google` | - | body `{idToken}` -> verifikasi di server -> upsert user -> `{token, user}` |
| `POST /auth/facebook` | - | body `{accessToken}` -> verifikasi di server -> upsert user -> `{token, user}` |
| `GET /me`, `PUT /me` | user | profil; update username/password (menu "Update User & Password") |
| `GET /products` | - | daftar produk aktif |
| `POST/PUT/DELETE /admin/products[/:id]` | admin | kelola produk |
| `GET /admin/customers` | admin | kelola konsumen |
| `GET /shipping/destinations?q=` | user | cari lokasi (proxy RajaOngkir) |
| `POST /shipping/cost` | user | `{destinationId, items[]}` -> opsi kurir/layanan/tarif/etd |
| `POST /orders` | user | buat pesanan (lihat aturan di bawah) |
| `GET /orders` / `GET /orders/:id` | user | history belanja / detail+nota |
| `POST /orders/:id/proof` | user | unggah bukti bayar (multipart, maks 2 MB, hanya gambar) |
| `POST /payments/midtrans/notify` | publik, **diverifikasi signature** | webhook Midtrans |
| `GET /admin/reports/global`, `GET /admin/reports/periodic?from=&to=` | admin | data laporan |

**Aturan keras untuk `POST /orders`:** server **menghitung ulang** semuanya dari DB. Jangan percaya harga, subtotal, ongkir, atau total dari klien. Klien hanya mengirim `{items:[{produkId, qty}], destinationId, kurir, layanan, alamat, metode}`. Server: ambil harga dari `produk`, cek stok, hitung ulang ongkir lewat RajaOngkir, lalu simpan `jual` + `detailjual` dalam satu transaksi (`db.batch`).

---

## 7. Integrasi per fitur

### 7.1 Turso
- Paket: `@libsql/client` (di Workers pakai build `@libsql/client/web`).
- Env/secret backend: `TURSO_DATABASE_URL`, `TURSO_AUTH_TOKEN`. Lokal: `backend/.dev.vars` (di-gitignore). Produksi: `wrangler secret put ...`.
- Migrasi dijalankan manual (`turso db shell` / skrip) dari `backend/migrations/` secara berurutan.
- Gunakan parameter bind (`?`) untuk semua query. **Dilarang** menyusun SQL dengan string concat.

### 7.2 Login dan register (tabel `user`)
- Hash password di server (PBKDF2 via Web Crypto, atau `bcryptjs`), jangan simpan plaintext. Hapus semua jalur `admin/admin123` hardcode dari Flutter.
- Sesi: JWT dari backend (mis. 7 hari), disimpan di Flutter dengan `flutter_secure_storage`. `SharedPreferences` boleh tetap dipakai untuk hal non-sensitif (mis. username terakhir, flag onboarding).
- `AuthService` dipertahankan sebagai fasad dengan method yang sama (`login`, `register`, `isLoggedIn`, `isAdmin`, `profile`, `updateCredentials`, `logout`) tetapi isinya memanggil API, agar screen dan test lama tidak banyak berubah.
- Akun admin dibuat lewat seed, role dicek **di backend** pada setiap rute `/admin/*`, bukan hanya disembunyikan di UI.

### 7.3 Google dan Facebook
- Flutter: `google_sign_in` (kirim **ID token**) dan `flutter_facebook_auth` (kirim **access token**). Hubungkan ke dua tombol di `login_screen.dart` yang sekarang hanya toast.
- Backend wajib **memverifikasi token**, bukan percaya data dari klien:
  - Google: verifikasi tanda tangan ID token (JWKS Google), cek `aud` = Client ID kamu, `exp`, dan `iss`.
  - Facebook: validasi access token ke Graph API (`debug_token` dengan app token) lalu ambil `id`, `name`, `email` dari `/me`.
- Upsert berdasarkan `(provider, provider_id)`. Jika email sudah ada di akun lokal, jangan otomatis menggabungkan tanpa verifikasi; tampilkan pesan yang jelas.
- Prasyarat yang harus dikerjakan **manusia** (agent: tulis langkahnya di `docs/setup-auth.md`, jangan mengarang nilainya):
  - Google Cloud Console: OAuth consent screen, OAuth client Android (package name + SHA-1 debug dan release), serta client Web untuk `serverClientId`.
  - Facebook for Developers: buat app, aktifkan Facebook Login, isi package name + key hash Android. **Selama app berstatus Development, hanya akun dengan role (admin/developer/tester) yang bisa login.** Tambahkan akun dosen/penguji sebagai tester bila perlu, atau siapkan fallback login Google + lokal untuk demo.
  - Ganti `applicationId` dari `com.example.warungkuh` ke id sendiri (mis. `id.web.ramadhankukuh.warungkuh`) **sebelum** mendaftarkan Google/Facebook, karena konfigurasi terikat ke package name.

### 7.4 RajaOngkir
- API RajaOngkir sekarang lewat Komerce. Base URL: `https://rajaongkir.komerce.id/api/v1`, API key dikirim di header `key`. Endpoint lama `api.rajaongkir.com` (starter/basic/pro) dianggap usang.
- Endpoint yang dipakai (verifikasi dulu dengan dokumentasi resmi di rajaongkir.com/docs sebelum menulis kode, karena bentuk respons bisa berubah):
  - Cari lokasi: `GET /destination/domestic-destination?search=...&limit=&offset=`
  - Hierarki alternatif: `GET /destination/province`, `/destination/city/{province_id}`, `/destination/district/{city_id}`
  - Hitung ongkir: `POST /calculate/domestic-cost` (form-urlencoded: `origin`, `destination`, `weight` gram, `courier` mis. `jne:jnt:sicepat`, `price` opsional `lowest`). Ada juga varian `calculate/district/domestic-cost`. Perhatikan: ID hasil pencarian tidak selalu bisa dipakai langsung sebagai ID district di varian lain; ikuti dokumentasi.
- **Asal pengiriman** (Bandungrejo, Mranggen, Demak) harus di-resolve sekali ke ID RajaOngkir lalu disimpan sebagai env `ORIGIN_DESTINATION_ID`. Jangan hardcode tebakan ID.
- Berat total = jumlah `berat_gram * qty` (minimal 1 gram; bulatkan sesuai aturan API).
- "Jenis paket" pada soal = pilihan **kurir + layanan** (JNE REG/YES, J&T, SiCepat, dst) beserta tarif dan ETD dari API. Pertahankan opsi **"Ambil di warung" (Rp 0)** sebagai pilihan lokal.
- Tarif lokal di `lib/data/shipping.dart` tidak dihapus; jadikan **fallback** bila API gagal/timeout (tampilkan label jelas "perkiraan"), atau hapus hanya jika owner meminta.
- Cache hasil pencarian lokasi dan tarif singkat di backend untuk menghemat kuota. Cek batas kuota paket akun yang dipakai di dashboard Komerce.

### 7.5 Midtrans (SANDBOX ONLY)
- Backend memakai **Snap**: `POST https://app.sandbox.midtrans.com/snap/v1/transactions` dengan Basic Auth (`ServerKey:` di-base64). Hasil: `token` dan `redirect_url`.
- Key sandbox berawalan `SB-Mid-server-...` / `SB-Mid-client-...`. Env backend: `MIDTRANS_SERVER_KEY`, `MIDTRANS_CLIENT_KEY`, `MIDTRANS_IS_PRODUCTION=false`. **Jangan pernah** menulis key produksi, dan hard-fail bila `MIDTRANS_IS_PRODUCTION` bukan `false`.
- Payload minimal: `transaction_details{order_id, gross_amount}` (integer, harus sama persis dengan `jual.total`), `item_details` (termasuk baris ongkir), `customer_details`. `order_id` unik, mis. `WK-<invoice>-<timestamp>`.
- Alur:
  1. Flutter `POST /orders` dengan `metode: "midtrans"`.
  2. Backend simpan `jual` status `menunggu_bayar`, kurangi/reservasi stok, buat transaksi Snap, kembalikan `redirect_url`.
  3. Flutter membuka `redirect_url` di **WebView** (`webview_flutter`) atau browser eksternal.
  4. Midtrans memanggil `POST /payments/midtrans/notify`. Backend **verifikasi signature**: `SHA512(order_id + status_code + gross_amount + ServerKey)` harus sama dengan `signature_key`. Jika beda, tolak (401).
  5. Petakan `transaction_status`: `settlement`/`capture`(fraud accept) -> `diproses`; `pending` -> tetap `menunggu_bayar`; `deny`/`cancel`/`failure` -> `dibatalkan`; `expire` -> `kedaluwarsa` (kembalikan stok). Webhook harus **idempoten** (boleh diterima berkali-kali).
  6. Flutter polling `GET /orders/:id` (atau cek saat WebView ditutup) lalu tampilkan Nota. **Jangan** menandai lunas berdasarkan callback di sisi app; sumber kebenaran hanya webhook/status dari server.
- Set **Payment Notification URL** di dashboard Midtrans (Sandbox) ke URL publik backend. Untuk dev lokal gunakan tunnel (`cloudflared`/ngrok) atau deploy staging.
- Uji dengan simulator/kredensial pengujian resmi Midtrans (lihat dokumentasi "Testing Payment" mereka), bukan kartu asli.
- Metode **transfer manual + bukti bayar** dan **COD** tetap ada (soal mewajibkan fitur upload bukti pembayaran). Midtrans = metode "Bayar online (QRIS/VA/e-wallet)".

### 7.6 Upload bukti pembayaran
- Alur: pilih foto (sudah ada via `image_picker`, batas 2 MB) -> `POST /orders/:id/proof` multipart -> simpan di R2 (`bukti/<invoice>-<ts>.jpg`) dan isi `jual.bukti_url`; fallback BLOB/base64 di Turso jika R2 belum ada.
- Validasi di server: tipe MIME gambar, ukuran <= 2 MB, hanya pemilik pesanan (atau admin) yang boleh mengunggah/melihat. Status berubah ke `menunggu_verifikasi`; admin memverifikasi lalu ubah ke `diproses`.

### 7.7 Nota (cetak)
- Pakai paket `pdf` + `printing` untuk membuat dan mencetak/membagikan PDF nota dari `ReceiptData`. Pertahankan `toPlainText()` untuk fitur bagikan teks. Isi nota: toko, invoice, tanggal, pelanggan, item, subtotal, ongkir (kurir+layanan+ETD), total, metode, status.

### 7.8 Admin dan laporan
- Ganti `admin/admin_data.dart` (data dummy) dengan repository yang memanggil `/admin/*`.
- Laporan global = seluruh `jual` + `detailjual`; periodik = filter `tanggal BETWEEN from AND to`. Hanya hitung status `diproses`/`selesai` sebagai pendapatan.
- Export **PDF** (`pdf`) dan **Excel** (`excel`, simpan ke `path_provider` lalu `share_plus`/`open_filex`). Ganti `_export()` simulasi di `admin_reports.dart` dengan implementasi nyata. Hasil harus benar-benar bisa dibuka.

---

## 8. Aturan kerja untuk agent

**Keamanan (tidak bisa ditawar)**
1. Jangan pernah commit rahasia: Turso token, Midtrans server key, RajaOngkir key, Facebook app secret, keystore. Tambahkan ke `.gitignore`: `backend/.dev.vars`, `.env*`, `*.jks`, `key.properties`, `google-services.json` bila berisi rahasia. Sediakan `*.example`.
2. Hanya Midtrans **sandbox**. Tolak konfigurasi produksi.
3. Server selalu menghitung ulang harga/ongkir/total. Validasi semua input. Cek role di backend.
4. Jangan log token, password, atau body webhook lengkap yang berisi data pribadi.

**Kode**
5. Jangan ubah `lib/theme/*` dan gaya visual. Komponen baru memakai token dan komponen yang ada (`AppColors`, `AppRadius`, `showPillToast`, dll).
6. Perubahan minimal pada screen: sisipkan lapisan data (`lib/api/`) di bawahnya. Pertahankan nama kelas/method publik bila memungkinkan supaya test lama tetap relevan.
7. Tangani state loading, kosong, dan error di setiap layar yang memanggil jaringan. Pesan error berbahasa Indonesia dan ramah (pakai `showPillToast`). Jaga aksesibilitas yang sudah dikerjakan di Fase 5 (label semantik, kontras, `motion`).
8. Konfigurasi lewat `--dart-define` (mis. `API_BASE_URL`), bukan konstanta berisi URL rahasia.
9. Perbarui test yang rusak, dan tambahkan test untuk: kalkulasi total+ongkir, mapping status Midtrans, verifikasi signature webhook, validasi `POST /orders` (harga dimanipulasi ditolak). Test backend dengan `vitest` atau setara.

**Alur**
10. Kerjakan bertahap, satu fase = satu commit/PR kecil, pesan commit gaya repo (`Fase 6: ...`). Jalankan `flutter analyze` dan `flutter test` sebelum commit.
11. Urutan fase yang disarankan:
    - **Fase 6**: backend skeleton + Turso + migrasi + seed + `GET /products`; Flutter memuat produk dari API (fallback aset lokal bila offline).
    - **Fase 7**: auth lokal (hash + JWT), register/login/update akun, logout, role admin di backend.
    - **Fase 8**: Google dan Facebook login.
    - **Fase 9**: RajaOngkir (pencarian tujuan, opsi kurir, tarif) menggantikan `shipping.dart` sebagai sumber utama.
    - **Fase 10**: `POST /orders`, history belanja, upload bukti, nota PDF.
    - **Fase 11**: Midtrans sandbox + webhook.
    - **Fase 12**: admin nyata (produk, konsumen) + laporan + export Excel/PDF.
    - **Fase 13**: rename `applicationId`, ikon/splash final, build APK release, dokumentasi 1-14 + laporan UAS di `docs/`.
12. Jika persyaratan ambigu atau butuh keputusan/akun/kredensial dari owner, **tanyakan atau tulis TODO di `docs/`**; jangan mengarang nilai (client ID, key hash, ID lokasi, dsb).
13. Jangan menghapus fitur yang sudah memenuhi soal (menu pojok kanan atas, tap nama/gambar/total, splash).

---

## 9. Perintah

```powershell
# Flutter
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8787     # emulator Android -> localhost
flutter build apk --release --dart-define=API_BASE_URL=https://<backend-produksi>

# Backend (setelah dibuat)
cd backend
npm install
npx wrangler dev          # lokal, baca backend/.dev.vars
npx wrangler deploy
npx wrangler secret put TURSO_AUTH_TOKEN   # ulangi untuk tiap secret
```

### Variabel lingkungan backend (`backend/.dev.vars.example`)
```
TURSO_DATABASE_URL=libsql://<db>-<org>.turso.io
TURSO_AUTH_TOKEN=
JWT_SECRET=
GOOGLE_CLIENT_ID=            # client Web (audience ID token)
FACEBOOK_APP_ID=
FACEBOOK_APP_SECRET=
RAJAONGKIR_API_KEY=
RAJAONGKIR_BASE_URL=https://rajaongkir.komerce.id/api/v1
ORIGIN_DESTINATION_ID=       # ID RajaOngkir untuk Bandungrejo, Mranggen, Demak
MIDTRANS_SERVER_KEY=SB-Mid-server-xxxx
MIDTRANS_CLIENT_KEY=SB-Mid-client-xxxx
MIDTRANS_IS_PRODUCTION=false
ADMIN_SEED_PASSWORD=
```

---

## 10. Definisi selesai (Definition of Done)

- Semua checkbox di bagian 3 terpenuhi dan bisa didemokan di HP fisik dari APK release.
- Tidak ada data dummy tersisa di jalur utama (`kSampleCustomers`, `TransactionStore` in-memory, `admin/admin123`, rekening dummy).
- Satu skenario end-to-end berhasil: register/login Google -> pilih produk -> pilih tujuan + kurir (tarif RajaOngkir) -> bayar via Midtrans sandbox -> webhook mengubah status -> nota PDF tercetak -> muncul di history -> admin melihatnya di laporan dan mengekspor Excel/PDF.
- `flutter analyze` bersih, `flutter test` hijau, tidak ada rahasia di git history.
- `docs/` berisi ERD, daftar endpoint, panduan setup (Turso, Google, Facebook, RajaOngkir, Midtrans), dan draf dokumentasi 1-14 + laporan UAS.
