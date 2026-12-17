import { Hono } from 'hono';
import { getDb } from '../db';
import type { AppEnv } from '../lib/auth';
import { requireAuth } from '../lib/auth';
import { hashPassword, verifyPassword } from '../lib/password';
import { signJwt } from '../lib/jwt';

const auth = new Hono<AppEnv>();

const kolomUser = 'id, nama, username, email, role, provider, foto_url';

function bersih(body: unknown): { nama?: string; username?: string; password?: string } {
  if (!body || typeof body !== 'object') return {};
  const b = body as Record<string, unknown>;
  return {
    nama: typeof b.nama === 'string' ? b.nama : undefined,
    username: typeof b.username === 'string' ? b.username : undefined,
    password: typeof b.password === 'string' ? b.password : undefined,
  };
}

function validUsername(u: string): boolean {
  return u.length >= 3 && !/\s/.test(u);
}

// Daftar akun baru + baris konsumen kosong.
auth.post('/register', async (c) => {
  const b = bersih(await c.req.json().catch(() => null));
  const nama = (b.nama ?? '').trim();
  const username = (b.username ?? '').trim();
  const password = b.password ?? '';
  if (nama.length < 3) return c.json({ error: 'Nama lengkap minimal 3 karakter' }, 400);
  if (!validUsername(username)) {
    return c.json({ error: 'Username minimal 3 karakter dan tanpa spasi' }, 400);
  }
  if (password.length < 6) return c.json({ error: 'Password minimal 6 karakter' }, 400);

  const db = getDb(c.env);
  const ada = await db.execute({
    sql: 'SELECT id FROM user WHERE username = ?',
    args: [username],
  });
  if (ada.rows.length > 0) return c.json({ error: 'Username sudah dipakai' }, 409);

  const hash = await hashPassword(password);
  const buat = await db.execute({
    sql: `INSERT INTO user (nama, username, password_hash, role, provider)
          VALUES (?, ?, ?, 'konsumen', 'local')`,
    args: [nama, username, hash],
  });
  await db.execute({
    sql: 'INSERT INTO konsumen (user_id) VALUES (?)',
    args: [Number(buat.lastInsertRowid ?? 0)],
  });
  const hasil = await db.execute({
    sql: `SELECT ${kolomUser} FROM user WHERE id = ?`,
    args: [Number(buat.lastInsertRowid ?? 0)],
  });
  return c.json({ user: hasil.rows[0] }, 201);
});

auth.post('/login', async (c) => {
  const b = bersih(await c.req.json().catch(() => null));
  const username = (b.username ?? '').trim();
  const password = b.password ?? '';
  if (!username || !password) {
    return c.json({ error: 'Username dan password wajib diisi' }, 400);
  }

  const db = getDb(c.env);
  const { rows } = await db.execute({
    sql: `SELECT ${kolomUser}, password_hash FROM user
           WHERE username = ? AND provider = 'local'`,
    args: [username],
  });
  const user = rows[0];
  const ok = user && (await verifyPassword(password, String(user.password_hash ?? '')));
  if (!user || !ok) return c.json({ error: 'Username atau password salah' }, 401);

  delete (user as Record<string, unknown>).password_hash;
  const token = await signJwt(
    { sub: user.id as number, role: user.role as string },
    c.env.JWT_SECRET,
  );
  return c.json({ token, user });
});

auth.get('/me', requireAuth, async (c) => {
  const db = getDb(c.env);
  const { rows } = await db.execute({
    sql: `SELECT ${kolomUser} FROM user WHERE id = ?`,
    args: [c.get('user').sub],
  });
  if (rows.length === 0) return c.json({ error: 'User tidak ditemukan' }, 404);
  return c.json({ user: rows[0] });
});

// Update User & Password (menu pojok kanan atas).
auth.put('/me', requireAuth, async (c) => {
  const b = bersih(await c.req.json().catch(() => null));
  const set: string[] = [];
  const args: Array<string | number> = [];
  if (b.nama != null && b.nama.trim().length >= 3) {
    set.push('nama = ?');
    args.push(b.nama.trim());
  }
  if (b.username != null) {
    const u = b.username.trim();
    if (!validUsername(u)) {
      return c.json({ error: 'Username minimal 3 karakter dan tanpa spasi' }, 400);
    }
    set.push('username = ?');
    args.push(u);
  }
  if (b.password != null) {
    if (b.password.length < 6) {
      return c.json({ error: 'Password minimal 6 karakter' }, 400);
    }
    set.push('password_hash = ?');
    args.push(await hashPassword(b.password));
  }
  if (set.length === 0) return c.json({ error: 'Tidak ada perubahan' }, 400);

  args.push(c.get('user').sub);
  const db = getDb(c.env);
  try {
    await db.execute({
      sql: `UPDATE user SET ${set.join(', ')} WHERE id = ?`,
      args,
    });
  } catch {
    return c.json({ error: 'Username sudah dipakai' }, 409);
  }
  const { rows } = await db.execute({
    sql: `SELECT ${kolomUser} FROM user WHERE id = ?`,
    args: [c.get('user').sub],
  });
  return c.json({ user: rows[0] });
});

export default auth;
