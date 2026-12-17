// JWT HS256 (Web Crypto) tanpa dependensi eksternal.
const encoder = new TextEncoder();

function b64url(input: string): string {
  return btoa(input).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/g, '');
}

function b64urlDecode(input: string): string {
  const pad = input.length % 4 === 0 ? '' : '='.repeat(4 - (input.length % 4));
  return atob(input.replace(/-/g, '+').replace(/_/g, '/') + pad);
}

async function sign(data: string, secret: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    'raw',
    encoder.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const mac = new Uint8Array(await crypto.subtle.sign('HMAC', key, encoder.encode(data)));
  let s = '';
  for (const b of mac) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/g, '');
}

export async function signJwt(
  payload: Record<string, unknown>,
  secret: string,
  ttlSeconds = 7 * 24 * 3600,
): Promise<string> {
  const header = b64url(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const body = b64url(
    JSON.stringify({ ...payload, exp: Math.floor(Date.now() / 1000) + ttlSeconds }),
  );
  const data = `${header}.${body}`;
  return `${data}.${await sign(data, secret)}`;
}

export function decodeJwt(token: string): {
  header: Record<string, unknown>;
  payload: Record<string, unknown>;
} | null {
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  try {
    return {
      header: JSON.parse(b64urlDecode(parts[0])),
      payload: JSON.parse(b64urlDecode(parts[1])),
    };
  } catch {
    return null;
  }
}

export async function verifyJwt(
  token: string,
  secret: string,
): Promise<Record<string, unknown> | null> {
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  const data = `${parts[0]}.${parts[1]}`;
  const expected = await sign(data, secret);
  // Bandingkan konstan-panjang agar tidak bocor lewat timing.
  let diff = expected.length === parts[2].length ? 0 : 1;
  for (let i = 0; i < expected.length && i < parts[2].length; i++) {
    diff |= expected.charCodeAt(i) ^ parts[2].charCodeAt(i);
  }
  if (diff !== 0) return null;
  let payload: Record<string, unknown>;
  try {
    payload = JSON.parse(b64urlDecode(parts[1]));
  } catch {
    return null;
  }
  const exp = payload.exp;
  if (typeof exp !== 'number' || exp < Math.floor(Date.now() / 1000)) return null;
  return payload;
}
