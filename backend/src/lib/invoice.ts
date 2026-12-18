/**
 * Prefix tanggal invoice (WIB / UTC+7): RL + dd + mm + yy.
 * Contoh 18 Desember 2026 -> RL181226.
 */
export function prefixInvoice(tanggal: Date = new Date()): string {
  // Supaya pergantian hari mengikuti tanggal lokal Indonesia, bukan UTC.
  const wib = new Date(tanggal.getTime() + 7 * 60 * 60 * 1000);
  const dd = String(wib.getUTCDate()).padStart(2, '0');
  const mm = String(wib.getUTCMonth() + 1).padStart(2, '0');
  const yy = String(wib.getUTCFullYear() % 100).padStart(2, '0');
  return `RL${dd}${mm}${yy}`;
}

/** Nomor invoice lengkap: prefix tanggal + urutan harian, mis. RL1812261. */
export function buatInvoice(tanggal: Date, urutan: number): string {
  return `${prefixInvoice(tanggal)}${urutan}`;
}
