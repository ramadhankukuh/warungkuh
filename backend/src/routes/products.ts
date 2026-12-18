import { Hono } from 'hono';
import { getDb } from '../db';
import type { EnvBindings } from '../db';
import { dataUrlKeBytes, hashTeks } from '../lib/gambar';

const products = new Hono<{ Bindings: EnvBindings }>();

// Daftar produk aktif (publik).
products.get('/products', async (c) => {
  const db = getDb(c.env);
  const { rows } = await db.execute(
    `SELECT id, nama, nama_lengkap, subtitle, kategori, kategori_label,
            harga, stok, berat_gram, deskripsi, gambar
       FROM produk
      WHERE aktif = 1
      ORDER BY id`,
  );
  const data = rows.map((r) => {
    const gambar = String(r.gambar ?? '');
    // Foto hasil unggahan admin disimpan sebagai data URL; layani lewat URL
    // pendek dengan versi hash agar cache ikut berganti saat foto diubah.
    const publik = gambar.startsWith('data:image/')
      ? `/products/${String(r.id)}/gambar?v=${hashTeks(gambar)}`
      : gambar;
    return { ...r, gambar: publik };
  });
  return c.json({ products: data });
});

// Foto produk hasil unggahan admin (JPG/PNG/WEBP).
products.get('/products/:id/gambar', async (c) => {
  const db = getDb(c.env);
  const { rows } = await db.execute({
    sql: 'SELECT gambar FROM produk WHERE id = ?',
    args: [c.req.param('id')],
  });
  if (rows.length === 0) return c.json({ error: 'Produk tidak ditemukan' }, 404);
  const data = dataUrlKeBytes(String(rows[0].gambar ?? ''));
  if (!data) return c.json({ error: 'Gambar produk tidak tersedia' }, 404);
  return c.body(data.bytes.buffer as ArrayBuffer, 200, {
    'Content-Type': data.mime,
    'Cache-Control': 'public, max-age=31536000, immutable',
  });
});

export default products;
