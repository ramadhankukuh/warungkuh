// Test lib Midtrans: jalankan dengan `npm test` (node --test + strip types).
import assert from 'node:assert/strict';
import test from 'node:test';
import { createHash } from 'node:crypto';

import { petakanStatusMidtrans, verifikasiSignature } from '../src/lib/midtrans.ts';

test('verifikasiSignature: cocok hash SHA512, tolak signature salah', async () => {
  const serverKey = 'SB-Mid-server-tes';
  const orderId = 'RL-2026-0001-1766123456789';
  const statusCode = '200';
  const grossAmount = '14000';
  const benar = createHash('sha512')
    .update(orderId + statusCode + grossAmount + serverKey)
    .digest('hex');
  assert.equal(await verifikasiSignature(serverKey, orderId, statusCode, grossAmount, benar), true);
  assert.equal(
    await verifikasiSignature(serverKey, orderId, statusCode, grossAmount, 'deadbeef'),
    false,
  );
  assert.equal(await verifikasiSignature(serverKey, orderId, statusCode, grossAmount, ''), false);
});

test('petakanStatusMidtrans: alur settlement/pending/deny/expire', () => {
  assert.equal(petakanStatusMidtrans('settlement', ''), 'diproses');
  assert.equal(petakanStatusMidtrans('capture', 'accept'), 'diproses');
  assert.equal(petakanStatusMidtrans('capture', 'challenge'), 'menunggu_verifikasi');
  assert.equal(petakanStatusMidtrans('pending', ''), 'menunggu_bayar');
  assert.equal(petakanStatusMidtrans('deny', ''), 'dibatalkan');
  assert.equal(petakanStatusMidtrans('cancel', ''), 'dibatalkan');
  assert.equal(petakanStatusMidtrans('expire', ''), 'kedaluwarsa');
  assert.equal(petakanStatusMidtrans('status-aneh', ''), null);
});
