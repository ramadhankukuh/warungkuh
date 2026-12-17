import { Hono } from 'hono';
import { getDb } from '../db';
import type { AppEnv } from '../lib/auth';
import { requireAuth } from '../lib/auth';
import { baseUrl, cariDestinasi, hitungOngkir } from '../lib/rajaongkir';

const shipping = new Hono<AppEnv>();

function envOngkir(c: { env: AppEnv['Bindings'] }) {
  const apiKey = c.env.RAJAONGKIR_API_KEY;
  const base = baseUrl(c.env);
  const origin = Number(c.env.ORIGIN_DESTINATION_ID ?? '');
  return { apiKey, base, origin };
}

// Cari tujuan pengiriman (proxy RajaOngkir, ada cache).
shipping.get('/destinations', requireAuth, async (c) => {
  const { apiKey, base } = envOngkir(c);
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
  const { apiKey, base, origin } = envOngkir(c);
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

export default shipping;
