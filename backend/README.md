# Backend WarungKuh (Cloudflare Workers + Hono + Turso)

1. Salin `.dev.vars.example` menjadi `.dev.vars`, lalu isi semua nilai (jangan di-commit).
2. `npm install`
3. Jalankan migrasi berurutan:
   - `turso db shell <nama-db> < migrations/001_init.sql`
   - `turso db shell <nama-db> < migrations/002_seed.sql`
   - `turso db shell <nama-db> < migrations/003_hapus_provider_facebook.sql`
4. Buat akun admin (hash password dari `.dev.vars`): `npm run seed:admin`
5. Jalankan lokal: `npx wrangler dev` (default port 8787).
6. Deploy: `npx wrangler deploy`, lalu set tiap secret dengan `npx wrangler secret put <NAMA>`.
