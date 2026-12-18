import { Hono } from 'hono';
import type { AppEnv } from './lib/auth';
import admin from './routes/admin';
import addresses from './routes/addresses';
import auth from './routes/auth';
import legal from './routes/legal';
import orders from './routes/orders';
import payments from './routes/payments';
import products from './routes/products';
import shipping from './routes/shipping';

const app = new Hono<AppEnv>();
app.get('/health', (c) => c.json({ ok: true }));
// auth: '/auth/*' + '/me'; admin: '/admin/*' (guard use('*') otomatis hanya
// di bawah /admin; handler yang cocok tidak lewat guard).
app.route('/', auth);
app.route('/', products);
app.route('/shipping', shipping);
app.route('/addresses', addresses);
app.route('/orders', orders);
app.route('/', legal);
app.route('/', payments);
app.route('/admin', admin);

export default app;
