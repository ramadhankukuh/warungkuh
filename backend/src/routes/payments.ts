import { Hono } from 'hono';
import { getDb } from '../db';
import type { AppEnv } from '../lib/auth';
import { petakanStatusMidtrans, verifikasiSignature } from '../lib/midtrans';

const payments = new Hono<AppEnv>();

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
      sql: `UPDATE jual SET status = ?, payment_type = ?, updated_at = datetime('now')
            WHERE id = ?`,
      args: [statusBaru, paymentType || null, Number(jual.id)],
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
