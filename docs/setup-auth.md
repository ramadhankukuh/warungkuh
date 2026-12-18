# Setup Login Google (prasyarat manusia)

Nilai client ID **tidak boleh dikarang** — ikuti langkah ini pakai akunmu sendiri. Selesaikan **sebelum** build APK final.

> Urutan penting: **ganti `applicationId` dulu** (Fase 13, di `android/app/build.gradle.kts` + namespace) karena konfigurasi Google terikat ke package name. Kalau package name berubah, semua langkah di bawah harus diulang.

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
4. Isi `GOOGLE_CLIENT_ID` di `backend/.dev.vars` (salin dari `.dev.vars.example`), lalu push ke Workers bila perlu:
   ```
   npx wrangler secret put GOOGLE_CLIENT_ID
   npx wrangler deploy
   ```
5. Alur: app minta ID token (`serverClientId` = Web client) → `POST /auth/google` → server verifikasi JWKS + `aud` + `iss` + `exp` → akun `provider='google'`.

> Catatan keamanan: Android client harus berada di **project Google Cloud yang sama** dengan Web client (`GOOGLE_CLIENT_ID`). Bila Web client ID diganti, update secret `GOOGLE_CLIENT_ID` di Workers dan deploy; APK tidak perlu di-build ulang karena client ID diambil dari `GET /auth/config`.

## Halaman legal (opsional)

Privacy Policy HTML bawaan backend tetap tersedia untuk keperluan pendaftaran aplikasi/OAuth:
- `https://warungkuh-backend.kuhxcode.workers.dev/legal/privacy`
- `https://warungkuh-backend.kuhxcode.workers.dev/legal/data-deletion`

## SHA-1 (mesin ini, debug keystore)

- **Google (SHA-1 hex)**: `D2:EE:F4:7B:2D:47:BE:D4:85:47:A6:58:A8:18:76:68:D8:80:DB:6E`
  Dipakai saat membuat **OAuth client Android** (debug + release APK yang masih ditandatangani debug key).
- Certificate DN: `C=US, O=Android, CN=Android Debug` (V2 signer SHA-1 digest di atas).

Ulang kalau ganti komputer atau buat release keystore sendiri:
`keytool` ada di `C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe`.

## Checklist cepat

- [x] `applicationId` sudah final: **`id.web.kuh.rasaloka`** (Fase 13; rebrand tampilan ke "RasaLoka" menyusul, ID ini tidak berubah lagi)
- [ ] OAuth client Android (SHA-1 debug + release) dibuat di project yang sama dengan Web client
- [ ] Web client ID terisi di `backend/.dev.vars` + secret `GOOGLE_CLIENT_ID` di Workers (app ambil otomatis dari `GET /auth/config`; `--dart-define=GOOGLE_SERVER_CLIENT_ID` opsional)
- [ ] Akun Google penguji terdaftar sebagai Test user di OAuth consent screen
- [ ] Build APK: `flutter build apk --release --dart-define=API_BASE_URL=https://warungkuh-backend.kuhxcode.workers.dev`
