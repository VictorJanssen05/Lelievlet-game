// Checks that the built page is valid JavaScript (catches e.g. the same name declared in two files).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readFileSync, writeFileSync, mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

test('build produces one valid module script', () => {
  execFileSync(process.execPath, ['scripts/build.mjs'], { stdio: 'pipe' });
  const html = readFileSync('dist/index.html', 'utf8');
  const code = html.match(/<script type="module">([\s\S]*?)<\/script>/)[1];
  const f = join(mkdtempSync(join(tmpdir(), 'lv-')), 'game.mjs');
  writeFileSync(f, code);
  assert.doesNotThrow(() => execFileSync(process.execPath, ['--check', f], { stdio: 'pipe' }));
});
