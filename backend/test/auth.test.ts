// Test kecil lib auth: jalankan dengan `npm test` (node --test + strip types).
import assert from 'node:assert/strict';
import test from 'node:test';

import { hashPassword, verifyPassword } from '../src/lib/password.ts';
import { signJwt, verifyJwt } from '../src/lib/jwt.ts';

test('hash & verifikasi password PBKDF2', async () => {
  const h = await hashPassword('rahasia123');
  assert.match(h, /^pbkdf2_sha256\$/);
  assert.equal(await verifyPassword('rahasia123', h), true);
  assert.equal(await verifyPassword('salah', h), false);
  assert.equal(await verifyPassword('rahasia123', 'format-salah'), false);
});

test('JWT: roundtrip, secret salah, kedaluwarsa', async () => {
  const t = await signJwt({ sub: 1, role: 'admin' }, 'rahasia', 3600);
  const p = await verifyJwt(t, 'rahasia');
  assert.equal(p?.sub, 1);
  assert.equal(p?.role, 'admin');
  assert.equal(await verifyJwt(t, 'secret-lain'), null);
  const expired = await signJwt({ sub: 1 }, 'rahasia', -10);
  assert.equal(await verifyJwt(expired, 'rahasia'), null);
  assert.equal(await verifyJwt('bukan-token', 'rahasia'), null);
});
