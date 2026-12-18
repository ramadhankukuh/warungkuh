# RasaLoka

Aplikasi pemesanan oleh-oleh khas Semarang (Flutter). Outlet berada di
Jl. Imam Bonjol No. 207, Pendrikan Kidul, Semarang Tengah (kampus UDINUS) —
titik asal pengiriman. Logo dan gambar produk disimpan sebagai aset lokal
sehingga aplikasi tetap jalan tanpa internet.

## Menjalankan aplikasi

```powershell
flutter pub get
flutter run
```

Mode penuh (database + ongkir + pembayaran) lewat backend:

```powershell
flutter run --dart-define=API_BASE_URL=https://warungkuh-backend.kuhxcode.workers.dev
```

## Membuat APK untuk dibagikan

```powershell
flutter build apk --release --dart-define=API_BASE_URL=https://warungkuh-backend.kuhxcode.workers.dev
```

File hasil build berada di:

```text
build\app\outputs\flutter-apk\app-release.apk
```

Salin file tersebut ke HP Android, buka file APK, lalu izinkan instalasi dari
sumber ini jika diminta. Folder `assets` tidak perlu dibagikan terpisah karena
semua aset sudah dikompilasi ke dalam APK.

## Aset lokal

- Logo: `assets/logo.png`
- Gambar produk: `assets/products/`

Jika menambahkan gambar baru, daftarkan folder atau file tersebut di bagian
`flutter.assets` pada `pubspec.yaml`, kemudian jalankan `flutter pub get` dan
build ulang.

## Kredit gambar produk

Foto produk berasal dari Wikimedia Commons (di-crop, penggunaan bebas dengan
atribusi). Atribusi diperiksa langsung dari metadata berkas di Commons:

| File | Sumber | Lisensi | Fotografer |
|---|---|---|---|
| `lumpia_semarang.jpg` | [Loenpia Semarang](https://commons.wikimedia.org/wiki/File:Loenpia_Semarang.JPG) | CC BY-SA 3.0 | Midori |
| `bandeng_presto.jpg` | [Bandeng Presto Asli](https://commons.wikimedia.org/wiki/File:Bandeng_Presto_Asli.jpg) | CC BY-SA 4.0 | Ari Suryajaya |
| `tahu_bakso.jpg` | [Tahu bakso](https://commons.wikimedia.org/wiki/File:Tahu_bakso.jpg) | CC BY-SA 4.0 | Irhanz |
| `wingko_babat.jpg` | [6. Wingko Babat 1](https://commons.wikimedia.org/wiki/File:6._Wingko_Babat_1.jpg) | CC BY-SA 4.0 | Danangtrihartanto |
| `wedang_rempah.jpg` | [Wedang Jahe](https://commons.wikimedia.org/wiki/File:Wedang_Jahe.jpg) | CC BY-SA 4.0 | Gunawan Kartapranata |
