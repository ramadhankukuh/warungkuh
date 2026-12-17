import test from 'node:test';
import assert from 'node:assert/strict';
import { ongkirLokal } from '../src/lib/tarif-lokal.ts';

test('ongkir lokal: paket + faktor jarak tujuan', () => {
  assert.equal(ongkirLokal('reguler', 'Mranggen, Demak'), 5000);
  assert.equal(ongkirLokal('reguler', 'Pedurungan, Semarang'), 8500);
  assert.equal(ongkirLokal('ekspres', 'Pedurungan, Semarang'), 12500);
  assert.equal(ongkirLokal('ambil', 'Semua saja'), 0);
  assert.equal(ongkirLokal('reguler', 'Jakarta Selatan'), null); // tujuan tak dikenal
  assert.equal(ongkirLokal('same-day', 'Mranggen, Demak'), null); // paket tak dikenal
});
