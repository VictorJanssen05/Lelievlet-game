/* global window, document */ // the functions passed to page.evaluate run in the browser
// Starts the real game in a headless browser and checks that it runs without errors (catches mistakes that only show
// up at start-up, e.g. using a variable before the file that declares it has run). Needs Playwright with Chromium:
// in CI it is installed; elsewhere the test is skipped when no browser is available.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { readFileSync, existsSync } from 'node:fs';
import { join, extname } from 'node:path';
import { execFileSync } from 'node:child_process';

test('the game starts and runs in a browser without errors', { timeout: 240000 }, async (t) => {
  let chromium;
  try { ({ chromium } = await import('playwright')); } catch { t.skip('playwright not installed'); return; }
  let browser;
  try { browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] }); } catch { t.skip('no browser available (npx playwright install chromium)'); return; }
  execFileSync(process.execPath, ['scripts/build.mjs', '--local'], { stdio: 'pipe' });
  const dir = join(process.cwd(), '.dev'), types = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json' };
  const server = createServer((req, res) => {
    const p = join(dir, decodeURIComponent(req.url.split('?')[0]).replace(/\/$/, '/index.html'));
    if (!p.startsWith(dir) || !existsSync(p)) { res.writeHead(404); return res.end(); }
    res.writeHead(200, { 'content-type': types[extname(p)] || 'application/octet-stream' }); res.end(readFileSync(p));
  }).listen(0);
  const port = server.address().port, errors = [];
  try {
    const page = await browser.newPage({ viewport: { width: 400, height: 260 } });
    page.on('pageerror', (e) => errors.push(e.message));
    page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
    await page.goto(`http://127.0.0.1:${port}/index.html`, { timeout: 120000 });
    await page.waitForFunction(() => window.__dbg && window.__dbg.frame > 3, null, { timeout: 150000 });
    // start, walk a bit, open the main panels, board the boat
    await page.evaluate(() => { window.__noPost = true; document.getElementById('startBtn').click(); });
    await page.keyboard.down('KeyW'); await page.waitForTimeout(1500); await page.keyboard.up('KeyW');
    for (const k of ['KeyO', 'KeyO', 'KeyL', 'KeyL', 'KeyP', 'Escape', 'KeyT', 'KeyG', 'KeyX', 'KeyX']) { await page.keyboard.press(k); await page.waitForTimeout(150); }
    await page.evaluate(() => document.getElementById('startLessonBtn') && document.getElementById('lessonClose').click());
    const frames = await page.evaluate(() => window.__dbg.frame);
    await page.waitForTimeout(2500);
    assert.ok((await page.evaluate(() => window.__dbg.frame)) > frames, 'the game loop stopped');
  } finally { await browser.close(); server.close(); }
  assert.deepEqual(errors, [], 'errors in the browser:\n' + errors.join('\n'));
});
