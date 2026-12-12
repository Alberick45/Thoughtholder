// Small GitHub helper for the release page. The token never leaves the server.
const REPO = process.env.GITHUB_REPO || 'Alberick45/Thoughtholder';

async function gh(path, { method = 'GET', body, accept } = {}) {
  const headers = {
    Accept: accept || 'application/vnd.github+json',
    'X-GitHub-Api-Version': '2022-11-28',
    'User-Agent': 'thoughtholder-admin',
  };
  const token = process.env.GITHUB_RELEASE_TOKEN;
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body) headers['Content-Type'] = 'application/json';
  const r = await fetch(`https://api.github.com/repos/${REPO}${path}`, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await r.text();
  if (!r.ok) {
    const err = new Error(`GitHub answered ${r.status} for ${method} ${path}`);
    err.status = r.status;
    err.detail = text.slice(0, 300);
    throw err;
  }
  return accept && accept.includes('sha') ? text.trim() : text ? JSON.parse(text) : {};
}

module.exports = { gh, REPO };
