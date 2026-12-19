// The polar diagram (src/core/polar-data.js) must fit the physics, and the best angle of attack must depend on the
// course like on a real boat: small close-hauled, bigger reaching, stalled (very large) downwind.
// After a physics change: npm run polar  (regenerates the table).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';
import { loadPhysics, sim } from './sim.mjs';

const ctx = {}; vm.runInNewContext(readFileSync(new URL('../src/core/polar-data.js', import.meta.url), 'utf8') + '\nthis.POLAR = POLAR;', ctx);
const POLAR = ctx.POLAR, wi = POLAR.winds.indexOf(6.2), col = (a) => POLAR.twa.indexOf(a);

test('polar table has every wind and angle', () => {
  assert.ok(POLAR.winds.length >= 5 && POLAR.twa.length >= 10, 'table looks like the placeholder: run npm run polar');
  for (const k of ['v', 'aoa', 'jaoa', 'sheet', 'jibSheet']) assert.equal(POLAR[k].length, POLAR.winds.length, k);
});
test('best angle of attack grows from close-hauled to reaching to running', () => {
  const mean = (as) => as.reduce((s, a) => s + POLAR.aoa[wi][col(a)], 0) / as.length;
  const up = mean([40, 45, 52]), reach = mean([90, 105]), down = mean([165, 180]);
  assert.ok(up >= 10 && up <= 22, `close-hauled ${up}`);
  assert.ok(reach > up, `reaching ${reach} > close-hauled ${up}`);
  assert.ok(down > 60, `running ${down} (sail stalled, across the wind)`);
});
test('the physics still sails as fast as the polar says (beam reach, 4 Bft)', () => {
  const P = loadPhysics(), i = col(90), r = sim(P, 90, POLAR.sheet[wi][i], POLAR.jibSheet[wi][i], 6.2, { v0: 1.5, secs: 30 });
  const want = POLAR.v[wi][i];
  assert.ok(Math.abs(r.v - want) / want < 0.1, `physics ${r.v.toFixed(2)} m/s vs polar ${want} m/s: run npm run polar`);
});
