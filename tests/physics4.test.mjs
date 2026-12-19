// 4-DOF physics (src/physics/): must load without THREE, CANNON or the DOM, and the flag must be off by default.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

function load(file, extra = {}) {
  const mod = { exports: {} };
  vm.runInNewContext(readFileSync(new URL(`../src/physics/${file}`, import.meta.url), 'utf8'), { module: mod, Math, console, URLSearchParams, ...extra });
  return mod.exports;
}

test('feature flag is off by default', () => {
  assert.equal(load('flag.js').USE_NEW_PHYSICS, false);
});

test('physics module is pure (no THREE, CANNON or DOM)', () => {
  const P = load('boat4.js');
  const s = P.Phys4.createState();
  for (const k of ['x', 'z', 'psi', 'phi', 'u', 'v', 'r', 'p']) assert.equal(s[k], 0, k);
});
