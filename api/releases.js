// GET /api/releases  (Authorization: Bearer <token>)
// Lists every version with its beta builds and whether it is live, plus the latest build runs.
const { verifyToken, bearer } = require('./_auth');
const { groupVersions } = require('./_releases');
const { gh, REPO } = require('./_github');

module.exports = async (req, res) => {
  res.setHeader('Cache-Control', 'no-store');
  if (req.method !== 'GET') return res.status(405).json({ error: 'GET only' });
  if (!verifyToken(bearer(req))) return res.status(401).json({ error: 'Please sign in.' });
  try {
    const [releases, runs] = await Promise.all([
      gh('/releases?per_page=100'),
      gh('/actions/workflows/release.yml/runs?per_page=12').catch(() => ({ workflow_runs: [] })),
    ]);
    return res.status(200).json({
      repo: REPO,
      canPromote: Boolean(process.env.GITHUB_RELEASE_TOKEN),
      versions: groupVersions(releases),
      builds: (runs.workflow_runs || []).map((w) => ({
        tag: w.head_branch, // for a tag push this holds the tag name
        status: w.status,
        conclusion: w.conclusion,
        startedAt: w.run_started_at || w.created_at,
        url: w.html_url,
      })),
    });
  } catch (e) {
    return res.status(502).json({ error: `Could not read GitHub (${e.status || 'network'}).` });
  }
};
