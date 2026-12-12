// Pure rules for the release page: no network, no secrets, so they can be tested.
// The pipeline (.github/workflows/release.yml) decides the channel from the tag:
//   v1.7.6-beta.3  -> beta (testers only)      v1.7.6 -> live (everyone)
const BETA_RE = /^v(\d+)\.(\d+)\.(\d+)-beta\.(\d+)$/;
const LIVE_RE = /^v(\d+)\.(\d+)\.(\d+)$/;
const VERSION_RE = /^\d+\.\d+\.\d+$/;

const cmpVersion = (a, b) => {
  const pa = a.split('.').map(Number);
  const pb = b.split('.').map(Number);
  for (let i = 0; i < 3; i++) if (pa[i] !== pb[i]) return pb[i] - pa[i]; // newest first
  return 0;
};

/** Turns GitHub's release list into one entry per version: its betas and whether it is live. */
function groupVersions(releases) {
  const byVersion = new Map();
  const entry = (v) => {
    if (!byVersion.has(v)) byVersion.set(v, { version: v, betas: [], live: null });
    return byVersion.get(v);
  };
  for (const r of Array.isArray(releases) ? releases : []) {
    if (!r || r.draft) continue;
    const tag = String(r.tag_name || '');
    const info = {
      tag,
      date: r.published_at || r.created_at || null,
      url: r.html_url || '',
      assets: (r.assets || []).map((a) => a.name).filter(Boolean),
    };
    const beta = BETA_RE.exec(tag);
    if (beta) {
      entry(`${beta[1]}.${beta[2]}.${beta[3]}`).betas.push({ ...info, n: Number(beta[4]) });
      continue;
    }
    const live = LIVE_RE.exec(tag);
    if (live && !r.prerelease) entry(`${live[1]}.${live[2]}.${live[3]}`).live = info;
  }
  return [...byVersion.values()]
    .map((e) => ({
      ...e,
      betas: e.betas.sort((a, b) => b.n - a.n),
      status: e.live ? 'live' : 'beta',
    }))
    .sort((a, b) => cmpVersion(a.version, b.version));
}

/**
 * May this version be made live? Only a version that already went out as a beta, and is
 * not live yet. Returns { ok: true, betaTag } (the newest beta, which is what gets promoted)
 * or { ok: false, error } in plain words.
 */
function checkPromote({ version, confirm, releases }) {
  if (typeof version !== 'string' || !VERSION_RE.test(version)) {
    return { ok: false, error: 'That is not a version like 1.7.6.' };
  }
  if (confirm !== version) {
    return { ok: false, error: `Type ${version} to confirm.` };
  }
  const found = groupVersions(releases).find((g) => g.version === version);
  if (!found || found.betas.length === 0) {
    return { ok: false, error: `Version ${version} has no beta build yet. Everything goes beta first.` };
  }
  if (found.live) {
    return { ok: false, error: `Version ${version} is already live.` };
  }
  return { ok: true, betaTag: found.betas[0].tag };
}

module.exports = { groupVersions, checkPromote, cmpVersion, VERSION_RE };
