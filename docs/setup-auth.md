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

1. Buka [developers.facebook.com](https://developers.facebook.com/) → **Create App** (tipe Consumer).
2. Tambahkan produk **Facebook Login**.
3. Settings → Basic: catat **App ID** dan **Client Token**.
4. Isi **platform Android**: package name (= `applicationId`), class name (`id.web.kuh.rasaloka.MainActivity`), dan **Key Hashes**:
   - Debug: `keytool -exportcert -alias androiddebugkey -keystore %USERPROFILE%\.android\debug.keystore | openssl sha1 -binary | openssl base64` (butuh OpenSSL terpasang).
5. Isi `android/app/src/main/res/values/strings.xml` (ganti placeholder `0` / `GANTI_CLIENT_TOKEN`).
6. Isi `FACEBOOK_APP_ID` + `FACEBOOK_APP_SECRET` di `backend/.dev.vars`.
7. **Selama app berstatus Development, hanya role (admin/developer/tester) yang bisa login.** Tambahkan akun dosen/penguji sebagai tester di Roles, atau siapkan fallback login Google + lokal untuk demo.
8. Alur: app minta access token → `POST /auth/facebook` → server cek `debug_token` dengan app token → ambil profil `/me` → akun `provider='facebook'`.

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
- [ ] Facebook App ID + Client Token terisi di `strings.xml`
- [ ] Facebook App ID + App Secret terisi di `backend/.dev.vars`
- [ ] Akun dosen/penguji ditambahkan sebagai tester Facebook (bila app masih Development)
