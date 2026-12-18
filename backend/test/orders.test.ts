import test from 'node:test';
import assert from 'node:assert/strict';
import { ongkirLokal } from '../src/lib/tarif-lokal.ts';
import { namaKurir } from '../src/lib/rajaongkir.ts';
import { buatInvoice, prefixInvoice } from '../src/lib/invoice.ts';
import {
  DETIK_TAHAP,
  parseWaktuDb,
  simulasiPengiriman,
} from '../src/lib/pengiriman.ts';
import {
  bytesKeDataUrl,
  dataUrlKeBytes,
  deteksiGambar,
  hashTeks,
} from '../src/lib/gambar.ts';

test('ongkir lokal: paket + faktor jarak tujuan', () => {
  assert.equal(ongkirLokal('reguler', 'Semarang Tengah'), 5000);
  assert.equal(ongkirLokal('reguler', 'Mranggen, Demak'), 11000);
  assert.equal(ongkirLokal('ekspres', 'Pedurungan, Semarang'), 12500);
  assert.equal(ongkirLokal('ambil', 'Semua saja'), 0);
  assert.equal(ongkirLokal('reguler', 'Jakarta Selatan'), null); // tujuan tak dikenal
  assert.equal(ongkirLokal('same-day', 'Mranggen, Demak'), null); // paket tak dikenal
});

test('nama kurir: nama panjang RajaOngkir diringkas untuk nota/admin', () => {
  assert.equal(namaKurir('jne', 'Jalur Nugraha Ekakurir (JNE)'), 'JNE');
  assert.equal(namaKurir('jnt', 'J&T Express'), 'J&T');
  assert.equal(namaKurir('sicepat', 'SiCepat Express'), 'SiCepat');
  assert.equal(namaKurir('wahana', 'Wahana'), 'Wahana');
  // Kode tak dikenal memakai nama dari API.
  assert.equal(namaKurir('pos', 'POS Indonesia'), 'POS Indonesia');
});

test('invoice: RL + tanggal (WIB) + urutan harian', () => {
  // 18 Des 2026 12:00 WIB = 05:00 UTC.
  const siang = new Date('2026-12-18T05:00:00Z');
  assert.equal(prefixInvoice(siang), 'RL181226');
  assert.equal(buatInvoice(siang, 1), 'RL1812261');
  assert.equal(buatInvoice(siang, 12), 'RL18122612');
  // 18 Des 2026 01:00 WIB (masih 17 Des di UTC) tetap tanggal 18.
  const diniHari = new Date('2026-12-17T18:00:00Z');
  assert.equal(prefixInvoice(diniHari), 'RL181226');
});

test('simulasi pengiriman: tahap maju sesuai waktu sejak diserahkan', () => {
  // Total durasi simulasi 1 menit (60 detik).
  assert.equal(DETIK_TAHAP[0], 0);
  assert.equal(DETIK_TAHAP[DETIK_TAHAP.length - 1], 60);
  const dikirim = '2026-12-18 10:00:00';
  const pada = (detik: number) =>
    new Date(parseWaktuDb(dikirim) + detik * 1000);

  // Ambil di warung / belum dikirim -> tidak ada simulasi.
  assert.equal(simulasiPengiriman('diproses', null, null), null);
  assert.equal(simulasiPengiriman('diproses', 'jne', null), null);

  const t1 = simulasiPengiriman('diproses', 'jne', dikirim, pada(0));
  assert.equal(t1?.tahap, 1);
  assert.match(t1?.detail ?? '', /kurir jne/i);
  assert.equal(t1?.selesai, false);

  const t2 = simulasiPengiriman('diproses', 'jne', dikirim, pada(DETIK_TAHAP[1]));
  assert.equal(t2?.tahap, 2);
  assert.equal(t2?.label, 'Dalam pengiriman');

  const t3 = simulasiPengiriman('diproses', 'jne', dikirim, pada(DETIK_TAHAP[2]));
  assert.equal(t3?.tahap, 3);
  assert.equal(t3?.label, 'Tiba di tujuan');

  const t4 = simulasiPengiriman('diproses', 'jne', dikirim, pada(DETIK_TAHAP[3]));
  assert.equal(t4?.tahap, 4);
  assert.equal(t4?.label, 'Selesai');
  assert.equal(t4?.selesai, true);

  // Status selesai tetap menampilkan tahap akhir.
  const akhir = simulasiPengiriman('selesai', 'jne', dikirim, pada(1));
  assert.equal(akhir?.tahap, 4);
  assert.equal(akhir?.selesai, true);
});

test('gambar: deteksi dari magic bytes + data URL bolak-balik', () => {
  const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]);
  const png = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 1]);
  const webp = new Uint8Array([
    0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50, 1,
  ]);
  assert.equal(deteksiGambar(jpeg), 'image/jpeg');
  assert.equal(deteksiGambar(png), 'image/png');
  assert.equal(deteksiGambar(webp), 'image/webp');
  assert.equal(deteksiGambar(new Uint8Array([1, 2, 3, 4])), null);

  const dataUrl = bytesKeDataUrl('image/jpeg', jpeg);
  assert.match(dataUrl, /^data:image\/jpeg;base64,/);
  const kembali = dataUrlKeBytes(dataUrl);
  assert.equal(kembali?.mime, 'image/jpeg');
  assert.deepEqual(Array.from(kembali?.bytes ?? []), Array.from(jpeg));
  assert.equal(dataUrlKeBytes('data:text/plain;base64,QQ=='), null);
  assert.notEqual(hashTeks(dataUrl), hashTeks(`${dataUrl}x`));
});
