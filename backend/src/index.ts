import { Hono } from 'hono';
import type { AppEnv } from './lib/auth';
import admin from './routes/admin';
import auth from './routes/auth';
import products from './routes/products';
import shipping from './routes/shipping';

const app = new Hono<AppEnv>();

app.get('/health', (c) => c.json({ ok: true }));
app.route('/', auth);
app.route('/', products);
app.route('/', shipping);
app.route('/', admin);

export default app;
