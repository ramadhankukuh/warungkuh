// Proxy RajaOngkir (Komerce) + cache in-memory singkat untuk hemat kuota.
const TTL_MS = 10 * 60 * 1000;

const cache = new Map<string, { at: number; data: unknown }>();

async function cached<T>(k: string, ttlMs: number, fetcher: () => Promise<T>): Promise<T> {
  const hit = cache.get(k);
  const now = Date.now();
  if (hit && now - hit.at < ttlMs) return hit.data as T;
  const data = await fetcher();
  cache.set(k, { at: now, data });
  return data;
}

export interface Destinasi {
  id: number;
  label: string;
}

export interface TarifOpsi {
  kurir: string;
  kode: string;
  layanan: string;
  deskripsi: string;
  tarif: number;
  etd: string;
}

export function baseUrl(env: { RAJAONGKIR_BASE_URL?: string }): string {
  return env.RAJAONGKIR_BASE_URL ?? 'https://rajaongkir.komerce.id/api/v1';
}

export interface RajaOngkirEnv {
  RAJAONGKIR_API_KEY?: string;
  RAJAONGKIR_BASE_URL?: string;
  ORIGIN_DESTINATION_ID?: string;
}

/** Ambil env proxy ongkir; origin NaN berarti belum dikonfigurasi. */
export function envProxy(env: RajaOngkirEnv) {
  return {
    apiKey: env.RAJAONGKIR_API_KEY,
    base: baseUrl(env),
    origin: Number(env.ORIGIN_DESTINATION_ID ?? ''),
  };
}

// GET /destination/domestic-destination?search=... (hasil level sub-district).
export async function cariDestinasi(
  apiKey: string,
  base: string,
  q: string,
  limit = 8,
): Promise<Destinasi[]> {
  return cached(`dst|${q}|${limit}`, TTL_MS, async () => {
    const res = await fetch(
      `${base}/destination/domestic-destination?search=${encodeURIComponent(q)}&limit=${limit}&offset=0`,
      { headers: { key: apiKey } },
    );
    if (!res.ok) throw new Error('destinasi-gagal');
    const json = (await res.json()) as { data?: Array<Record<string, unknown>> | null };
    return (json.data ?? [])
      .map((d) => ({
        id: Number(d.id),
        label: String(d.label ?? d.subdistrict_name ?? ''),
      }))
      .filter((d) => Number.isFinite(d.id) && d.label.length > 0);
  });
}

// Nama kurir ringkas untuk tampilan (nota/admin); nama panjang dari API
// (mis. "Jalur Nugraha Ekakurir (JNE)") tidak muat di label.
export function namaKurir(kode: string, cadangan: string): string {
  const peta: Record<string, string> = {
    jne: 'JNE',
    jnt: 'J&T',
    sicepat: 'SiCepat',
    wahana: 'Wahana',
  };
  return peta[kode.toLowerCase()] ?? cadangan;
}

// POST /calculate/domestic-cost (form-urlencoded, berat gram).
// `fresh` = lewati cache baca (tetap diisi ulang) untuk tarik ulang tarif.
export async function hitungOngkir(
  apiKey: string,
  base: string,
  origin: number,
  destination: number,
  weightGram: number,
  courier = 'jne:jnt:sicepat:wahana',
  fresh = false,
): Promise<TarifOpsi[]> {
  const key = `cost|${origin}|${destination}|${weightGram}|${courier}`;
  const ambil = async (): Promise<TarifOpsi[]> => {
    const body = new URLSearchParams({
      origin: String(origin),
      destination: String(destination),
      weight: String(weightGram),
      courier,
      price: 'lowest',
    });
    const res = await fetch(`${base}/calculate/domestic-cost`, {
      method: 'POST',
      headers: { key: apiKey, 'content-type': 'application/x-www-form-urlencoded' },
      body,
    });
    if (!res.ok) throw new Error('ongkir-gagal');
    const json = (await res.json()) as { data?: Array<Record<string, unknown>> | null };
    if (!Array.isArray(json.data)) return [];
    return json.data
      .map((d) => ({
        kurir: namaKurir(String(d.code ?? ''), String(d.name ?? '')),
        kode: String(d.code ?? ''),
        layanan: String(d.service ?? ''),
        deskripsi: String(d.description ?? ''),
        tarif: Number(d.cost ?? 0),
        etd: String(d.etd ?? ''),
      }))
      // ponytail: sembunyikan layanan bersyarat berat (JTR<130, JTR>130, dst.)
      // yang membingungkan dipilih; tambahkan filter layanan lain bila perlu.
      .filter((d) => Number.isFinite(d.tarif) && d.tarif > 0 && !/[<>]/.test(d.layanan));
  };
  if (fresh) {
    const data = await ambil();
    cache.set(key, { at: Date.now(), data });
    return data;
  }
  return cached(key, TTL_MS, ambil);
}

export interface Wilayah {
  id: number;
  nama: string;
}

// Hierarki wilayah RajaOngkir (province -> city -> district); data jarang
// berubah, cache 24 jam. Semua level balikin { data: [{ id, name }] }.
const TTL_WILAYAH = 24 * 60 * 60 * 1000;

async function ambilWilayah(
  apiKey: string,
  base: string,
  path: string,
): Promise<Wilayah[]> {
  return cached(`wil|${path}`, TTL_WILAYAH, async () => {
    const res = await fetch(`${base}/destination/${path}`, { headers: { key: apiKey } });
    if (!res.ok) throw new Error('wilayah-gagal');
    const json = (await res.json()) as { data?: Array<Record<string, unknown>> | null };
    return (json.data ?? [])
      .map((d) => ({ id: Number(d.id), nama: String(d.name ?? '') }))
      .filter((d) => Number.isFinite(d.id) && d.id > 0 && d.nama.length > 0);
  });
}

export const daftarProvinsi = (apiKey: string, base: string) =>
  ambilWilayah(apiKey, base, 'province');

export const daftarKota = (apiKey: string, base: string, provinceId: number) =>
  ambilWilayah(apiKey, base, `city/${provinceId}`);

export const daftarKecamatan = (apiKey: string, base: string, cityId: number) =>
  ambilWilayah(apiKey, base, `district/${cityId}`);
