import { Hono } from 'hono';
import type { AppEnv } from './lib/auth';
import admin from './routes/admin';
import auth from './routes/auth';
import orders from './routes/orders';
import payments from './routes/payments';
import products from './routes/products';
import shipping from './routes/shipping';

const app = new Hono<AppEnv>();
app.get('/health', (c) => c.json({ ok: true }));
// auth: '/auth/*' + '/me'; admin: '/admin/*' (guard use('*') di akhir supaya
// path tak dikenal tetap terjaga, handler yang cocok tidak lewat guard).
app.route('/', auth);
app.route('/', products);
app.route('/shipping', shipping);
app.route('/orders', orders);
app.route('/', payments);
app.route('/', admin);

export default app;
