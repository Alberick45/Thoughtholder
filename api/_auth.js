// Shared helpers for the admin API. The leading underscore keeps Vercel from
// exposing this file as its own endpoint.
const crypto = require('crypto');

const SESSION_HOURS = 12;

function secret() {
  // ADMIN_SECRET signs sessions; fall back to the password so one variable is enough.
  return process.env.ADMIN_SECRET || process.env.ADMIN_PASSWORD || '';
}

function safeEqual(a, b) {
  const ha = crypto.createHash('sha256').update(String(a)).digest();
  const hb = crypto.createHash('sha256').update(String(b)).digest();
  return crypto.timingSafeEqual(ha, hb);
}

function sign(payload) {
  return crypto.createHmac('sha256', secret()).update(payload).digest('base64url');
}

function issueToken(now = Date.now()) {
  const exp = String(now + SESSION_HOURS * 3600 * 1000);
  return `${exp}.${sign(exp)}`;
}

function verifyToken(token, now = Date.now()) {
  if (!secret() || typeof token !== 'string') return false;
  const [exp, sig] = token.split('.');
  if (!exp || !sig || !/^\d+$/.test(exp)) return false;
  if (Number(exp) < now) return false;
  return safeEqual(sig, sign(exp));
}

function bearer(req) {
  const h = req.headers['authorization'] || '';
  return h.startsWith('Bearer ') ? h.slice(7) : '';
}

module.exports = { issueToken, verifyToken, safeEqual, bearer, SESSION_HOURS };
