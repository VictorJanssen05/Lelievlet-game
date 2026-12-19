// 4-DOF physics (src/physics/): loaded in manifest order WITHOUT THREE, CANNON or the DOM (proves the module is pure).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

function loadPhys4() {
  const manifest = JSON.parse(readFileSync(new URL('../src/manifest.json', import.meta.url), 'utf8'));
  const code = manifest.filter((f) => f.startsWith('src/physics/'))
    .map((f) => readFileSync(new URL(`../${f}`, import.meta.url), 'utf8').replace(/^if \(typeof module !== 'undefined'\) module\.exports.*$/m, ''))
    .join('\n');
  return vm.runInNewContext(`${code}\n({ USE_NEW_PHYSICS, P4M, P4C, Phys4 });`, { Math, console });
}
const P = loadPhys4();
const near = (a, b, eps, msg) => assert.ok(Math.abs(a - b) < eps, `${msg}: ${a} != ${b}`);

test('feature flag is off by default', () => {
  assert.equal(P.USE_NEW_PHYSICS, false);
});

test('fase 1: mast point (0, 0, -2.1) at phi = +30 deg gives (0, +1.05, -1.82)', () => {
  const r = P.P4M.bodyToLevel({ x: 0, y: 0, z: -2.1 }, P.P4M.degToRad(30));
  near(r.x, 0, 1e-9, 'x'); near(r.y, 1.05, 1e-3, 'y'); near(r.z, -1.82, 1e-2, 'z');
});

test('fase 1: rotations are each other\'s inverse and have the right sign', () => {
  const { bodyToLevel, levelToBody, worldToLevel, levelToWorld, degToRad } = P.P4M;
  const phi = degToRad(23), psi = degToRad(-117);
  const b = levelToBody(bodyToLevel({ x: 0.3, y: -0.7, z: 1.1 }, phi), phi);
  near(b.x, 0.3, 1e-12, 'x'); near(b.y, -0.7, 1e-12, 'y'); near(b.z, 1.1, 1e-12, 'z');
  const w = levelToWorld(worldToLevel(2, -3, psi).x, worldToLevel(2, -3, psi).y, psi);
  near(w.x, 2, 1e-12, 'X'); near(w.y, -3, 1e-12, 'Y');
  // heading east (psi = +90 deg): bow (+x_0) points east (+Y); SB (+y_0) points south (-X)
  const bow = levelToWorld(1, 0, degToRad(90)), sb = levelToWorld(0, 1, degToRad(90));
  near(bow.x, 0, 1e-12, 'bow X'); near(bow.y, 1, 1e-12, 'bow Y'); near(sb.x, -1, 1e-12, 'SB X'); near(sb.y, 0, 1e-12, 'SB Y');
  // heel to SB: a point under water on the centreline moves to port, a point up the mast moves to SB
  assert.ok(bodyToLevel({ x: 0, y: 0, z: 0.5 }, phi).y < 0);
  assert.ok(bodyToLevel({ x: 0, y: 0, z: -2 }, phi).y > 0);
});

test('fase 1: helpers', () => {
  const { interp, smoothstep, clamp, degToRad, radToDeg, normalizeAngle } = P.P4M;
  assert.equal(interp([[0, 0], [10, 1]], 5), 0.5);
  assert.equal(interp([[0, 0], [10, 1]], -1), 0);
  assert.equal(interp([[0, 0], [10, 1]], 11), 1);
  assert.equal(smoothstep(0, 1, 0.5), 0.5);
  assert.equal(smoothstep(115, 85, 80), 1); assert.equal(smoothstep(115, 85, 120), 0); // reversed edges work
  assert.equal(clamp(5, 0, 1), 1);
  near(radToDeg(degToRad(37)), 37, 1e-12, 'deg');
  near(normalizeAngle(degToRad(270)), degToRad(-90), 1e-12, 'normalize');
});

test('fase 1: constants', () => {
  const C = P.P4C;
  near(C.V_HULL_MAX, 2.71, 0.01, 'V_HULL_MAX');
  near(C.MAIN.low.area + C.MAIN.high.area, C.AREA_MAIN, 1e-9, 'main strips add up to AREA_MAIN');
  const m = C.massProperties();
  assert.equal(m.mCrew, 225); assert.equal(m.m_total, 1175);
  near(m.m11, 94, 1e-9, 'm11'); near(m.m22, 998.75, 1e-9, 'm22');
  assert.ok(m.I_xx > 650 && m.I_zz > 3100);
});
