import type { Context, Next } from 'hono';
import type { EnvBindings } from '../db';
import { verifyJwt } from './jwt';

export interface UserPayload {
  sub: number;
  role: 'admin' | 'konsumen';
}

export interface AppEnv {
  Bindings: EnvBindings;
  Variables: { user: UserPayload };
}

export async function requireAuth(c: Context<AppEnv>, next: Next) {
  const header = c.req.header('Authorization') ?? '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : '';
  const payload = token ? await verifyJwt(token, c.env.JWT_SECRET) : null;
  if (!payload || typeof payload.sub !== 'number') {
    return c.json({ error: 'Sesi berakhir, silakan login ulang' }, 401);
  }
  c.set('user', payload as unknown as UserPayload);
  await next();
}

export async function requireAdmin(c: Context<AppEnv>, next: Next) {
  if (c.get('user').role !== 'admin') {
    return c.json({ error: 'Khusus admin' }, 403);
  }
  await next();
}
