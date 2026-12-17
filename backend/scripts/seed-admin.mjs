// Seed akun admin: baca backend/.dev.vars, hash ADMIN_SEED_PASSWORD (PBKDF2-SHA256),
// lalu upsert ke tabel user. Jalankan setelah migrasi.
import { readFileSync } from 'node:fs';
import { pbkdf2Sync, randomBytes } from 'node:crypto';
import { createClient } from '@libsql/client';

// Format hash yang sama dipakai verifikasi di src/lib/password.ts (Fase 7).
const ITERATIONS = 100000;

const vars = Object.fromEntries(
  readFileSync(new URL('../.dev.vars', import.meta.url), 'utf8')
    .split(/\r?\n/)
    .filter((l) => l.includes('=') && !l.trim().startsWith('#'))
    .map((l) => [l.slice(0, l.indexOf('=')).trim(), l.slice(l.indexOf('=') + 1).trim()]),
);

const password = vars.ADMIN_SEED_PASSWORD;
if (!password) {
  console.error('ADMIN_SEED_PASSWORD belum diisi di backend/.dev.vars');
  process.exit(1);
}
if (!vars.TURSO_DATABASE_URL || !vars.TURSO_AUTH_TOKEN) {
  console.error('TURSO_DATABASE_URL / TURSO_AUTH_TOKEN belum diisi di backend/.dev.vars');
  process.exit(1);
}

const salt = randomBytes(16);
const hash = pbkdf2Sync(password, salt, ITERATIONS, 32, 'sha256');
const passwordHash = `pbkdf2_sha256$${ITERATIONS}$${salt.toString('base64')}$${hash.toString('base64')}`;

const db = createClient({ url: vars.TURSO_DATABASE_URL, authToken: vars.TURSO_AUTH_TOKEN });
await db.execute({
  sql: `INSERT INTO user (nama, username, password_hash, role, provider)
        VALUES ('Admin WarungKuh', 'admin', ?, 'admin', 'local')
        ON CONFLICT(username) DO UPDATE SET password_hash = excluded.password_hash`,
  args: [passwordHash],
});
console.log('Akun admin tersimpan (username: admin).');
