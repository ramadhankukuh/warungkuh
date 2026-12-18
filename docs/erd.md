# ERD WarungKuh POS (Turso / libSQL)

Sumber kebenaran skema: `backend/migrations/001_init.sql`. Uang integer rupiah, waktu ISO-8601 UTC.

```
user 1 ──── 1 konsumen 1 ──── N jual 1 ──── N detailjual
                                     N ──── 1 produk
```

## Tabel

| Tabel | Fungsi | Kolom kunci |
|---|---|---|
| `user` | Semua akun (admin & konsumen, lokal & Google) | `id` PK, `username` UNIQUE, `email` UNIQUE, `password_hash` (null utk sosial), `role` (`admin`/`konsumen`), `provider` (`local`/`google`, nilai lama `facebook` tetap di CHECK untuk kompatibilitas DB), `provider_id`, `UNIQUE(provider, provider_id)` |
| `konsumen` | Data pemesan (1:1 dengan user role konsumen) | `id` PK, `user_id` UNIQUE FK→user ON DELETE CASCADE, `telepon`, `alamat`, `destination_id` (RajaOngkir), `destination_label` |
| `produk` | Katalog warung | `id` TEXT PK (`p1`..), `nama`, `harga`, `stok`, `berat_gram` (wajib utk ongkir), `gambar`, `aktif` (soft delete) |
| `jual` | Header transaksi / nota | `id` PK, `invoice` UNIQUE (`WK-<tahun>-<urut>`), `konsumen_id` FK→konsumen, `subtotal`, `ongkir`, `total`, `kurir`, `layanan`, `etd`, `tujuan_id/label`, `alamat`, `metode` (`midtrans`/`transfer`/`cod`), `status` (lih. bawah), `midtrans_order_id` UNIQUE, `snap_token`, `redirect_url`, `bukti_url` (data URL bukti bayar) |
| `detailjual` | Item per transaksi (snapshot) | `id` PK, `jual_id` FK→jual ON DELETE CASCADE, `produk_id` FK→produk, `nama`+`harga` snapshot saat transaksi, `qty`, `total` |

## Status `jual`

`menunggu_bayar` → `menunggu_verifikasi` (transfer + bukti diunggah) → `diproses` → `selesai`.
Jalur gagal: `dibatalkan` (deny/cancel), `kedaluwarsa` (expire Midtrans; stok dikembalikan webhook).

## Relasi penting

- Server menghitung ulang subtotal/ongkir/total dari `produk` + RajaOngkir saat `POST /orders` — angka dari klien tidak dipercaya.
- `jual` + `detailjual` ditulis dalam satu transaksi (`db.batch`).
- Laporan admin: agregasi `jual` JOIN `detailjual`; `pendapatan` hanya status `diproses`/`selesai`.
