# Daftar Endpoint Backend (`backend/`)

Cloudflare Workers + Hono. Semua JSON. Auth: header `Authorization: Bearer <JWT>` (HS256, 7 hari).
Respons error: `{ "error": "pesan Indonesia" }` dengan status HTTP sesuai.
Konstanta `ORIGIN_DESTINATION_ID` = ID RajaOngkir outlet RasaLoka (UDINUS, Semarang) = `65042`.

## Legal (publik)

| Method & path | Fungsi |
|---|---|
| `GET /legal/privacy` | Halaman HTML Kebijakan Privasi |
| `GET /legal/data-deletion` | Halaman HTML instruksi penghapusan data |

## Auth (publik)

| Method & path | Body | Fungsi |
|---|---|---|
| `GET /auth/config` | — | Konfigurasi publik klien: `{googleClientId}` (dipakai app bila `GOOGLE_SERVER_CLIENT_ID` tidak di-dart-define) |
| `POST /auth/register` | `{nama, username, password}` | Buat `user` (role konsumen) + baris `konsumen`. Password di-hash PBKDF2. |
| `POST /auth/login` | `{username, password}` | Verifikasi hash → `{token, user}` |
| `POST /auth/google` | `{idToken}` | Verifikasi JWKS Google (`aud`=GOOGLE_CLIENT_ID, `iss`, `exp`) → upsert `provider='google'` → `{token, user}` |

## Profil (user)

| Method & path | Fungsi |
|---|---|
| `GET /me` | Profil + data konsumen |
| `PUT /me` | Update nama/username/password (menu Update User & Password) |

## Produk (publik baca)

| Method & path | Fungsi |
|---|---|
| `GET /products` | Daftar produk `aktif=1` (fallback offline app: `lib/data/products.dart`) |

## Ongkir (user) — proxy RajaOngkir

| Method & path | Body/Query | Fungsi |
|---|---|---|
| `GET /shipping/provinces` | - | Daftar provinsi (cache 24 jam) |
| `GET /shipping/cities?provinceId=` | `?provinceId=id provinsi` | Daftar kota/kabupaten (cache 24 jam) |
| `GET /shipping/districts?cityId=` | `?cityId=id kota` | Daftar kecamatan (cache 24 jam); ID ini dipakai sebagai `destinationId` |
| `GET /shipping/destinations?q=` | `?q=nama daerah` | Cari ID tujuan level sub-district (cache backend untuk hemat kuota) |
| `POST /shipping/cost` | `{destinationId, items:[{produkId, qty}]}` | `{beratGram, options[]}`: `kode`, `layanan`, `deskripsi`, `tarif`, `etd`. Fallback: `lib/data/shipping.dart` (label "perkiraan") |

## Pesanan (user)

| Method & path | Body | Fungsi |
|---|---|---|
| `GET /addresses` / `POST /addresses` / `PUT /addresses/:id` | user | Alamat tersimpan (nama, telepon, alamat, `destinationId`+label kecamatan, `utama`). Alamat pertama otomatis utama; batas 20 |
| `POST /orders` | `{items:[{produkId, qty}], destinationId, tujuanLabel, kurir, layanan, alamat, metode}` | Server hitung ulang harga/stok/ongkir; `kurir`+`layanan` = `kode`+`layanan` persis dari `/shipping/cost`; tulis `jual`+`detailjual` satu transaksi; kurangi stok; metode `midtrans` → buat Snap → `{pesanan, redirectUrl}` |
| `GET /orders` | — | History belanja user (terbaru dulu) |
| `GET /orders/:id` | — | Detail + data nota |
| `POST /orders/:id/proof` | multipart `file` | Upload bukti bayar: hanya gambar, ≤2 MB, hanya pemilik → status `menunggu_verifikasi`, simpan data URL di `jual.bukti_url` |

## Pembayaran

| Method & path | Fungsi |
|---|---|
| `GET /payments/midtrans/selesai` | Halaman HTML "kembali ke aplikasi" — dibuka browser setelah user selesai bayar di Snap (dikirim sebagai `callbacks.finish`). Status asli tetap dari webhook |
| `POST /payments/midtrans/notify` | Webhook Midtrans (publik). Verifikasi signature SHA512(order_id+status_code+gross_amount+ServerKey). Idempoten. Map status: settlement/capture→`diproses`, pending→tetap, deny/cancel/failure→`dibatalkan`, expire→`kedaluwarsa`+restock |

## Admin (role dicek di backend)

| Method & path | Fungsi |
|---|---|
| `POST /admin/products` | Tambah produk |
| `PUT /admin/products/:id` | Ubah produk |
| `DELETE /admin/products/:id` | Hapus produk (soft delete `aktif=0`) |
| `GET /admin/customers` | Daftar konsumen + agregat jumlah pesanan & total belanja |
| `GET /admin/reports/global` | Semua `jual`+`detailjual` + total pendapatan (`diproses`/`selesai`) |
| `GET /admin/reports/periodic?from=&to=` | Sama, filter rentang tanggal (`YYYY-MM-DD`) |

## Konfigurasi (`backend/.dev.vars` / `wrangler secret put`)

`TURSO_DATABASE_URL`, `TURSO_AUTH_TOKEN`, `JWT_SECRET`, `GOOGLE_CLIENT_ID`, `RAJAONGKIR_API_KEY`, `RAJAONGKIR_BASE_URL`, `ORIGIN_DESTINATION_ID`, `MIDTRANS_SERVER_KEY`, `MIDTRANS_CLIENT_KEY`, `MIDTRANS_IS_PRODUCTION=false`, `ADMIN_SEED_PASSWORD`. Template: `backend/.dev.vars.example`.
