// Klien Midtrans Snap (SANDBOX ONLY) + verifikasi webhook.

export interface SnapHasil {
  token: string;
  redirectUrl: string;
}

export interface SnapItem {
  id: string;
  name: string;
  price: number;
  quantity: number;
}

const SNAP_BASE = 'https://app.sandbox.midtrans.com/snap/v1/transactions';

// ponytail: hanya sandbox; hard-fail bila MIDTRANS_IS_PRODUCTION != 'false' dicek di pemanggil.

async function sha512Hex(text: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    'SHA-512',
    new TextEncoder().encode(text),
  );
  return [...new Uint8Array(digest)]
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

/** signature_key = SHA512(order_id + status_code + gross_amount + server_key). */
export async function verifikasiSignature(
  serverKey: string,
  orderId: string,
  statusCode: string,
  grossAmount: string,
  signatureKey: string,
): Promise<boolean> {
  if (!signatureKey) return false;
  const expected = await sha512Hex(orderId + statusCode + grossAmount + serverKey);
  return expected === signatureKey;
}

/**
 * Buat transaksi Snap. `grossAmount` harus integer rupiah sama dengan jual.total.
 * `orderId` unik, mis. RL-2026-0001-1766123456789.
 */
export async function buatSnapTransaction(
  serverKey: string,
  orderId: string,
  grossAmount: number,
  itemDetails: SnapItem[],
  customerName: string,
  finishUrl: string,
): Promise<SnapHasil> {
  const basic = btoa(`${serverKey}:`);
  const res = await fetch(SNAP_BASE, {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      accept: 'application/json',
      authorization: `Basic ${basic}`,
    },
    body: JSON.stringify({
      transaction_details: { order_id: orderId, gross_amount: grossAmount },
      item_details: itemDetails,
      customer_details: { first_name: customerName },
      // Halaman "kembali ke aplikasi" setelah bayar (bukan example.com bawaan).
      callbacks: { finish: finishUrl, unfinish: finishUrl, error: finishUrl },
    }),
  });
  if (!res.ok) throw new Error('snap-gagal');
  const json = (await res.json()) as { token?: string; redirect_url?: string };
  if (!json.token || !json.redirect_url) throw new Error('snap-tak-lengkap');
  return { token: json.token, redirectUrl: json.redirect_url };
}

/** Petakan transaction_status (+fraud_status) Midtrans ke status jual. null = abaikan. */
export function petakanStatusMidtrans(
  transactionStatus: string,
  fraudStatus: string,
):
  | 'diproses'
  | 'menunggu_bayar'
  | 'menunggu_verifikasi'
  | 'dibatalkan'
  | 'kedaluwarsa'
  | null {
  switch (transactionStatus) {
    case 'settlement':
      return 'diproses';
    case 'capture':
      return fraudStatus === 'accept' ? 'diproses' : 'menunggu_verifikasi';
    case 'pending':
      return 'menunggu_bayar';
    case 'deny':
    case 'cancel':
    case 'failure':
      return 'dibatalkan';
    case 'expire':
      return 'kedaluwarsa';
    default:
      return null;
  }
}
