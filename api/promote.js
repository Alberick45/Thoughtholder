// POST /api/promote  { version, confirm, password }  (Authorization: Bearer <token>)
// Makes a beta live by creating the public tag (v1.7.6) on the same commit as its newest beta.
// The existing pipeline then verifies, builds and publishes it, exactly as when tagging by hand.
const { verifyToken, bearer, safeEqual } = require('./_auth');
const { checkPromote } = require('./_releases');
const { gh, REPO } = require('./_github');

module.exports = async (req, res) => {
  res.setHeader('Cache-Control', 'no-store');
  if (req.method !== 'POST') return res.status(405).json({ error: 'POST only' });
  if (!verifyToken(bearer(req))) return res.status(401).json({ error: 'Please sign in again.' });
  if (!process.env.GITHUB_RELEASE_TOKEN) {
    return res.status(500).json({ error: 'GITHUB_RELEASE_TOKEN is not set on the server, so going live is switched off.' });
  }
  const body = typeof req.body === 'string' ? safeParse(req.body) : req.body || {};

  // Going live reaches every user, so ask for the password again, not only the session.
  const okPassword = typeof body.password === 'string' && process.env.ADMIN_PASSWORD
    && safeEqual(body.password, process.env.ADMIN_PASSWORD);
  if (!okPassword) {
    await new Promise((r) => setTimeout(r, 900));
    return res.status(403).json({ error: 'Wrong password.' });
  }

  try {
    const releases = await gh('/releases?per_page=100');
    const plan = checkPromote({ version: body.version, confirm: body.confirm, releases });
    if (!plan.ok) return res.status(400).json({ error: plan.error });

    const sha = await gh(`/commits/${encodeURIComponent(plan.betaTag)}`, { accept: 'application/vnd.github.sha' });
    if (!/^[0-9a-f]{40}$/.test(sha)) return res.status(502).json({ error: 'Could not find the beta commit.' });

    const liveTag = `v${body.version}`;
    await gh('/git/refs', { method: 'POST', body: { ref: `refs/tags/${liveTag}`, sha } });
    return res.status(200).json({
      ok: true,
      tag: liveTag,
      from: plan.betaTag,
      actions: `https://github.com/${REPO}/actions`,
    });
  } catch (e) {
    if (e.status === 422) return res.status(409).json({ error: 'That live tag already exists.' });
    if (e.status === 401 || e.status === 403 || e.status === 404) {
      return res.status(502).json({ error: 'GitHub refused. Check that GITHUB_RELEASE_TOKEN can write to this repository\'s contents.' });
    }
    return res.status(502).json({ error: `Could not go live (${e.status || 'network'}).` });
  }
};

function safeParse(s) {
  try { return JSON.parse(s); } catch { return {}; }
}
