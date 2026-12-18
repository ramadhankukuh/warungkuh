import { Hono } from 'hono';
import { getDb } from '../db';
import type { AppEnv } from '../lib/auth';
import { requireAuth } from '../lib/auth';
import { envProxy, cariDestinasi, hitungOngkir, daftarProvinsi, daftarKota, daftarKecamatan } from '../lib/rajaongkir';

const shipping = new Hono<AppEnv>();

// Cari tujuan pengiriman (proxy RajaOngkir, ada cache).
shipping.get('/destinations', requireAuth, async (c) => {
  const { apiKey, base } = envProxy(c.env);
  if (!apiKey) return c.json({ error: 'Layanan ongkir belum dikonfigurasi di server' }, 500);
  const q = (c.req.query('q') ?? '').trim();
  if (q.length < 3) return c.json({ destinations: [] });
  try {
    return c.json({ destinations: await cariDestinasi(apiKey, base, q) });
  } catch {
    return c.json({ error: 'Gagal mencari tujuan, coba lagi nanti' }, 502);
  }
});

// Hitung ongkir: berat dihitung server dari produk (jangan percaya klien).
shipping.post('/cost', requireAuth, async (c) => {
  const { apiKey, base, origin } = envProxy(c.env);
  if (!apiKey || !Number.isFinite(origin)) {
    return c.json({ error: 'Layanan ongkir belum dikonfigurasi di server' }, 500);
  }
  const body = await c.req
    .json<{
      destinationId?: number;
      items?: Array<{ produkId?: unknown; qty?: unknown }>;
    }>()
    .catch(() => null);
  const destinationId = Number(body?.destinationId ?? 0);
  const items = body?.items ?? [];
  if (!Number.isFinite(destinationId) || destinationId <= 0) {
    return c.json({ error: 'Tujuan pengiriman tidak valid' }, 400);
  }
  if (items.length === 0) return c.json({ error: 'Pesanan masih kosong' }, 400);

  const db = getDb(c.env);
  let berat = 0;
  for (const item of items) {
    const produkId = String(item.produkId ?? '');
    const qty = Number(item.qty ?? 0);
    if (!produkId || !Number.isInteger(qty) || qty < 1 || qty > 99) {
      return c.json({ error: 'Jumlah item tidak valid' }, 400);
    }
    const { rows } = await db.execute({
      sql: 'SELECT berat_gram FROM produk WHERE id = ? AND aktif = 1',
      args: [produkId],
    });
    if (rows.length === 0) return c.json({ error: 'Produk tidak ditemukan' }, 404);
    berat += Number(rows[0].berat_gram) * qty;
  }
  berat = Math.max(1, Math.round(berat));

  try {
    const options = await hitungOngkir(apiKey, base, origin, destinationId, berat);
    return c.json({ beratGram: berat, options });
  } catch {
    return c.json({ error: 'Tarif ongkir sedang tidak tersedia, coba lagi nanti' }, 502);
  }
});

// Hierarki wilayah untuk pilihan tujuan bertingkat (cache 24 jam di proxy).
shipping.get('/provinces', requireAuth, async (c) => {
  const { apiKey, base } = envProxy(c.env);
  if (!apiKey) return c.json({ error: 'Layanan ongkir belum dikonfigurasi di server' }, 500);
  try {
    return c.json({ wilayah: await daftarProvinsi(apiKey, base) });
  } catch {
    return c.json({ error: 'Gagal memuat provinsi, coba lagi nanti' }, 502);
  }
});

shipping.get('/cities', requireAuth, async (c) => {
  const { apiKey, base } = envProxy(c.env);
  if (!apiKey) return c.json({ error: 'Layanan ongkir belum dikonfigurasi di server' }, 500);
  const provinceId = Number(c.req.query('provinceId'));
  if (!Number.isInteger(provinceId) || provinceId < 1) {
    return c.json({ error: 'Provinsi tidak valid' }, 400);
  }
  try {
    return c.json({ wilayah: await daftarKota(apiKey, base, provinceId) });
  } catch {
    return c.json({ error: 'Gagal memuat kota/kabupaten, coba lagi nanti' }, 502);
  }
});

shipping.get('/districts', requireAuth, async (c) => {
  const { apiKey, base } = envProxy(c.env);
  if (!apiKey) return c.json({ error: 'Layanan ongkir belum dikonfigurasi di server' }, 500);
  const cityId = Number(c.req.query('cityId'));
  if (!Number.isInteger(cityId) || cityId < 1) {
    return c.json({ error: 'Kota/kabupaten tidak valid' }, 400);
  }
  try {
    return c.json({ wilayah: await daftarKecamatan(apiKey, base, cityId) });
  } catch {
    return c.json({ error: 'Gagal memuat kecamatan, coba lagi nanti' }, 502);
  }
});

export default shipping;
