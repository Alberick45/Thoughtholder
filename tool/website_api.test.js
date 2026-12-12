'use strict';
// Tests for the admin analytics API (api/stats.js). Run: node --test tool/website_api.test.js
const test = require('node:test');
const assert = require('node:assert');
const { summarise } = require('../api/stats.js');

const hits = {
  hits: [
    { path: '/', count: 100, stats: [{ day: '2026-12-01', daily: 40 }, { day: '2026-12-02', daily: 60 }] },
    { path: 'download-windows', event: true, count: 7, stats: [] },
    { path: 'download-apk', event: true, count: 3, stats: [] },
  ],
};
const empty = { stats: [] };
const run = (total, h = hits) => summarise({ total, hits: h, refs: empty, locations: empty, browsers: empty, systems: empty, languages: empty });

test('visits do not include download clicks (GoatCounter counts events in its total)', () => {
  const r = run({ total: 110, total_events: 10 });
  assert.strictEqual(r.visits, 100);
  assert.deepStrictEqual(r.downloads, { Windows: 7, Android: 3, total: 10 });
  assert.strictEqual(r.conversionPct, 10);
});

test('only downloads and no visits shows 0 visits, not the download count', () => {
  const r = run({ total: 10, total_events: 10 }, { hits: hits.hits.filter((h) => h.event) });
  assert.strictEqual(r.visits, 0);
  assert.strictEqual(r.conversionPct, 0);
  assert.strictEqual(r.downloads.total, 10);
});

test('daily chart sums page visits only, never events', () => {
  assert.deepStrictEqual(run({ total: 110, total_events: 10 }).daily, [{ day: '2026-12-01', count: 40 }, { day: '2026-12-02', count: 60 }]);
});

test('missing or empty GoatCounter answers do not crash', () => {
  const r = run(null, null);
  assert.strictEqual(r.visits, 0);
  assert.deepStrictEqual(r.pages, []);
});
