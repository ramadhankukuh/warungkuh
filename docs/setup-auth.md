# Setup Login Google & Facebook (prasyarat manusia)

Nilai client ID / app ID **tidak boleh dikarang** — ikuti langkah ini pakai akunmu sendiri. Selesaikan **sebelum** fase build APK.

> Urutan penting: **ganti `applicationId` dulu** (Fase 13, di `android/app/build.gradle.kts` + namespace) karena konfigurasi Google/Facebook terikat ke package name. Kalau package name berubah, semua langkah di bawah harus diulang.

## Google Sign-In

1. Buka [Google Cloud Console](https://console.cloud.google.com/) → buat project (mis. `warungkuh`).
2. **OAuth consent screen**: External, isi nama app, email developer. Status Testing cukup untuk demo (tambahkan akun penguji sebagai Test user).
3. **Credentials → Create OAuth client ID**:
   - Tipe **Web application** → ini jadi `GOOGLE_CLIENT_ID` di `backend/.dev.vars`.
     App mengambil client ID ini otomatis dari `GET /auth/config`, jadi tidak wajib
     `--dart-define`; opsional override saat build/run:
     ```
     flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8787 --dart-define=GOOGLE_SERVER_CLIENT_ID=<web-client-id>.apps.googleusercontent.com
     ```
   - Tipe **Android** → isi package name (= `applicationId`) + **SHA-1** debug (`cd android; ./gradlew signingReport`) dan SHA-1 release.
4. Isi `GOOGLE_CLIENT_ID` di `backend/.dev.vars.example` → salin ke `.dev.vars`.
5. Alur: app minta ID token (`serverClientId` = Web client) → `POST /auth/google` → server verifikasi JWKS + `aud` + `iss` + `exp` → akun `provider='google'`.

## Facebook Login

> Semua nilai didapat dari dashboard [developers.facebook.com/apps](https://developers.facebook.com/apps) (jangan dikarang).

1. **Create App** → pilih use case **"Authenticate and request data from users with Facebook Login"** (atau tipe Consumer bila tampil pilihan lama).
2. Di **App Settings → Basic** catat:
   - **App ID** (angka) → `facebook_app_id` (strings.xml) **dan** `FACEBOOK_APP_ID` (backend/.dev.vars)
   - **App Secret** (klik Show) → `FACEBOOK_APP_SECRET` (backend/.dev.vars, **rahasia** — jangan commit)
3. **Client Token**: **App Settings → Advanced → Security → Client token** (di UI lama: bagian bawah Basic) → `facebook_client_token` (strings.xml). Ini publik (dipasang di APK), bukan rahasia.
4. **Add Platform → Android** (di App Settings → Basic), isi:
   - Google Play package name: `id.web.kuh.rasaloka`
   - Class name: `id.web.kuh.rasaloka.MainActivity`
   - Key hash: `0u70ey1HvtSFR6ZYqBh2aNiA224=` (debug keystore; APK release saat ini juga ditandatangani debug key — lihat bagian bawah)
5. Produk **Facebook Login**: tambahkan dari dashboard (Add Product / Use cases) lalu **Settings** → aktifkan **Client OAuth Login** dan **Web OAuth Login** / **Login with the Facebook app** (setelan default biasanya sudah benar untuk Android).
6. **App Mode Live**: ubah toggle **Development → Live** di toolbar dashboard. Syarat yang harus dilengkapi di **Settings → Basic**: ikon app, kategori, email kontak, App Domains, **Privacy Policy URL** dan **User Data Deletion URL** (boleh pakai halaman bawaan backend):
   - `https://warungkuh-backend.kuhxcode.workers.dev/legal/privacy`
   - `https://warungkuh-backend.kuhxcode.workers.dev/legal/data-deletion`

   Di mode Live, akun umum bisa login karena app hanya meminta izin `public_profile` (tanpa App Review izin `email`; email akun Facebook jadi opsional/null). Tetap disarankan menambah akun penguji sebagai Tester bila ingin memakai izin tambahan.
7. Isi `android/app/src/main/res/values/strings.xml` (3 nilai):
   ```xml
   <string name="facebook_app_id">APP_ID_DARI_META</string>
   <string name="facebook_client_token">CLIENT_TOKEN_DARI_META</string>
   <string name="fb_login_protocol_scheme">fbAPP_ID_DARI_META</string>
   ```
   Contoh: App ID `1234567890` → `fb_login_protocol_scheme` = `fb1234567890`.
8. Isi `FACEBOOK_APP_ID` + `FACEBOOK_APP_SECRET` di `backend/.dev.vars`, lalu push ke Workers:
   ```
   npx wrangler secret put FACEBOOK_APP_ID
   npx wrangler secret put FACEBOOK_APP_SECRET
   ```
9. Build APK ulang (setelah strings.xml diisi):
   ```
   flutter build apk --release --dart-define=API_BASE_URL=https://warungkuh-backend.kuhxcode.workers.dev
   ```
   (APK sebelumnya berisi placeholder `facebook_app_id=0` → login Facebook gagal/MissingPluginException.)
10. Alur: app minta access token → `POST /auth/facebook` → server cek `debug_token` dengan app token (`APP_ID|APP_SECRET`) → ambil profil `/me` → akun `provider='facebook'`.

## SHA-1 / key hash (mesin ini, debug keystore)

- **Google (SHA-1 hex)**: `D2:EE:F4:7B:2D:47:BE:D4:85:47:A6:58:A8:18:76:68:D8:80:DB:6E`
  Dipakai saat membuat **OAuth client Android** (debug + release APK yang masih ditandatangani debug key).
- **Facebook (key hash Base64)**: `0u70ey1HvtSFR6ZYqBh2aNiA224=`
  Tempel di Facebook for Developers → platform Android → **Key Hashes**.

Ulang kalau ganti komputer atau buat release keystore sendiri:
`keytool` ada di `C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe`.

## Checklist cepat

- [x] `applicationId` sudah final: **`id.web.kuh.rasaloka`** (Fase 13; rebrand tampilan ke "RasaLoka" menyusul, ID ini tidak berubah lagi)
- [ ] OAuth client Android (SHA-1 debug + release) dibuat
- [ ] Web client ID terisi di `backend/.dev.vars` (app ambil otomatis dari `GET /auth/config`; `--dart-define=GOOGLE_SERVER_CLIENT_ID` opsional)
- [ ] Facebook App ID + Client Token terisi di `strings.xml` (+ `fb_login_protocol_scheme` = `fb<App ID>`)
- [ ] Facebook App ID + App Secret terisi di `backend/.dev.vars` + di-push via `wrangler secret put`
- [ ] App Mode Meta sudah **Live** (atau akun penguji ditambahkan sebagai Tester) — Privacy Policy URL + User Data Deletion URL pakai halaman `/legal/*` backend
