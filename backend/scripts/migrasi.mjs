// Jalankan migrasi SQL di backend/migrations ke Turso sesuai urutan nama file.
// Pakai: node scripts/migrasi.mjs   (baca kredensial dari backend/.dev.vars)
import { readFileSync, readdirSync } from 'node:fs';
import { createClient } from '@libsql/client';

const vars = Object.fromEntries(
  readFileSync(new URL('../.dev.vars', import.meta.url), 'utf8')
    .split(/\r?\n/)
    .filter((l) => l.includes('=') && !l.trim().startsWith('#'))
    .map((l) => [l.slice(0, l.indexOf('=')).trim(), l.slice(l.indexOf('=') + 1).trim()]),
);

if (!vars.TURSO_DATABASE_URL || !vars.TURSO_AUTH_TOKEN) {
  console.error('TURSO_DATABASE_URL / TURSO_AUTH_TOKEN belum diisi di backend/.dev.vars');
  process.exit(1);
}

const db = createClient({ url: vars.TURSO_DATABASE_URL, authToken: vars.TURSO_AUTH_TOKEN });

const files = readdirSync(new URL('../migrations', import.meta.url))
  .filter((f) => f.endsWith('.sql'))
  .sort();

for (const f of files) {
  const sql = readFileSync(new URL(`../migrations/${f}`, import.meta.url), 'utf8');
  try {
    await db.executeMultiple(sql);
    console.log(`OK  ${f}`);
  } catch (e) {
    console.error(`GAGAL ${f}: ${e.message}`);
    process.exit(1);
  }
}

const t = await db.execute("SELECT name FROM sqlite_master WHERE type='table' ORDER BY name");
console.log('Tabel:', t.rows.map((r) => r.name).join(', '));
