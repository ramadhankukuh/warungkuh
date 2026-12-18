import { Hono } from 'hono';
import { getDb } from '../db';
import type { EnvBindings } from '../db';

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
  return c.json({ products: rows });
});

export default products;
