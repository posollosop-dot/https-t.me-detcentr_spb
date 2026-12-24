// POST {subscription} -> сохранить подписку устройства. DELETE {endpoint} -> отписаться.
const lib = require('./_pushLib');

module.exports = async (req, res) => {
  lib.cors(res);
  if (req.method === 'OPTIONS') { res.status(204).end(); return; }
  try {
    if (req.method === 'POST') {
      const sub = (req.body && req.body.subscription) || req.body;
      if (!sub || !sub.endpoint) { res.status(400).json({ ok: false, error: 'no subscription' }); return; }
      const ok = await lib.saveSub(sub);
      if (!ok) { res.status(503).json({ ok: false, error: 'DATABASE_URL not configured' }); return; }
      res.status(200).json({ ok: true });
      return;
    }
    if (req.method === 'DELETE') {
      const ep = req.body && req.body.endpoint;
      if (ep) await lib.deleteSub(ep);
      res.status(200).json({ ok: true });
      return;
    }
    res.status(405).json({ ok: false, error: 'method not allowed' });
  } catch (e) {
    res.status(500).json({ ok: false, error: String((e && e.message) || e) });
  }
};
