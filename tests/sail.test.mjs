// Sailing physics tests: these protect the "feel" of the boat. If you change physics on purpose,
// update the numbers here in the same PR and write down why in DECISIONS.md.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadPhysics, sim } from './sim.mjs';
const P = loadPhysics();

test('speed per course at 4 Bft (6.2 m/s) is realistic for a lelievlet', () => {
  for (const [twa, min, max] of [[45, 2.5, 4.5], [90, 3.2, 5.5], [135, 2.6, 5]]) {
    const r = sim(P, twa, twa < 60 ? 0.15 : twa < 110 ? 0.5 : 0.8, twa < 60 ? 0.2 : twa < 110 ? 0.55 : 0.9, 6.2);
    assert.ok(Number.isFinite(r.kn), `NaN at TWA ${twa}`);
    assert.ok(r.kn > min && r.kn < max, `TWA ${twa}: ${r.kn.toFixed(2)} kn, expected ${min}-${max}`);
  }
});

test('trim matters: beam reach is fastest with sheets half eased', () => {
  const tight = sim(P, 90, 0, 0.05, 6.2).kn, half = sim(P, 90, 0.5, 0.55, 6.2).kn, loose = sim(P, 90, 1, 1, 6.2).kn;
  assert.ok(half > tight + 0.5 && half > loose + 0.5, `tight ${tight.toFixed(2)} half ${half.toFixed(2)} loose ${loose.toFixed(2)}`);
});

test('centreboard up gives much more leeway close-hauled', () => {
  const down = sim(P, 50, 0.15, 0.2, 6.2).lee, up = sim(P, 50, 0.15, 0.2, 6.2, { board: 0 }).lee;
  assert.ok(Math.abs(up) > Math.abs(down) * 1.8, `board down ${down.toFixed(1)}°, up ${up.toFixed(1)}°`);
});

test('no going straight upwind: head to wind the boat stops', () => {
  assert.ok(sim(P, 0, 0.1, 0.1, 6.2, { secs: 30 }).kn < 1.2);
});

test('jib backed with main eased bears the bow away', () => {
  const r = sim(P, 10, 1, 0.4, 6.2, { free: true, secs: 20, mode: 'bak' });
  assert.ok(Math.abs(r.turned) > 30, `turned only ${r.turned.toFixed(0)}°`);
});

test('boat does not capsize in a normal breeze with sensible trim', () => {
  assert.ok(sim(P, 90, 0.5, 0.55, 6.2).maxHeel < 45);
});

test('backed jib stays on the side it was backed to, also when the bow goes through the wind', () => {
  const P = loadPhysics();
  // backed to starboard (+1) with the bow first a little to one side, then to the other: the jib must not jump across
  for (const twa of [6, -6]) {
    const r = sim(P, twa, 1, 0.5, 6.2, { free: true, mode: 'bak', bakSide: 1, secs: 4 });
    assert.equal(r.jside, 1, `start ${twa} deg: jib side ${r.jside}`);
  }
});
