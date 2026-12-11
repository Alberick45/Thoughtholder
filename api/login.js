// POST /api/login  { password }  ->  { token }
const { issueToken, safeEqual } = require('./_auth');

module.exports = async (req, res) => {
  res.setHeader('Cache-Control', 'no-store');
  if (req.method !== 'POST') return res.status(405).json({ error: 'POST only' });
  if (!process.env.ADMIN_PASSWORD) {
    return res.status(500).json({ error: 'ADMIN_PASSWORD is not set on the server.' });
  }
  const body = typeof req.body === 'string' ? safeParse(req.body) : req.body || {};
  const ok = typeof body.password === 'string' && safeEqual(body.password, process.env.ADMIN_PASSWORD);
  if (!ok) {
    await new Promise((r) => setTimeout(r, 900)); // slow down guessing
    return res.status(401).json({ error: 'Wrong password.' });
  }
  return res.status(200).json({ token: issueToken() });
};

function safeParse(s) {
  try { return JSON.parse(s); } catch { return {}; }
}
