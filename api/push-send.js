// POST {title, body, url} -> разослать Web Push всем сохранённым подпискам.
const webpush = require('web-push');
const lib = require('./_pushLib');

module.exports = async (req, res) => {
  lib.cors(res);
  if (req.method === 'OPTIONS') { res.status(204).end(); return; }
  if (req.method !== 'POST') { res.status(405).json({ ok: false, error: 'method not allowed' }); return; }
  try {
    const cfg = lib.vapidConfig();
    if (!cfg.configured) { res.status(503).json({ ok: false, error: 'VAPID not configured' }); return; }
    const subs = await lib.loadSubs();
    if (!subs) { res.status(503).json({ ok: false, error: 'DATABASE_URL not configured' }); return; }

    webpush.setVapidDetails(cfg.subject, cfg.pub, cfg.priv);
    const payload = JSON.stringify({
      title: (req.body && req.body.title) || 'Аина · Воронеж',
      body: (req.body && req.body.body) || 'Новая заявка с сайта',
      url: (req.body && req.body.url) || '/'
    });

    let sent = 0, pruned = 0;
    for (const s of subs) {
      try {
        await webpush.sendNotification(s.sub, payload);
        sent++;
      } catch (e) {
        if (e.statusCode === 404 || e.statusCode === 410) { await lib.deleteSub(s.endpoint); pruned++; }
      }
    }
    res.status(200).json({ ok: true, sent, total: subs.length, pruned });
  } catch (e) {
    res.status(500).json({ ok: false, error: String((e && e.message) || e) });
  }
};
