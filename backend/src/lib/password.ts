// Hash password PBKDF2-SHA256 (Web Crypto), format kompatibel dengan
// backend/scripts/seed-admin.mjs: pbkdf2_sha256$<iter>$<saltB64>$<hashB64>
const ITER_DEFAULT = 100000;
const encoder = new TextEncoder();

function toB64(bytes: Uint8Array): string {
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s);
}

function fromB64(b64: string): Uint8Array<ArrayBuffer> {
  const s = atob(b64);
  const out = new Uint8Array(new ArrayBuffer(s.length));
  for (let i = 0; i < s.length; i++) out[i] = s.charCodeAt(i);
  return out;
}

async function derive(
  password: string,
  salt: Uint8Array<ArrayBuffer>,
  iterations: number,
): Promise<ArrayBuffer> {
  const key = await crypto.subtle.importKey(
    'raw',
    encoder.encode(password),
    'PBKDF2',
    false,
    ['deriveBits'],
  );
  return crypto.subtle.deriveBits(
    { name: 'PBKDF2', hash: 'SHA-256', salt, iterations },
    key,
    256,
  );
}

export async function hashPassword(password: string): Promise<string> {
  const salt = crypto.getRandomValues(new Uint8Array(16));
  const hash = new Uint8Array(await derive(password, salt, ITER_DEFAULT));
  return `pbkdf2_sha256$${ITER_DEFAULT}$${toB64(salt)}$${toB64(hash)}`;
}

export async function verifyPassword(password: string, stored: string): Promise<boolean> {
  const [alg, iter, saltB64, hashB64] = stored.split('$');
  if (alg !== 'pbkdf2_sha256' || !iter || !saltB64 || !hashB64) return false;
  const iterations = Number(iter);
  if (!Number.isFinite(iterations) || iterations <= 0) return false;
  const hash = new Uint8Array(await derive(password, fromB64(saltB64), iterations));
  const got = toB64(hash);
  // Bandingkan konstan-panjang agar tidak bocor lewat timing.
  let diff = got.length === hashB64.length ? 0 : 1;
  for (let i = 0; i < got.length && i < hashB64.length; i++) {
    diff |= got.charCodeAt(i) ^ hashB64.charCodeAt(i);
  }
  return diff === 0;
}
