import { Hono } from 'hono';
import { getDb } from '../db';
import type { AppEnv } from '../lib/auth';
import { requireAdmin, requireAuth } from '../lib/auth';

// Semua rute /admin/* wajib JWT role admin (dicek di server, bukan hanya UI).
const admin = new Hono<AppEnv>();

admin.use('*', requireAuth, requireAdmin);

// Daftar konsumen (user + data konsumen) untuk halaman kelola konsumen.
admin.get('/customers', async (c) => {
  const db = getDb(c.env);
  const { rows } = await db.execute(
    `SELECT u.id, u.nama, u.username, u.role, k.telepon, k.alamat
       FROM user u
       LEFT JOIN konsumen k ON k.user_id = u.id
      ORDER BY u.id`,
  );
  return c.json({ customers: rows });
});

export default admin;
