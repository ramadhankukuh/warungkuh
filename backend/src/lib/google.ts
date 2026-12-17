// Verifikasi ID token Google: tanda tangan RSA (JWKS), aud, iss, exp.
// Tidak memakai dependensi eksternal.
import { decodeJwt } from './jwt';

const JWKS_URL = 'https://www.googleapis.com/oauth2/v3/certs';
const ISSUERS = ['accounts.google.com', 'https://accounts.google.com'];

const encoder = new TextEncoder();

export interface GoogleClaims {
  sub: string;
  email?: string;
  name?: string;
  picture?: string;
}

function sigBytes(s: string): Uint8Array<ArrayBuffer> {
  const pad = s.length % 4 === 0 ? '' : '='.repeat(4 - (s.length % 4));
  const b64 = s.replace(/-/g, '+').replace(/_/g, '/') + pad;
  const bin = atob(b64);
  const out = new Uint8Array(new ArrayBuffer(bin.length));
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

export async function verifyGoogleIdToken(
  idToken: string,
  clientId: string,
): Promise<GoogleClaims | null> {
  const decoded = decodeJwt(idToken);
  if (!decoded) return null;
  const { header, payload } = decoded;
  const kid = typeof header.kid === 'string' ? header.kid : '';

  const res = await fetch(JWKS_URL);
  if (!res.ok) return null;
  const jwks = (await res.json()) as { keys?: Array<Record<string, unknown>> };
  const key = jwks.keys?.find((k) => k.kid === kid);
  if (!key) return null;

  const cryptoKey = await crypto.subtle.importKey(
    'jwk',
    key as unknown as JsonWebKey,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['verify'],
  );
  const [h, p, s] = idToken.split('.');
  const ok = await crypto.subtle.verify(
    'RSASSA-PKCS1-v1_5',
    cryptoKey,
    sigBytes(s),
    encoder.encode(`${h}.${p}`),
  );
  if (!ok) return null;

  if (!ISSUERS.includes(String(payload.iss ?? ''))) return null;
  if (payload.aud !== clientId) return null;
  const exp = payload.exp;
  if (typeof exp !== 'number' || exp < Math.floor(Date.now() / 1000)) return null;
  if (typeof payload.sub !== 'string') return null;

  return {
    sub: payload.sub,
    email: typeof payload.email === 'string' ? payload.email : undefined,
    name: typeof payload.name === 'string' ? payload.name : undefined,
    picture: typeof payload.picture === 'string' ? payload.picture : undefined,
  };
}
