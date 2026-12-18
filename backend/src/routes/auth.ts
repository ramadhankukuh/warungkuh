import { Hono, type Context } from 'hono';
import { getDb } from '../db';
import type { FacebookProfile } from '../lib/facebook';
import { getFacebookProfile } from '../lib/facebook';
import type { GoogleClaims } from '../lib/google';
import { verifyGoogleIdToken } from '../lib/google';
import type { AppEnv } from '../lib/auth';
import { requireAuth } from '../lib/auth';
import { hashPassword, verifyPassword } from '../lib/password';
import { signJwt } from '../lib/jwt';

const auth = new Hono<AppEnv>();

// Konfigurasi publik untuk klien (client ID Google memang publik, bukan rahasia).
// Dipakai app bila APK tidak dibuild dengan --dart-define=GOOGLE_SERVER_CLIENT_ID.
auth.get('/auth/config', (c) => {
  return c.json({ googleClientId: c.env.GOOGLE_CLIENT_ID ?? '' });
});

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

// Buat baris user + konsumen kosong, kembalikan id user.
async function buatUserKonsumen(
  db: ReturnType<typeof getDb>,
  data: {
    nama: string;
    username: string | null;
    email: string | null;
    passwordHash: string | null;
    provider: 'local' | 'google' | 'facebook';
    providerId: string | null;
    fotoUrl: string | null;
  },
): Promise<number> {
  const buat = await db.execute({
    sql: `INSERT INTO user (nama, username, email, password_hash, role, provider, provider_id, foto_url)
          VALUES (?, ?, ?, ?, 'konsumen', ?, ?, ?)`,
    args: [
      data.nama,
      data.username,
      data.email,
      data.passwordHash,
      data.provider,
      data.providerId,
      data.fotoUrl,
    ],
  });
  await db.execute({
    sql: 'INSERT INTO konsumen (user_id) VALUES (?)',
    args: [Number(buat.lastInsertRowid ?? 0)],
  });
  return Number(buat.lastInsertRowid ?? 0);
}

// Alur akun sosial: cari berdasarkan (provider, provider_id); bila belum ada,
// cek email bentrok lalu buat akun baru. Kembalikan {token, user} bila sukses.
async function masukSosial(
  c: Context<AppEnv>,
  provider: 'google' | 'facebook',
  data: { providerId: string; nama: string; email: string | null; fotoUrl: string | null },
) {
  const db = getDb(c.env);
  let { rows } = await db.execute({
    sql: `SELECT ${kolomUser} FROM user WHERE provider = ? AND provider_id = ?`,
    args: [provider, data.providerId],
  });
  if (rows.length === 0) {
    if (data.email) {
      const bentrok = await db.execute({
        sql: 'SELECT id FROM user WHERE email = ?',
        args: [data.email],
      });
      if (bentrok.rows.length > 0) {
        return c.json(
          { error: 'Email sudah dipakai akun lain, silakan login dengan akun tersebut' },
          409,
        );
      }
    }
    const id = await buatUserKonsumen(db, {
      nama: data.nama,
      username: null,
      email: data.email,
      passwordHash: null,
      provider,
      providerId: data.providerId,
      fotoUrl: data.fotoUrl,
    });
    rows = (await db.execute({
      sql: `SELECT ${kolomUser} FROM user WHERE id = ?`,
      args: [id],
    })).rows;
  }
  const user = rows[0];
  const token = await signJwt(
    { sub: user.id as number, role: user.role as string },
    c.env.JWT_SECRET,
  );
  return c.json({ token, user });
}

// Login Google: idToken dikirim klien, diverifikasi di server (JWKS + aud + iss).
auth.post('/auth/google', async (c) => {
  const body = await c.req.json<{ idToken?: string }>().catch(() => null);
  const idToken = body?.idToken ?? '';
  if (!idToken) return c.json({ error: 'ID token Google wajib diisi' }, 400);
  if (!c.env.GOOGLE_CLIENT_ID) {
    return c.json({ error: 'Login Google belum dikonfigurasi di server' }, 500);
  }
  const claims: GoogleClaims | null = await verifyGoogleIdToken(idToken, c.env.GOOGLE_CLIENT_ID);
  if (!claims) return c.json({ error: 'Token Google tidak valid' }, 401);
  return masukSosial(c, 'google', {
    providerId: claims.sub,
    nama: claims.name ?? 'Pengguna Google',
    email: claims.email ?? null,
    fotoUrl: claims.picture ?? null,
  });
});

// Login Facebook: access token dikirim klien, diverifikasi via Graph API.
auth.post('/auth/facebook', async (c) => {
  const body = await c.req.json<{ accessToken?: string }>().catch(() => null);
  const accessToken = body?.accessToken ?? '';
  if (!accessToken) return c.json({ error: 'Token Facebook wajib diisi' }, 400);
  if (!c.env.FACEBOOK_APP_ID || !c.env.FACEBOOK_APP_SECRET) {
    return c.json({ error: 'Login Facebook belum dikonfigurasi di server' }, 500);
  }
  const profil: FacebookProfile | null = await getFacebookProfile(
    accessToken,
    c.env.FACEBOOK_APP_ID,
    c.env.FACEBOOK_APP_SECRET,
  );
  if (!profil) return c.json({ error: 'Token Facebook tidak valid' }, 401);
  return masukSosial(c, 'facebook', {
    providerId: profil.id,
    nama: profil.name ?? 'Pengguna Facebook',
    email: profil.email ?? null,
    fotoUrl: null,
  });
});

// Daftar akun baru + baris konsumen kosong.
auth.post('/auth/register', async (c) => {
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
  const id = await buatUserKonsumen(db, {
    nama,
    username,
    email: null,
    passwordHash: hash,
    provider: 'local',
    providerId: null,
    fotoUrl: null,
  });
  const hasil = await db.execute({
    sql: `SELECT ${kolomUser} FROM user WHERE id = ?`,
    args: [id],
  });
  return c.json({ user: hasil.rows[0] }, 201);
});

auth.post('/auth/login', async (c) => {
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
