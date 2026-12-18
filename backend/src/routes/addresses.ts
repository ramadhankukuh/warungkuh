import { Hono } from 'hono';
import { getDb } from '../db';
import type { AppEnv } from '../lib/auth';
import { requireAuth } from '../lib/auth';

const addresses = new Hono<AppEnv>();

interface IsiAlamat {
  nama: string;
  telepon: string;
  alamat: string;
  destinationId: number;
  destinationLabel: string;
  utama: boolean;
}

/** Validasi + rapikan body alamat; null berarti tidak valid. */
function bersihkan(body: Record<string, unknown> | null): IsiAlamat | null {
  const nama = String(body?.nama ?? '').trim().slice(0, 80);
  const telepon = String(body?.telepon ?? '').trim().slice(0, 20);
  const alamat = String(body?.alamat ?? '').trim().slice(0, 300);
  const destinationId = Number(body?.destinationId ?? 0);
  const destinationLabel = String(body?.destinationLabel ?? '').trim().slice(0, 200);
  if (!nama || !telepon || !alamat) return null;
  if (!Number.isInteger(destinationId) || destinationId < 1 || !destinationLabel) return null;
  return { nama, telepon, alamat, destinationId, destinationLabel, utama: body?.utama === true };
}

// ponytail: belum ada DELETE alamat (soal/demo tidak minta); tambah rute saat perlu.

addresses.use('*', requireAuth);

// Daftar alamat milik user yang login (utama dulu).
addresses.get('/', async (c) => {
  const db = getDb(c.env);
  const { rows } = await db.execute({
    sql: `SELECT a.* FROM alamat a JOIN konsumen k ON k.id = a.konsumen_id
          WHERE k.user_id = ? ORDER BY a.utama DESC, a.id DESC`,
    args: [c.get('user').sub],
  });
  return c.json({
    alamat: rows.map((r) => ({
      id: Number(r.id),
      nama: String(r.nama),
      telepon: String(r.telepon),
      alamat: String(r.alamat),
      destinationId: Number(r.destination_id),
      destinationLabel: String(r.destination_label),
      utama: Number(r.utama) === 1,
    })),
  });
});

// Tambah alamat baru; alamat pertama otomatis jadi utama.
addresses.post('/', async (c) => {
  const isi = bersihkan(await c.req.json<Record<string, unknown>>().catch(() => null));
  if (!isi) return c.json({ error: 'Nama, telepon, alamat, dan tujuan wajib diisi' }, 400);
  const db = getDb(c.env);
  const { rows: k } = await db.execute({
    sql: 'SELECT id FROM konsumen WHERE user_id = ?',
    args: [c.get('user').sub],
  });
  if (k.length === 0) return c.json({ error: 'Profil konsumen belum lengkap' }, 400);
  const konsumenId = Number(k[0].id);
  const { rows: hitung } = await db.execute({
    sql: 'SELECT COUNT(*) AS n FROM alamat WHERE konsumen_id = ?',
    args: [konsumenId],
  });
  // ponytail: batas 20 alamat cukup untuk demo; naikkan bila perlu.
  if (Number(hitung[0].n) >= 20) return c.json({ error: 'Daftar alamat sudah penuh' }, 400);
  const utama = isi.utama || Number(hitung[0].n) === 0;
  if (utama) {
    await db.execute({ sql: 'UPDATE alamat SET utama = 0 WHERE konsumen_id = ?', args: [konsumenId] });
  }
  const hasil = await db.execute({
    sql: `INSERT INTO alamat (konsumen_id, nama, telepon, alamat, destination_id, destination_label, utama)
          VALUES (?, ?, ?, ?, ?, ?, ?)`,
    args: [konsumenId, isi.nama, isi.telepon, isi.alamat, isi.destinationId, isi.destinationLabel, utama ? 1 : 0],
  });
  return c.json({ id: Number(hasil.lastInsertRowid ?? 0), utama }, 201);
});

// Ubah alamat milik sendiri; boleh sekaligus menjadikan utama.
addresses.put('/:id', async (c) => {
  const id = Number(c.req.param('id'));
  if (!Number.isInteger(id) || id < 1) return c.json({ error: 'Alamat tidak ditemukan' }, 404);
  const isi = bersihkan(await c.req.json<Record<string, unknown>>().catch(() => null));
  if (!isi) return c.json({ error: 'Nama, telepon, alamat, dan tujuan wajib diisi' }, 400);
  const db = getDb(c.env);
  const { rows } = await db.execute({
    sql: `SELECT a.id, a.konsumen_id, k.user_id FROM alamat a
          JOIN konsumen k ON k.id = a.konsumen_id WHERE a.id = ?`,
    args: [id],
  });
  if (rows.length === 0) return c.json({ error: 'Alamat tidak ditemukan' }, 404);
  if (Number(rows[0].user_id) !== c.get('user').sub) {
    return c.json({ error: 'Bukan alamat kamu' }, 403);
  }
  if (isi.utama) {
    await db.execute({
      sql: 'UPDATE alamat SET utama = 0 WHERE konsumen_id = ?',
      args: [Number(rows[0].konsumen_id)],
    });
  }
  await db.execute({
    sql: `UPDATE alamat SET nama = ?, telepon = ?, alamat = ?, destination_id = ?,
          destination_label = ?, utama = CASE WHEN ? THEN 1 ELSE utama END WHERE id = ?`,
    args: [isi.nama, isi.telepon, isi.alamat, isi.destinationId, isi.destinationLabel, isi.utama ? 1 : 0, id],
  });
  return c.json({ ok: true });
});

export default addresses;
