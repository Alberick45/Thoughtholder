// Run: node --test tool/release_api.test.js
const test = require('node:test');
const assert = require('node:assert');
const { groupVersions, checkPromote } = require('../api/_releases');

const rel = (tag, extra = {}) => ({
  tag_name: tag, prerelease: tag.includes('beta'), draft: false,
  published_at: '2026-12-12T10:00:00Z', html_url: `https://x/${tag}`, assets: [{ name: `${tag}.apk` }], ...extra,
});

const RELEASES = [
  rel('v1.7.6-beta.1'), rel('v1.7.6-beta.3'), rel('v1.7.6-beta.2'),
  rel('v1.7.5-beta.1'), rel('v1.7.5'),
  rel('beta-channel', { prerelease: true }),
  rel('v1.7.7-beta.1', { draft: true }),
];

test('groups by version, newest first, newest beta first', () => {
  const g = groupVersions(RELEASES);
  assert.deepStrictEqual(g.map((x) => x.version), ['1.7.6', '1.7.5']);
  assert.deepStrictEqual(g[0].betas.map((b) => b.tag), ['v1.7.6-beta.3', 'v1.7.6-beta.2', 'v1.7.6-beta.1']);
  assert.strictEqual(g[0].status, 'beta');
  assert.strictEqual(g[1].status, 'live');
  assert.strictEqual(g[1].live.tag, 'v1.7.5');
});

test('ignores drafts and the rolling beta-channel release', () => {
  const tags = JSON.stringify(groupVersions(RELEASES));
  assert.ok(!tags.includes('beta-channel'));
  assert.ok(!tags.includes('1.7.7'));
});

test('sorts versions numerically, not as text', () => {
  const g = groupVersions([rel('v1.9.0-beta.1'), rel('v1.10.0-beta.1')]);
  assert.deepStrictEqual(g.map((x) => x.version), ['1.10.0', '1.9.0']);
});

test('a pre-release can never count as live', () => {
  const g = groupVersions([rel('v2.0.0', { prerelease: true })]);
  assert.strictEqual(g.length, 0);
});

test('promotion: allowed for a beta-only version, picks the newest beta', () => {
  const r = checkPromote({ version: '1.7.6', confirm: '1.7.6', releases: RELEASES });
  assert.deepStrictEqual(r, { ok: true, betaTag: 'v1.7.6-beta.3' });
});

test('promotion refused: no beta yet (everything goes beta first)', () => {
  const r = checkPromote({ version: '1.8.0', confirm: '1.8.0', releases: RELEASES });
  assert.strictEqual(r.ok, false);
  assert.match(r.error, /beta first/);
});

test('promotion refused: already live', () => {
  const r = checkPromote({ version: '1.7.5', confirm: '1.7.5', releases: RELEASES });
  assert.strictEqual(r.ok, false);
  assert.match(r.error, /already live/);
});

test('promotion refused: confirmation not typed, or not a version', () => {
  assert.strictEqual(checkPromote({ version: '1.7.6', confirm: '', releases: RELEASES }).ok, false);
  assert.strictEqual(checkPromote({ version: '1.7.6', confirm: '1.7.5', releases: RELEASES }).ok, false);
  for (const bad of ['v1.7.6', '1.7', '1.7.6-beta.1', '../x', '', null, undefined, 5]) {
    assert.strictEqual(checkPromote({ version: bad, confirm: bad, releases: RELEASES }).ok, false);
  }
});

// ---- the endpoint, with a fake GitHub -------------------------------------------------
process.env.ADMIN_PASSWORD = 'right-password';
process.env.GITHUB_RELEASE_TOKEN = 'fake-token';
const { issueToken } = require('../api/_auth');
const promote = require('../api/promote');

function call(body, { token = issueToken() } = {}) {
  const res = { code: 0, json: null, headers: {} };
  res.setHeader = (k, v) => { res.headers[k] = v; };
  res.status = (c) => { res.code = c; return res; };
  res.json = (j) => { res.body = j; return res; };
  const req = { method: 'POST', headers: { authorization: `Bearer ${token}` }, body };
  return promote(req, res).then(() => res);
}

function fakeGitHub({ createStatus = 201 } = {}) {
  const calls = [];
  global.fetch = async (url, opts = {}) => {
    calls.push({ url: String(url), method: opts.method || 'GET', body: opts.body });
    const u = String(url);
    const reply = (status, text) => ({ ok: status < 400, status, text: async () => text });
    if (u.includes('/releases')) return reply(200, JSON.stringify(RELEASES));
    if (u.includes('/commits/')) return reply(200, 'a'.repeat(40));
    if (u.endsWith('/git/refs')) return reply(createStatus, '{}');
    return reply(404, '{}');
  };
  return calls;
}

test('endpoint: right password and confirmation creates the live tag on the beta commit', async () => {
  const calls = fakeGitHub();
  const res = await call({ version: '1.7.6', confirm: '1.7.6', password: 'right-password' });
  assert.strictEqual(res.code, 200);
  assert.strictEqual(res.body.tag, 'v1.7.6');
  const create = calls.find((c) => c.method === 'POST');
  assert.deepStrictEqual(JSON.parse(create.body), { ref: 'refs/tags/v1.7.6', sha: 'a'.repeat(40) });
  assert.ok(calls.some((c) => c.url.includes('/commits/v1.7.6-beta.3')));
});

test('endpoint: wrong password creates nothing', async () => {
  const calls = fakeGitHub();
  const res = await call({ version: '1.7.6', confirm: '1.7.6', password: 'nope' });
  assert.strictEqual(res.code, 403);
  assert.strictEqual(calls.length, 0);
});

test('endpoint: no session creates nothing', async () => {
  const calls = fakeGitHub();
  const res = await call({ version: '1.7.6', confirm: '1.7.6', password: 'right-password' }, { token: 'junk' });
  assert.strictEqual(res.code, 401);
  assert.strictEqual(calls.length, 0);
});

test('endpoint: a version with no beta is refused before anything is created', async () => {
  const calls = fakeGitHub();
  const res = await call({ version: '1.8.0', confirm: '1.8.0', password: 'right-password' });
  assert.strictEqual(res.code, 400);
  assert.ok(!calls.some((c) => c.method === 'POST'));
});

test('endpoint: a tag that already exists is reported, not hidden', async () => {
  fakeGitHub({ createStatus: 422 });
  const res = await call({ version: '1.7.6', confirm: '1.7.6', password: 'right-password' });
  assert.strictEqual(res.code, 409);
});

test('endpoint: switched off without the GitHub token', async () => {
  fakeGitHub();
  const saved = process.env.GITHUB_RELEASE_TOKEN;
  delete process.env.GITHUB_RELEASE_TOKEN;
  const res = await call({ version: '1.7.6', confirm: '1.7.6', password: 'right-password' });
  process.env.GITHUB_RELEASE_TOKEN = saved;
  assert.strictEqual(res.code, 500);
});
