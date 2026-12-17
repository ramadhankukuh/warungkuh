import { Hono } from 'hono';
import type { EnvBindings } from './db';
import products from './routes/products';

const app = new Hono<{ Bindings: EnvBindings }>();

app.get('/health', (c) => c.json({ ok: true }));
app.route('/', products);

export default app;
