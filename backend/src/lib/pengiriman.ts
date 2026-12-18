export interface ProgresKirim {
  tahap: number;
  totalTahap: number;
  label: string;
  detail: string;
  selesai: boolean;
}

/**
 * Durasi tiap tahap simulasi pengiriman (detik sejak paket diserahkan ke
 * kurir): diserahkan -> dalam perjalanan -> tiba di tujuan -> diterima.
 * Sengaja dipercepat agar alur presentasi/demo terlihat.
 */
export const DETIK_TAHAP = [0, 30, 90, 180] as const;

const TAHAP = [
  { label: 'Dalam pengiriman', detail: 'Paket diserahkan ke kurir' },
  { label: 'Dalam pengiriman', detail: 'Paket dalam perjalanan menuju tujuan' },
  { label: 'Tiba di tujuan', detail: 'Paket tiba di kota tujuan, menunggu diterima pembeli' },
  { label: 'Selesai', detail: 'Paket diterima pembeli' },
] as const;

/** Parse datetime SQLite (UTC tanpa akhiran Z) menjadi milidetik epoch. */
export function parseWaktuDb(nilai: unknown): number {
  const s = String(nilai ?? '').trim();
  if (!s) return NaN;
  const iso = s.includes('T') ? s : s.replace(' ', 'T');
  return Date.parse(
    iso.endsWith('Z') || /[+-]\d{2}:\d{2}$/.test(iso) ? iso : `${iso}Z`,
  );
}

/**
 * Simulasi progres paket ekspedisi. Null untuk ambil di warung atau pesanan
 * yang belum diserahkan ke kurir (dikirim_at kosong).
 */
export function simulasiPengiriman(
  status: string,
  kurir: string | null | undefined,
  dikirimAt: string | null | undefined,
  now: Date = new Date(),
): ProgresKirim | null {
  if (!kurir || !dikirimAt) return null;
  const mulai = parseWaktuDb(dikirimAt);
  if (!Number.isFinite(mulai)) return null;
  const detik = Math.max(0, (now.getTime() - mulai) / 1000);
  let idx = 0;
  for (let i = DETIK_TAHAP.length - 1; i >= 0; i--) {
    if (detik >= DETIK_TAHAP[i]) {
      idx = i;
      break;
    }
  }
  if (status === 'selesai') idx = TAHAP.length - 1;
  const info = TAHAP[idx];
  const detail =
    idx === 0
      ? `${info.detail} ${kurir}.`
      : `${info.detail}.`;
  return {
    tahap: idx + 1,
    totalTahap: TAHAP.length,
    label: info.label,
    detail,
    selesai: idx === TAHAP.length - 1,
  };
}

interface DbLike {
  execute(q: {
    sql: string;
    args: Array<string | number>;
  }): Promise<{ rowsAffected?: number }>;
}

/**
 * Tandai `selesai` pesanan ekspedisi yang simulasi pengirimannya sudah
 * diterima pembeli. Dipanggil lazy saat membaca daftar/detail pesanan
 * (idempoten, aman dipanggil berulang).
 */
export async function sinkronSimulasi(
  db: DbLike,
  rows: Array<Record<string, unknown>>,
  now: Date = new Date(),
): Promise<void> {
  const ids: number[] = [];
  for (const r of rows) {
    if (String(r.status) !== 'diproses') continue;
    const p = simulasiPengiriman(
      String(r.status),
      r.kurir == null ? null : String(r.kurir),
      r.dikirim_at == null ? null : String(r.dikirim_at),
      now,
    );
    if (p?.selesai) {
      ids.push(Number(r.id));
      r.status = 'selesai';
    }
  }
  if (ids.length === 0) return;
  await db.execute({
    sql: `UPDATE jual SET status = 'selesai', updated_at = datetime('now')
           WHERE status = 'diproses' AND id IN (${ids.map(() => '?').join(', ')})`,
    args: ids,
  });
}
