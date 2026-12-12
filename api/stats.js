// GET /api/stats?days=30  (Authorization: Bearer <token>)
// Reads the numbers GoatCounter already collects and returns one tidy summary.
const { verifyToken, bearer } = require('./_auth');

const SITE = process.env.GOATCOUNTER_URL || 'https://thoughtholder.goatcounter.com';
const DOWNLOAD_EVENTS = { 'download-windows': 'Windows', 'download-apk': 'Android' };

async function gc(path, params) {
  const url = new URL(`${SITE}/api/v0/${path}`);
  Object.entries(params).forEach(([k, v]) => url.searchParams.set(k, v));
  const r = await fetch(url, {
    headers: { Authorization: `Bearer ${process.env.GOATCOUNTER_TOKEN}`, 'Content-Type': 'application/json' },
  });
  if (!r.ok) throw new Error(`GoatCounter ${path} answered ${r.status}`);
  return r.json();
}

const rows = (j) => (j && Array.isArray(j.stats) ? j.stats : []).map((s) => ({ name: s.name || '(unknown)', count: s.count || 0 }));

function summarise({ total, hits, refs, locations, browsers, systems, languages }) {
  const pages = [];
  const downloads = { Windows: 0, Android: 0 };
  const perDay = {};
  for (const h of (hits && hits.hits) || []) {
    const path = String(h.path || '');
    if (h.event) {
      const key = DOWNLOAD_EVENTS[path.replace(/^\//, '')];
      if (key) downloads[key] += h.count || 0;
      continue;
    }
    pages.push({ name: path || '/', count: h.count || 0 });
    for (const d of h.stats || []) perDay[d.day] = (perDay[d.day] || 0) + (d.daily || 0);
  }
  // GoatCounter's `total` counts download clicks (events) as visitors too, so take them back out.
  const visits = Math.max(0, ((total && total.total) || 0) - ((total && total.total_events) || 0));
  const downloadTotal = downloads.Windows + downloads.Android;
  return {
    visits,
    downloads: { ...downloads, total: downloadTotal },
    conversionPct: visits ? Math.round((downloadTotal / visits) * 1000) / 10 : 0,
    daily: Object.keys(perDay).sort().map((day) => ({ day, count: perDay[day] })),
    pages,
    sources: rows(refs),
    countries: rows(locations),
    browsers: rows(browsers),
    systems: rows(systems),
    languages: rows(languages),
  };
}

module.exports = async (req, res) => {
  res.setHeader('Cache-Control', 'no-store');
  if (!verifyToken(bearer(req))) return res.status(401).json({ error: 'Please sign in again.' });
  if (!process.env.GOATCOUNTER_TOKEN) {
    return res.status(500).json({ error: 'GOATCOUNTER_TOKEN is not set on the server.' });
  }
  const days = Math.min(Math.max(parseInt(req.query.days, 10) || 30, 1), 365);
  const end = new Date();
  const start = new Date(end.getTime() - days * 86400000);
  const range = { start: start.toISOString(), end: end.toISOString() };
  try {
    const [total, hits, refs, locations, browsers, systems, languages] = await Promise.all([
      gc('stats/total', range),
      gc('stats/hits', { ...range, limit: 100 }),
      gc('stats/toprefs', range),
      gc('stats/locations', range),
      gc('stats/browsers', range),
      gc('stats/systems', range),
      gc('stats/languages', range),
    ]);
    return res.status(200).json({ days, ...summarise({ total, hits, refs, locations, browsers, systems, languages }) });
  } catch (e) {
    return res.status(502).json({ error: String(e.message || e) });
  }
};

module.exports.summarise = summarise;
