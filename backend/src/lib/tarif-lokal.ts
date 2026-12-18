// Tabel tarif lokal (cadangan tanpa RajaOngkir) — mirror lib/data/shipping.dart.
const tarifDasar: Record<string, number> = { reguler: 5000, ekspres: 9000, ambil: 0 };
const faktorJarakLokal: Record<string, number> = {
  'Semarang Tengah': 0,
  'Semarang Timur': 0,
  'Tembalang, Semarang': 2000,
  'Pedurungan, Semarang': 3500,
  'Ngaliyan, Semarang': 4000,
  'Mranggen, Demak': 6000,
};

/** Ongkir tarif lokal: paket + faktor jarak tujuan; null bila paket/tujuan tak dikenal. */
export function ongkirLokal(paketId: string, tujuanLabel: string): number | null {
  const dasar = tarifDasar[paketId];
  if (dasar === undefined) return null;
  if (paketId === 'ambil') return 0;
  const faktor = faktorJarakLokal[tujuanLabel];
  if (faktor === undefined) return null;
  return dasar + faktor;
}
