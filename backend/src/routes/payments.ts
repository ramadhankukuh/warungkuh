import { Hono } from 'hono';
import { getDb } from '../db';
import type { AppEnv } from '../lib/auth';
import { petakanStatusMidtrans, verifikasiSignature } from '../lib/midtrans';

const payments = new Hono<AppEnv>();

// Halaman akhir pembayaran (dibuka browser setelah user selesai di Snap).
// Status asli tetap ditentukan webhook, halaman ini hanya penunjuk arah.
payments.get('/payments/midtrans/selesai', (c) => {
  return c.html(
    `<!DOCTYPE html>
<html lang="id">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<title>RasaLoka - Pembayaran</title>
<style>
  body { font-family: system-ui, sans-serif; display: grid; place-items: center;
         min-height: 100dvh; margin: 0; background: #f6e8dd; color: #231a14; }
  .kartu { background: #fff; border-radius: 20px; padding: 32px 24px;
           max-width: 340px; text-align: center; box-shadow: 0 10px 30px #0002; }
  .ikon { font-size: 44px; }
  p { line-height: 1.5; margin: 8px 0 16px; }
  small { color: #5a3a28; }
</style>
</head>
<body>
  <div class="kartu">
    <div class="ikon">✅</div>
    <h2 style="margin: 0 0 4px;">Terima kasih!</h2>
    <p>Status pembayaran diperiksa otomatis. Silakan kembali ke aplikasi <strong>RasaLoka</strong> untuk melihat nota.</p>
    <small>Bisa tutup halaman ini.</small>
  </div>
</body>
</html>`,
  );
});

// Webhook Midtrans: publik, diverifikasi signature. Harus idempoten.
payments.post('/payments/midtrans/notify', async (c) => {
  const serverKey = c.env.MIDTRANS_SERVER_KEY;
  if (!serverKey || c.env.MIDTRANS_IS_PRODUCTION !== 'false') {
    return c.json({ error: 'Layanan pembayaran belum dikonfigurasi di server' }, 500);
  }
  const body = await c.req.json<Record<string, unknown>>().catch(() => null);
  const orderId = String(body?.order_id ?? '');
  const statusCode = String(body?.status_code ?? '');
  const grossAmount = String(body?.gross_amount ?? '');
  const signatureKey = String(body?.signature_key ?? '');
  const transactionStatus = String(body?.transaction_status ?? '');
  const fraudStatus = String(body?.fraud_status ?? '');
  const paymentType = String(body?.payment_type ?? '');

  const oke = await verifikasiSignature(
    serverKey,
    orderId,
    statusCode,
    grossAmount,
    signatureKey,
  );
  if (!oke) return c.json({ error: 'Signature webhook tidak valid' }, 401);

  const statusBaru = petakanStatusMidtrans(transactionStatus, fraudStatus);
  if (statusBaru == null) return c.json({ ok: true, diabaikan: true });

  const db = getDb(c.env);
  const { rows } = await db.execute({
    sql: 'SELECT id, status, konsumen_id FROM jual WHERE midtrans_order_id = ?',
    args: [orderId],
  });
  if (rows.length === 0) return c.json({ error: 'Pesanan tidak ditemukan' }, 404);
  const jual = rows[0];
  const statusLama = String(jual.status);

  if (statusLama === statusBaru) return c.json({ ok: true }); // idempoten

  const batalkan =
    (statusBaru === 'dibatalkan' || statusBaru === 'kedaluwarsa') &&
    statusLama !== 'dibatalkan' &&
    statusLama !== 'kedaluwarsa';

  const stmts: Array<{ sql: string; args: Array<string | number | null> }> = [
    {
      sql: `UPDATE jual SET status = ?, payment_type = ?,
              diverifikasi_at = CASE WHEN ? = 'diproses'
                THEN COALESCE(diverifikasi_at, datetime('now'))
                ELSE diverifikasi_at END,
              updated_at = datetime('now')
            WHERE id = ?`,
      args: [statusBaru, paymentType || null, statusBaru, Number(jual.id)],
    },
  ];

  if (batalkan) {
    // Kembalikan stok (sekali saja, hanya saat pertama kali dibatalkan/kedaluwarsa).
    const { rows: detail } = await db.execute({
      sql: 'SELECT produk_id, qty FROM detailjual WHERE jual_id = ?',
      args: [Number(jual.id)],
    });
    for (const d of detail) {
      stmts.push({
        sql: 'UPDATE produk SET stok = stok + ? WHERE id = ?',
        args: [Number(d.qty), String(d.produk_id)],
      });
    }
  }

  await db.batch(stmts, 'write');
  return c.json({ ok: true });
});

export default payments;
