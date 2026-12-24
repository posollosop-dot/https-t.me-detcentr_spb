// Shared helpers for Web Push: VAPID config + subscription storage (Neon via DATABASE_URL).
let pool = null;

function vapidConfig() {
  const pub = process.env.VAPID_PUBLIC_KEY || '';
  const priv = process.env.VAPID_PRIVATE_KEY || '';
  const subject = process.env.VAPID_SUBJECT || 'mailto:posolosop@yandex.ru';
  return { pub, priv, subject, configured: !!(pub && priv) };
}

function getPool() {
  if (!process.env.DATABASE_URL) return null;
  if (!pool) {
    const { Pool } = require('pg');
    pool = new Pool({ connectionString: process.env.DATABASE_URL, ssl: { rejectUnauthorized: false }, max: 2 });
  }
  return pool;
}

async function ensureTable(p) {
  await p.query("CREATE TABLE IF NOT EXISTS push_subs (endpoint text PRIMARY KEY, sub jsonb NOT NULL, created_at timestamptz DEFAULT now())");
}

async function loadSubs() {
  const p = getPool();
  if (!p) return null;
  await ensureTable(p);
  const r = await p.query("SELECT endpoint, sub FROM push_subs");
  return r.rows.map((x) => ({ endpoint: x.endpoint, sub: x.sub }));
}

async function saveSub(sub) {
  const p = getPool();
  if (!p) return false;
  await ensureTable(p);
  await p.query(
    "INSERT INTO push_subs (endpoint, sub) VALUES ($1, $2) ON CONFLICT (endpoint) DO UPDATE SET sub = EXCLUDED.sub, created_at = now()",
    [sub.endpoint, JSON.stringify(sub)]
  );
  return true;
}

async function deleteSub(ep) {
  const p = getPool();
  if (!p) return false;
  await ensureTable(p);
  await p.query("DELETE FROM push_subs WHERE endpoint = $1", [ep]);
  return true;
}

function cors(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET,POST,DELETE,OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
}

module.exports = { vapidConfig, getPool, ensureTable, loadSubs, saveSub, deleteSub, cors };
