import { Hono } from 'hono';
import { getDb } from '../db';
import type { AppEnv } from '../lib/auth';
import { requireAdmin, requireAuth } from '../lib/auth';

// Semua rute /admin/* wajib JWT role admin (dicek di server, bukan hanya UI).
const admin = new Hono<AppEnv>();

admin.use('*', requireAuth, requireAdmin);

// Daftar konsumen (user + data konsumen + ringkasan belanja) untuk kelola konsumen.
admin.get('/customers', async (c) => {
  const db = getDb(c.env);
  const { rows } = await db.execute(`
    SELECT u.id, u.nama, u.username, u.role, k.telepon, k.alamat,
           COUNT(j.id) AS orders,
           COALESCE(SUM(CASE WHEN j.status IN ('diproses','selesai') THEN j.total ELSE 0 END), 0) AS total_spend
      FROM user u
      LEFT JOIN konsumen k ON k.user_id = u.id
      LEFT JOIN jual j ON j.konsumen_id = k.id
     GROUP BY u.id
     ORDER BY u.id`);
  return c.json({ customers: rows });
});

function validasiProduk(body: Record<string, unknown> | null) {
  const nama = String(body?.nama ?? '').trim();
  const kategori = body?.kategori === 'camilan' ? 'camilan' : 'minuman';
  const harga = Number(body?.harga ?? 0);
  const stok = Number(body?.stok ?? 0);
  if (nama.length < 2) return { error: 'Nama produk minimal 2 karakter' };
  if (!Number.isInteger(harga) || harga <= 0) return { error: 'Harga tidak valid' };
  if (!Number.isInteger(stok) || stok < 0) return { error: 'Stok tidak valid' };
  const subtitle = String(body?.subtitle ?? '').trim().slice(0, 120);
  const deskripsi = String(body?.deskripsi ?? '').trim().slice(0, 1000);
  const gambar = String(body?.gambar ?? '').trim().slice(0, 300) || 'assets/products/es_teh_jumbo.jpg';
  return {
    data: {
      nama,
      subtitle,
      kategori,
      kategoriLabel: kategori === 'minuman' ? 'Minuman hangat' : 'Camilan khas',
      harga,
      stok,
      deskripsi: deskripsi || 'Menu RasaLoka.',
      gambar,
    },
  };
}

// Kelola produk: tambah.
admin.post('/products', async (c) => {
  const b = await c.req.json<Record<string, unknown>>().catch(() => null);
  const v = validasiProduk(b);
  if (v.error) return c.json({ error: v.error }, 400);
  const d = v.data!;
  const db = getDb(c.env);
  const { rows } = await db.execute({
    sql: "SELECT COALESCE(MAX(CAST(SUBSTR(id, 2) AS INTEGER)), 0) + 1 AS n FROM produk WHERE id LIKE 'p%'",
    args: [],
  });
  const id = `p${Number(rows[0].n)}`;
  await db.execute({
    sql: `INSERT INTO produk (id, nama, nama_lengkap, subtitle, kategori, kategori_label,
          harga, stok, berat_gram, deskripsi, gambar, aktif)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, 250, ?, ?, 1)`,
    args: [id, d.nama, d.nama, d.subtitle, d.kategori, d.kategoriLabel, d.harga, d.stok, d.deskripsi, d.gambar],
  });
  return c.json({ id }, 201);
});

// Kelola produk: ubah.
admin.put('/products/:id', async (c) => {
  const id = c.req.param('id');
  const b = await c.req.json<Record<string, unknown>>().catch(() => null);
  const v = validasiProduk(b);
  if (v.error) return c.json({ error: v.error }, 400);
  const d = v.data!;
  const db = getDb(c.env);
  const hasil = await db.execute({
    sql: `UPDATE produk SET nama = ?, nama_lengkap = ?, subtitle = ?, kategori = ?,
          kategori_label = ?, harga = ?, stok = ?, deskripsi = ?
          WHERE id = ? AND aktif = 1`,
    args: [d.nama, d.nama, d.subtitle, d.kategori, d.kategoriLabel, d.harga, d.stok, d.deskripsi, id],
  });
  if (hasil.rowsAffected === 0) return c.json({ error: 'Produk tidak ditemukan' }, 404);
  return c.json({ ok: true });
});

// Kelola produk: hapus (nonaktifkan agar riwayat tetap utuh).
admin.delete('/products/:id', async (c) => {
  const db = getDb(c.env);
  const hasil = await db.execute({
    sql: 'UPDATE produk SET aktif = 0 WHERE id = ? AND aktif = 1',
    args: [c.req.param('id')],
  });
  if (hasil.rowsAffected === 0) return c.json({ error: 'Produk tidak ditemukan' }, 404);
  return c.json({ ok: true });
});

const STATUS_JUAL = [
  'menunggu_bayar',
  'menunggu_verifikasi',
  'diproses',
  'selesai',
  'dibatalkan',
  'kedaluwarsa',
] as const;

// Daftar pesanan untuk admin memproses (filter status opsional).
admin.get('/orders', async (c) => {
  const db = getDb(c.env);
  const status = c.req.query('status') ?? '';
  const args: Array<string | number> = [];
  let where = '';
  if ((STATUS_JUAL as readonly string[]).includes(status)) {
    where = 'WHERE j.status = ?';
    args.push(status);
  }
  const { rows } = await db.execute({
    sql: `SELECT j.id, j.invoice, j.tanggal, j.total, j.status, j.metode, j.no_resi,
                 j.kurir, j.layanan, j.tujuan_label, j.alamat, j.bukti_url,
                 u.nama AS konsumen
            FROM jual j
            JOIN konsumen k ON k.id = j.konsumen_id
            JOIN user u ON u.id = k.user_id
            ${where} ORDER BY j.tanggal DESC, j.id DESC LIMIT 100`,
    args,
  });
  return c.json({
    pesanan: rows.map((r) => ({
      id: Number(r.id),
      invoice: String(r.invoice),
      tanggal: String(r.tanggal),
      konsumen: String(r.konsumen),
      total: Number(r.total),
      status: String(r.status),
      metode: String(r.metode),
      kurir: r.kurir == null ? null : String(r.kurir),
      layanan: r.layanan == null ? null : String(r.layanan),
      noResi: r.no_resi == null ? null : String(r.no_resi),
      buktiAda: r.bukti_url != null,
    })),
  });
});

// Proses pesanan: ubah status + catat nomor resi (idempoten, aman diulang).
admin.put('/orders/:id', async (c) => {
  const id = Number(c.req.param('id'));
  if (!Number.isInteger(id) || id < 1) return c.json({ error: 'Pesanan tidak ditemukan' }, 404);
  const b = await c.req.json<Record<string, unknown>>().catch(() => null);
  const status = String(b?.status ?? '');
  if (!(STATUS_JUAL as readonly string[]).includes(status)) {
    return c.json({ error: 'Status tidak valid' }, 400);
  }
  const noResi = b?.noResi == null ? null : String(b.noResi).trim().slice(0, 40) || null;
  const db = getDb(c.env);
  const hasil = await db.execute({
    sql: `UPDATE jual SET status = ?, no_resi = COALESCE(?, no_resi),
          updated_at = datetime('now') WHERE id = ?`,
    args: [status, noResi, id],
  });
  if (hasil.rowsAffected === 0) return c.json({ error: 'Pesanan tidak ditemukan' }, 404);
  return c.json({ ok: true });
});

const SQL_LAPORAN =
  'SELECT j.invoice, j.tanggal, j.total, u.nama AS konsumen, j.metode, j.status ' +
  'FROM jual j ' +
  'JOIN konsumen k ON k.id = j.konsumen_id ' +
  'JOIN user u ON u.id = k.user_id';

// Laporan global: semua transaksi; pendapatan hanya status diproses/selesai.
admin.get('/reports/global', async (c) => {
  const db = getDb(c.env);
  const { rows } = await db.execute(`${SQL_LAPORAN} ORDER BY j.tanggal DESC, j.id DESC`);
  return c.json({ transaksi: rows, pendapatan: pendapatan(rows) });
});

// Laporan periodik: filter tanggal (YYYY-MM-DD).
admin.get('/reports/periodic', async (c) => {
  const from = c.req.query('from') ?? '';
  const to = c.req.query('to') ?? '';
  if (!/^\d{4}-\d{2}-\d{2}$/.test(from) || !/^\d{4}-\d{2}-\d{2}$/.test(to)) {
    return c.json({ error: 'Rentang tanggal tidak valid' }, 400);
  }
  const db = getDb(c.env);
  const { rows } = await db.execute({
    sql: `${SQL_LAPORAN} WHERE j.tanggal >= ? AND j.tanggal <= ? ORDER BY j.tanggal DESC, j.id DESC`,
    args: [`${from} 00:00:00`, `${to} 23:59:59`],
  });
  return c.json({ transaksi: rows, pendapatan: pendapatan(rows) });
});

function pendapatan(rows: Array<Record<string, unknown>>): number {
  let sum = 0;
  for (const r of rows) {
    if (r.status === 'diproses' || r.status === 'selesai') sum += Number(r.total);
  }
  return sum;
}

export default admin;
