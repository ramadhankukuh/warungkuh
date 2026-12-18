import { Hono } from 'hono';
import { getDb } from '../db';
import type { AppEnv } from '../lib/auth';
import { requireAuth } from '../lib/auth';
import { envProxy, hitungOngkir, type TarifOpsi } from '../lib/rajaongkir';
import { ongkirLokal } from '../lib/tarif-lokal';
import { buatSnapTransaction } from '../lib/midtrans';
import { prefixInvoice } from '../lib/invoice';
import { simulasiPengiriman, sinkronSimulasi } from '../lib/pengiriman';
import { bytesKeDataUrl, deteksiGambar } from '../lib/gambar';

const orders = new Hono<AppEnv>();

async function idKonsumen(db: ReturnType<typeof getDb>, userId: number): Promise<number | null> {
  const { rows } = await db.execute({
    sql: 'SELECT id FROM konsumen WHERE user_id = ?',
    args: [userId],
  });
  return rows.length > 0 ? Number(rows[0].id) : null;
}

function bentukPesanan(
  row: Record<string, unknown>,
  lines: Array<Record<string, unknown>>,
) {
  const status = String(row.status);
  const kurir = row.kurir == null ? null : String(row.kurir);
  const dikirimAt = row.dikirim_at == null ? null : String(row.dikirim_at);
  return {
    id: Number(row.id),
    invoice: String(row.invoice),
    tanggal: String(row.tanggal),
    namaKonsumen: String(row.nama_konsumen ?? ''),
    subtotal: Number(row.subtotal),
    ongkir: Number(row.ongkir),
    total: Number(row.total),
    kurir,
    layanan: row.layanan == null ? null : String(row.layanan),
    etd: row.etd == null ? null : String(row.etd),
    tujuanLabel: row.tujuan_label == null ? null : String(row.tujuan_label),
    alamat: row.alamat == null ? null : String(row.alamat),
    metode: String(row.metode),
    kanalBayar: row.payment_type == null ? null : String(row.payment_type),
    status,
    noResi: row.no_resi == null ? null : String(row.no_resi),
    buktiAda: row.bukti_url != null,
    diverifikasiAt: row.diverifikasi_at == null ? null : String(row.diverifikasi_at),
    dikemasAt: row.dikemas_at == null ? null : String(row.dikemas_at),
    dikirimAt,
    pengiriman: simulasiPengiriman(status, kurir, dikirimAt),
    lines,
  };
}

interface Detail {
  id: string;
  nama: string;
  harga: number;
  qty: number;
  berat: number;
}

const SQL_JUAL =
  'SELECT j.*, u.nama AS nama_konsumen FROM jual j ' +
  'JOIN konsumen k ON k.id = j.konsumen_id ' +
  'JOIN user u ON u.id = k.user_id';

// Buat pesanan: harga, stok, dan ongkir selalu dihitung ulang di server.
orders.post('/', requireAuth, async (c) => {
  const body = await c.req.json<Record<string, unknown>>().catch(() => null);
  const metode = String(body?.metode ?? '');
  if (metode !== 'transfer' && metode !== 'midtrans') {
    return c.json({ error: 'Metode pembayaran tidak didukung' }, 400);
  }
  // QRIS manual disimpan sebagai transfer + kanal 'qris' (bukti diverifikasi admin).
  const kanalBayar =
    metode === 'transfer' ? (body?.kanal === 'qris' ? 'qris' : 'transfer') : null;
  const tujuanLabel = String(body?.tujuanLabel ?? '').trim().slice(0, 200);
  const alamat = String(body?.alamat ?? '').trim().slice(0, 300);
  if (!tujuanLabel) return c.json({ error: 'Tujuan pengiriman wajib dipilih' }, 400);
  if (!alamat) return c.json({ error: 'Alamat pengiriman wajib diisi' }, 400);
  const items = Array.isArray(body?.items) ? body.items : [];
  if (items.length === 0) return c.json({ error: 'Pesanan masih kosong' }, 400);

  const destinationId = Number(body?.destinationId ?? 0);
  const paketTujuan = Number.isInteger(destinationId) && destinationId > 0 ? destinationId : null;
  const kurir = body?.kurir ? String(body.kurir).slice(0, 60) : null;
  const layanan = body?.layanan ? String(body.layanan).slice(0, 40) : null;
  const paketLokalId = body?.paketLokalId ? String(body.paketLokalId).slice(0, 20) : null;

  const db = getDb(c.env);
  const konsumenId = await idKonsumen(db, c.get('user').sub);
  if (konsumenId == null) return c.json({ error: 'Profil konsumen belum lengkap' }, 400);

  // Harga & stok dibaca dari DB, bukan dari klien.
  let subtotal = 0;
  const detail: Detail[] = [];
  for (const item of items) {
    const it = item as Record<string, unknown>;
    const produkId = String(it?.produkId ?? '');
    const qty = Number(it?.qty ?? 0);
    if (!produkId || !Number.isInteger(qty) || qty < 1 || qty > 99) {
      return c.json({ error: 'Jumlah item tidak valid' }, 400);
    }
    const { rows } = await db.execute({
      sql: 'SELECT nama, harga, stok, berat_gram FROM produk WHERE id = ? AND aktif = 1',
      args: [produkId],
    });
    if (rows.length === 0) return c.json({ error: 'Produk tidak ditemukan' }, 404);
    const p = rows[0];
    if (Number(p.stok) < qty) return c.json({ error: `Stok ${p.nama} tidak cukup` }, 409);
    const harga = Number(p.harga);
    subtotal += harga * qty;
    detail.push({
      id: produkId,
      nama: String(p.nama),
      harga,
      qty,
      berat: Number(p.berat_gram),
    });
  }

  // Ongkir: RajaOngkir bila tujuan API (kurir+layanan dipilih), selain itu tabel lokal.
  let ongkir = 0;
  let etd: string | null = null;
  if (paketTujuan != null) {
    const { apiKey, base, origin } = envProxy(c.env);
    if (!apiKey || !Number.isFinite(origin)) {
      return c.json({ error: 'Layanan ongkir belum dikonfigurasi di server' }, 500);
    }
    if (kurir != null && layanan != null) {
      const berat = Math.max(1, detail.reduce((n, d) => n + d.berat * d.qty, 0));
      // Klien mengirim nama kurir seperti tampil di daftar tarif (mis. "J&T
      // Express"), sedangkan RajaOngkir memakai kode (mis. "jnt") — terima
      // keduanya. Daftar layanan juga kadang berubah di sisi mereka, jadi
      // tarik ulang tarif sekali sebelum menyerah.
      const cari = (opsi: TarifOpsi[]) => {
        const k = kurir.toLowerCase();
        const l = layanan.toLowerCase();
        return opsi.find(
          (o) =>
            o.layanan.toLowerCase() === l &&
            (o.kode.toLowerCase() === k || o.kurir.toLowerCase() === k),
        );
      };
      try {
        const opsi = await hitungOngkir(apiKey, base, origin, paketTujuan, berat);
        let pilih = cari(opsi);
        if (!pilih) {
          const ulang = await hitungOngkir(apiKey, base, origin, paketTujuan, berat, undefined, true);
          pilih = cari(ulang);
        }
        if (!pilih) {
          return c.json({ error: 'Paket pengiriman tidak lagi tersedia, pilih paket lain' }, 400);
        }
        ongkir = pilih.tarif;
        etd = pilih.etd || null;
      } catch {
        return c.json({ error: 'Tarif ongkir sedang tidak tersedia, coba lagi nanti' }, 502);
      }
    }
    // kurir null = Ambil di warung, ongkir 0.
  } else {
    if (!paketLokalId) return c.json({ error: 'Paket pengiriman wajib dipilih' }, 400);
    const lokal = ongkirLokal(paketLokalId, tujuanLabel);
    if (lokal == null) return c.json({ error: 'Tujuan atau paket tidak dikenal' }, 400);
    ongkir = lokal;
  }

  // Nomor invoice: RL + tanggal(bulan/tahun 2 digit, WIB) + urutan harian.
  // Contoh 18 Des 2026 pesanan pertama -> RL1812261.
  const prefix = prefixInvoice(new Date());
  const { rows: mx } = await db.execute({
    sql: `SELECT COALESCE(MAX(CAST(SUBSTR(invoice, ?) AS INTEGER)), 0) + 1 AS n
            FROM jual WHERE invoice LIKE ?`,
    args: [prefix.length + 1, `${prefix}%`],
  });
  const invoice = `${prefix}${Number(mx[0].n)}`;
  const status = 'menunggu_bayar';

  const hasil = await db.batch(
    [
      {
        sql: `INSERT INTO jual (invoice, konsumen_id, subtotal, ongkir, total, kurir, layanan,
              etd, tujuan_id, tujuan_label, alamat, metode, status, payment_type)
              VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        args: [
          invoice,
          konsumenId,
          subtotal,
          ongkir,
          subtotal + ongkir,
          kurir,
          layanan,
          etd,
          paketTujuan,
          tujuanLabel,
          alamat,
          metode,
          status,
          kanalBayar,
        ],
      },
      ...detail.map((d) => ({
        sql: `INSERT INTO detailjual (jual_id, produk_id, nama, harga, qty, total)
              VALUES ((SELECT id FROM jual WHERE invoice = ?), ?, ?, ?, ?, ?)`,
        args: [invoice, d.id, d.nama, d.harga, d.qty, d.harga * d.qty],
      })),
      ...detail.map((d) => ({
        sql: 'UPDATE produk SET stok = stok - ? WHERE id = ? AND stok >= ?',
        args: [d.qty, d.id, d.qty],
      })),
    ],
    'write',
  );
  const jualId = Number(hasil[0].lastInsertRowid ?? 0);

  // Midtrans: buat transaksi Snap lalu simpan token/redirect_url.
  // Gagal Snap -> pesanan dibatalkan + stok dikembalikan.
  let redirectUrl: string | null = null;
  if (metode === 'midtrans') {
    if (!c.env.MIDTRANS_SERVER_KEY || c.env.MIDTRANS_IS_PRODUCTION !== 'false') {
      await kembalikanStok(db, invoice, detail);
      return c.json({ error: 'Pembayaran online belum dikonfigurasi di server' }, 500);
    }
    const { rows: nkk } = await db.execute({
      sql: 'SELECT u.nama FROM konsumen k JOIN user u ON u.id = k.user_id WHERE k.id = ?',
      args: [konsumenId],
    });
    const midtransOrderId = `${invoice}-${Date.now()}`;
    try {
      const snap = await buatSnapTransaction(
        c.env.MIDTRANS_SERVER_KEY,
        midtransOrderId,
        subtotal + ongkir,
        [
          ...detail.map((d) => ({
            id: d.id,
            name: d.nama,
            price: d.harga,
            quantity: d.qty,
          })),
          ...(ongkir > 0
            ? [{ id: 'ongkir', name: 'Ongkos kirim', price: ongkir, quantity: 1 }]
            : []),
        ],
        String(nkk[0]?.nama ?? 'Konsumen'),
        `${new URL(c.req.url).origin}/payments/midtrans/selesai`,
      );
      redirectUrl = snap.redirectUrl;
      await db.execute({
        sql: `UPDATE jual SET midtrans_order_id = ?, snap_token = ?, redirect_url = ?,
              updated_at = datetime('now') WHERE id = ?`,
        args: [midtransOrderId, snap.token, snap.redirectUrl, jualId],
      });
    } catch {
      await kembalikanStok(db, invoice, detail);
      return c.json({ error: 'Gagal membuat transaksi pembayaran, coba lagi nanti' }, 502);
    }
  }

  const { rows: jr } = await db.execute({ sql: `${SQL_JUAL} WHERE j.id = ?`, args: [jualId] });
  return c.json(
    {
      pesanan: bentukPesanan(
        jr[0] as Record<string, unknown>,
        detail.map((d) => ({ nama: d.nama, harga: d.harga, qty: d.qty, total: d.harga * d.qty })),
      ),
      redirectUrl,
    },
    201,
  );
});

/** Hapus jual + detail dan kembalikan stok (pembatalan Snap gagal). */
async function kembalikanStok(
  db: ReturnType<typeof getDb>,
  invoice: string,
  detail: Detail[],
): Promise<void> {
  const stmts: Array<{ sql: string; args: Array<string | number> }> = [
    { sql: 'DELETE FROM jual WHERE invoice = ?', args: [invoice] },
    ...detail.map((d) => ({
      sql: 'UPDATE produk SET stok = stok + ? WHERE id = ?',
      args: [d.qty, d.id],
    })),
  ];
  await db.batch(stmts, 'write');
}

// Riwayat belanja user yang sedang login.
orders.get('/', requireAuth, async (c) => {
  const db = getDb(c.env);
  const konsumenId = await idKonsumen(db, c.get('user').sub);
  if (konsumenId == null) return c.json({ pesanan: [] });
  const { rows } = await db.execute({
    sql: `${SQL_JUAL} WHERE j.konsumen_id = ? ORDER BY j.tanggal DESC, j.id DESC`,
    args: [konsumenId],
  });
  const data = rows.map((r) => ({ ...r }) as Record<string, unknown>);
  await sinkronSimulasi(db, data);
  const perDetail = new Map<number, Array<Record<string, unknown>>>();
  if (data.length > 0) {
    const ids = data.map((r) => Number(r.id));
    const { rows: dr } = await db.execute({
      sql: `SELECT * FROM detailjual WHERE jual_id IN (${ids.map(() => '?').join(', ')})`,
      args: ids,
    });
    for (const d of dr) {
      const key = Number(d.jual_id);
      perDetail.set(key, [
        ...(perDetail.get(key) ?? []),
        { nama: d.nama, harga: d.harga, qty: d.qty, total: d.total },
      ]);
    }
  }
  return c.json({
    pesanan: data.map((r) => bentukPesanan(r, perDetail.get(Number(r.id)) ?? [])),
  });
});

// Detail satu pesanan (nota menyegarkan status & simulasi pengiriman).
orders.get('/:id', requireAuth, async (c) => {
  const id = Number(c.req.param('id'));
  if (!Number.isInteger(id) || id < 1) {
    return c.json({ error: 'Pesanan tidak ditemukan' }, 404);
  }
  const db = getDb(c.env);
  const { rows } = await db.execute({
    sql: `${SQL_JUAL} WHERE j.id = ?`,
    args: [id],
  });
  if (rows.length === 0) return c.json({ error: 'Pesanan tidak ditemukan' }, 404);
  const row = { ...rows[0] } as Record<string, unknown>;
  if (c.get('user').role !== 'admin') {
    const konsumenId = await idKonsumen(db, c.get('user').sub);
    if (konsumenId == null || Number(row.konsumen_id) !== konsumenId) {
      return c.json({ error: 'Bukan pesanan kamu' }, 403);
    }
  }
  await sinkronSimulasi(db, [row]);
  const { rows: lines } = await db.execute({
    sql: 'SELECT nama, harga, qty, total FROM detailjual WHERE jual_id = ? ORDER BY id',
    args: [id],
  });
  return c.json({
    pesanan: bentukPesanan(row, lines as Array<Record<string, unknown>>),
  });
});

// Upload bukti bayar (multipart, gambar <= 2 MB). ponytail: disimpan data URL
// di kolom bukti_url; upgrade ke R2 saat tersedia.
orders.post('/:id/proof', requireAuth, async (c) => {
  const id = Number(c.req.param('id'));
  if (!Number.isInteger(id) || id < 1) return c.json({ error: 'Pesanan tidak ditemukan' }, 404);
  const db = getDb(c.env);
  const konsumenId = await idKonsumen(db, c.get('user').sub);
  const { rows } = await db.execute({
    sql: 'SELECT konsumen_id, status FROM jual WHERE id = ?',
    args: [id],
  });
  if (rows.length === 0) return c.json({ error: 'Pesanan tidak ditemukan' }, 404);
  const boleh =
    c.get('user').role === 'admin' ||
    (konsumenId != null && Number(rows[0].konsumen_id) === konsumenId);
  if (!boleh) return c.json({ error: 'Bukan pesanan kamu' }, 403);
  const statusLama = String(rows[0].status);
  if (
    statusLama === 'diproses' ||
    statusLama === 'selesai' ||
    statusLama === 'dibatalkan' ||
    statusLama === 'kedaluwarsa'
  ) {
    return c.json({ error: 'Pesanan sudah diproses, bukti tidak bisa diubah' }, 409);
  }

  const body = await c.req.parseBody().catch(() => null);
  const file = body?.['file'];
  if (!(file instanceof File)) return c.json({ error: 'Foto bukti wajib diunggah' }, 400);
  if (file.size > 2 * 1024 * 1024) return c.json({ error: 'Ukuran foto melebihi 2 MB' }, 400);
  const bytes = new Uint8Array(await file.arrayBuffer());
  // Deteksi dari isi berkas, bukan header MIME multipart (bisa
  // application/octet-stream tergantung klien).
  const mime = deteksiGambar(bytes);
  if (!mime) {
    return c.json({ error: 'Bukti harus berupa foto (JPG/PNG/WEBP)' }, 400);
  }
  await db.execute({
    sql: `UPDATE jual SET bukti_url = ?,
          status = CASE WHEN status = 'menunggu_bayar' THEN 'menunggu_verifikasi' ELSE status END,
          updated_at = datetime('now')
          WHERE id = ?`,
    args: [bytesKeDataUrl(mime, bytes), id],
  });
  return c.json({ ok: true });
});

export default orders;
