import { Hono } from 'hono';
import { getDb } from '../db';
import type { AppEnv } from '../lib/auth';
import { requireAdmin, requireAuth } from '../lib/auth';
import { simulasiPengiriman, sinkronSimulasi } from '../lib/pengiriman';
import { bytesKeDataUrl, deteksiGambar } from '../lib/gambar';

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

// Kelola produk: unggah/ganti foto produk (multipart, gambar <= 2 MB).
// Disimpan sebagai data URL di kolom gambar; dilayani GET /products/:id/gambar.
admin.post('/products/:id/gambar', async (c) => {
  const id = c.req.param('id');
  const db = getDb(c.env);
  const { rows } = await db.execute({
    sql: 'SELECT id FROM produk WHERE id = ? AND aktif = 1',
    args: [id],
  });
  if (rows.length === 0) return c.json({ error: 'Produk tidak ditemukan' }, 404);
  const body = await c.req.parseBody().catch(() => null);
  const file = body?.['file'];
  if (!(file instanceof File)) return c.json({ error: 'Foto produk wajib diunggah' }, 400);
  if (file.size > 2 * 1024 * 1024) {
    return c.json({ error: 'Ukuran foto melebihi 2 MB' }, 400);
  }
  const bytes = new Uint8Array(await file.arrayBuffer());
  const mime = deteksiGambar(bytes);
  if (!mime) {
    return c.json({ error: 'Foto produk harus JPG, PNG, atau WEBP' }, 400);
  }
  await db.execute({
    sql: 'UPDATE produk SET gambar = ? WHERE id = ?',
    args: [bytesKeDataUrl(mime, bytes), id],
  });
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
// status=menunggu -> menunggu_bayar + menunggu_verifikasi (antrean verifikasi).
admin.get('/orders', async (c) => {
  const db = getDb(c.env);
  const status = c.req.query('status') ?? '';
  const jenis = c.req.query('jenis') ?? '';
  const args: Array<string | number> = [];
  const whereParts: string[] = [];
  if (status === 'menunggu') {
    whereParts.push("j.status IN ('menunggu_bayar', 'menunggu_verifikasi')");
  } else if (status === 'dibatalkan') {
    whereParts.push("j.status IN ('dibatalkan', 'kedaluwarsa')");
  } else if ((STATUS_JUAL as readonly string[]).includes(status)) {
    whereParts.push('j.status = ?');
    args.push(status);
  }
  if (jenis === 'ekspedisi') {
    whereParts.push('j.kurir IS NOT NULL');
  } else if (jenis === 'ambil') {
    whereParts.push('j.kurir IS NULL');
  }
  const where = whereParts.length > 0 ? `WHERE ${whereParts.join(' AND ')}` : '';
  const { rows } = await db.execute({
    sql: `SELECT j.id, j.invoice, j.tanggal, j.total, j.status, j.metode, j.payment_type,
                 j.no_resi, j.kurir, j.layanan, j.etd, j.tujuan_label, j.alamat,
                 j.bukti_url, j.diverifikasi_at, j.dikemas_at, j.dikirim_at,
                 u.nama AS konsumen
            FROM jual j
            JOIN konsumen k ON k.id = j.konsumen_id
            JOIN user u ON u.id = k.user_id
            ${where} ORDER BY j.tanggal DESC, j.id DESC LIMIT 100`,
    args,
  });
  const data = rows.map((r) => ({ ...r }) as Record<string, unknown>);
  await sinkronSimulasi(db, data);
  return c.json({
    pesanan: data.map((r) => {
      const status = String(r.status);
      const kurir = r.kurir == null ? null : String(r.kurir);
      const dikirimAt = r.dikirim_at == null ? null : String(r.dikirim_at);
      return {
        id: Number(r.id),
        invoice: String(r.invoice),
        tanggal: String(r.tanggal),
        konsumen: String(r.konsumen),
        total: Number(r.total),
        status,
        metode: String(r.metode),
        kanalBayar: r.payment_type == null ? null : String(r.payment_type),
        kurir,
        layanan: r.layanan == null ? null : String(r.layanan),
        etd: r.etd == null ? null : String(r.etd),
        tujuanLabel: r.tujuan_label == null ? null : String(r.tujuan_label),
        alamat: r.alamat == null ? null : String(r.alamat),
        noResi: r.no_resi == null ? null : String(r.no_resi),
        buktiAda: r.bukti_url != null,
        diverifikasiAt: r.diverifikasi_at == null ? null : String(r.diverifikasi_at),
        dikemasAt: r.dikemas_at == null ? null : String(r.dikemas_at),
        dikirimAt,
        pengiriman: simulasiPengiriman(status, kurir, dikirimAt),
      };
    }),
  });
});

// Foto bukti pembayaran (base64 data URL di bukti_url) untuk dilihat admin.
admin.get('/orders/:id/bukti', async (c) => {
  const id = Number(c.req.param('id'));
  if (!Number.isInteger(id) || id < 1) {
    return c.json({ error: 'Pesanan tidak ditemukan' }, 404);
  }
  const db = getDb(c.env);
  const { rows } = await db.execute({
    sql: 'SELECT bukti_url FROM jual WHERE id = ?',
    args: [id],
  });
  if (rows.length === 0) return c.json({ error: 'Pesanan tidak ditemukan' }, 404);
  const dataUrl = rows[0].bukti_url == null ? '' : String(rows[0].bukti_url);
  if (!dataUrl) return c.json({ error: 'Belum ada bukti pembayaran' }, 404);
  const m = /^data:([^;,]+);base64,([\s\S]+)$/.exec(dataUrl);
  if (!m || !/^image\/(jpeg|png|webp)$/.test(m[1])) {
    return c.json({ error: 'Bukti pembayaran tidak valid' }, 500);
  }
  const mime = m[1];
  const bin = atob(m[2]);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return c.body(bytes.buffer as ArrayBuffer, 200, {
    'Content-Type': mime,
    'Cache-Control': 'no-store',
  });
});

// Proses pesanan: aksi verifikasi / tolak_bukti / kemas / kirim / selesai / batal.
// Status ekspedisi setelah dikirim berjalan otomatis (simulasi, lihat lib/pengiriman).
admin.put('/orders/:id', async (c) => {
  const id = Number(c.req.param('id'));
  if (!Number.isInteger(id) || id < 1) {
    return c.json({ error: 'Pesanan tidak ditemukan' }, 404);
  }
  const b = await c.req.json<Record<string, unknown>>().catch(() => null);
  const aksi = String(b?.aksi ?? '');
  const db = getDb(c.env);
  const { rows } = await db.execute({
    sql: `SELECT id, status, metode, kurir, bukti_url, dikemas_at, dikirim_at
            FROM jual WHERE id = ?`,
    args: [id],
  });
  if (rows.length === 0) return c.json({ error: 'Pesanan tidak ditemukan' }, 404);
  const j = rows[0];
  const status = String(j.status);
  const kurir = j.kurir == null ? null : String(j.kurir);
  const buktiAda = j.bukti_url != null;
  const terminal =
    status === 'selesai' || status === 'dibatalkan' || status === 'kedaluwarsa';

  if (aksi === 'verifikasi') {
    if (terminal) {
      return c.json({ error: 'Pesanan sudah selesai atau dibatalkan' }, 409);
    }
    if (status !== 'menunggu_bayar' && status !== 'menunggu_verifikasi') {
      return c.json({ error: 'Pembayaran pesanan ini sudah dikonfirmasi' }, 409);
    }
    if (String(j.metode) === 'transfer' && !buktiAda) {
      return c.json({ error: 'Pembeli belum mengunggah bukti pembayaran' }, 400);
    }
    await db.execute({
      sql: `UPDATE jual SET status = 'diproses',
              diverifikasi_at = COALESCE(diverifikasi_at, datetime('now')),
              updated_at = datetime('now')
            WHERE id = ?`,
      args: [id],
    });
    return c.json({ ok: true });
  }

  if (aksi === 'tolak_bukti') {
    if (status !== 'menunggu_bayar' && status !== 'menunggu_verifikasi') {
      return c.json({ error: 'Bukti tidak bisa ditolak pada status ini' }, 409);
    }
    if (!buktiAda) return c.json({ error: 'Belum ada bukti pembayaran' }, 400);
    await db.execute({
      sql: `UPDATE jual SET status = 'menunggu_bayar', bukti_url = NULL,
              updated_at = datetime('now')
            WHERE id = ?`,
      args: [id],
    });
    return c.json({ ok: true });
  }

  if (aksi === 'kemas') {
    if (status !== 'diproses') {
      return c.json({ error: 'Konfirmasi pembayaran dulu sebelum mengemas' }, 409);
    }
    if (kurir == null) {
      return c.json({ error: 'Pesanan ambil di warung tidak perlu dikemas' }, 400);
    }
    if (j.dikirim_at != null) {
      return c.json({ error: 'Paket sudah diserahkan ke kurir' }, 409);
    }
    if (j.dikemas_at != null) {
      return c.json({ error: 'Paket sudah ditandai dikemas' }, 409);
    }
    await db.execute({
      sql: `UPDATE jual SET dikemas_at = datetime('now'), updated_at = datetime('now')
            WHERE id = ?`,
      args: [id],
    });
    return c.json({ ok: true });
  }

  if (aksi === 'kirim') {
    if (status !== 'diproses') {
      return c.json({ error: 'Konfirmasi pembayaran dulu sebelum mengirim' }, 409);
    }
    if (kurir == null) {
      return c.json({ error: 'Pesanan ambil di warung tidak memakai kurir' }, 400);
    }
    if (j.dikemas_at == null) {
      return c.json({ error: 'Kemas paket dulu sebelum diserahkan ke kurir' }, 409);
    }
    if (j.dikirim_at != null) {
      return c.json({ error: 'Paket sudah diserahkan ke kurir' }, 409);
    }
    const noResi =
      b?.noResi == null ? null : String(b.noResi).trim().slice(0, 40) || null;
    await db.execute({
      sql: `UPDATE jual SET dikirim_at = datetime('now'),
              no_resi = COALESCE(?, no_resi), updated_at = datetime('now')
            WHERE id = ?`,
      args: [noResi, id],
    });
    return c.json({ ok: true });
  }

  if (aksi === 'selesai') {
    if (status === 'selesai') return c.json({ ok: true });
    if (status !== 'diproses') {
      return c.json({ error: 'Hanya pesanan yang sudah dibayar bisa diselesaikan' }, 409);
    }
    if (kurir != null) {
      return c.json(
        { error: 'Pesanan ekspedisi selesai otomatis lewat simulasi pengiriman' },
        400,
      );
    }
    await db.execute({
      sql: `UPDATE jual SET status = 'selesai', updated_at = datetime('now')
            WHERE id = ?`,
      args: [id],
    });
    return c.json({ ok: true });
  }

  if (aksi === 'batal') {
    if (status === 'dibatalkan' || status === 'kedaluwarsa') {
      return c.json({ ok: true });
    }
    if (status === 'selesai') {
      return c.json({ error: 'Pesanan sudah selesai' }, 409);
    }
    if (j.dikirim_at != null) {
      return c.json(
        { error: 'Paket sudah diserahkan ke kurir, pesanan tidak bisa dibatalkan' },
        409,
      );
    }
    const { rows: detail } = await db.execute({
      sql: 'SELECT produk_id, qty FROM detailjual WHERE jual_id = ?',
      args: [id],
    });
    const stmts = [
      {
        sql: `UPDATE jual SET status = 'dibatalkan', updated_at = datetime('now')
              WHERE id = ?`,
        args: [id],
      },
      ...detail.map((d) => ({
        sql: 'UPDATE produk SET stok = stok + ? WHERE id = ?',
        args: [Number(d.qty), String(d.produk_id)],
      })),
    ];
    await db.batch(stmts, 'write');
    return c.json({ ok: true });
  }

  return c.json({ error: 'Aksi tidak dikenal' }, 400);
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
  // Tanggal yang dipilih pengguna adalah tanggal WIB (UTC+7).
  const { rows } = await db.execute({
    sql: `${SQL_LAPORAN} WHERE date(j.tanggal, '+7 hours') BETWEEN ? AND ?
          ORDER BY j.tanggal DESC, j.id DESC`,
    args: [from, to],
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
