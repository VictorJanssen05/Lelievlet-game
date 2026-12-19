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
  return vm.runInNewContext(`${code}\n({ USE_NEW_PHYSICS, P4M, P4C, P4Foil, P4Hull, P4Stab, P4Sails, P4Solver, Phys4 });`, { Math, console });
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

// ---- fase 2: the 4 required sign checks of computeFoilForce()
const still = { x: 0, y: 0, z: 0 };
const deg = (d) => (d * Math.PI) / 180;
const blade = (coeffs, x, delta, area = 0.2) => ({ pivot_b: { x, y: 0, z: 0.3 }, delta, cpDist: 0, area, rho: 1000, getCoeffs: coeffs });

test('fase 2.1: sail close-hauled (w_b = (-1, +0.3), delta = 0) -> force towards (+x, +y)', () => {
  const sail = { pivot_b: { x: 1.05, y: 0, z: -1.6 }, delta: 0, cpDist: 0, chord: 2.4, area: 4.89, rho: 1.225, getCoeffs: P.P4Foil.mainCoeffs };
  const f = P.P4Foil.computeFoilForce(sail, { u: 0, v: 0, p: 0, r: 0, phi: 0 }, { x: -1, y: 0.3, z: 0 });
  assert.ok(f.F_0.x > 0 && f.F_0.y > 0, `F = (${f.F_0.x}, ${f.F_0.y})`);
});

test('fase 2.2: centreboard drifting to SB (u = 2, v = +0.2) -> Fy < 0 (pushes to port)', () => {
  const f = P.P4Foil.computeFoilForce(blade(P.P4Foil.boardCoeffs(1.1), 0.15, 0), { u: 2, v: 0.2, p: 0, r: 0, phi: 0 }, still);
  assert.ok(f.F_0.y < 0, `Fy = ${f.F_0.y}`);
});

test('fase 2.3: rudder ahead (u = 2, delta = +15 deg) -> Fy < 0, N > 0 (bow to SB)', () => {
  const f = P.P4Foil.computeFoilForce(blade(P.P4Foil.rudderCoeffs(1.6), -2.65, deg(15)), { u: 2, v: 0, p: 0, r: 0, phi: 0 }, still);
  assert.ok(f.F_0.y < 0 && f.N > 0, `Fy = ${f.F_0.y}, N = ${f.N}`);
});

test('fase 2.4: rudder astern (u = -1, delta = +15 deg) -> Fy > 0, N < 0 (bow to port, reversed)', () => {
  const f = P.P4Foil.computeFoilForce(blade(P.P4Foil.rudderCoeffs(1.6), -2.65, deg(15)), { u: -1, v: 0, p: 0, r: 0, phi: 0 }, still);
  assert.ok(f.F_0.y > 0 && f.N < 0, `Fy = ${f.F_0.y}, N = ${f.N}`);
});

// ---- fase 3: hull & stability
test('fase 3.1: hull resistance at u = 2.7 m/s, phi = 0, roughness 0.25 is about 509 N', () => {
  const r = P.P4Hull.longitudinalForce(2.7, 0, 0.25);
  near(-r.Fx_hull, 509, 5, 'resistance');
});

test('fase 3.2: boardDepth = 0 gives no centreboard force', () => {
  const h = P.P4Hull.computeHullForces({ u: 2, v: 0.3, p: 0, r: 0, phi: 0.1 }, { boardDepth: 0, tillerAngle: 0, hullRoughness: 0.25 });
  assert.equal(h.centerboard.F_0.x, 0); assert.equal(h.centerboard.F_0.y, 0);
  const d = P.P4Hull.computeHullForces({ u: 2, v: 0.3, p: 0, r: 0, phi: 0.1 }, { boardDepth: 1, tillerAngle: 0, hullRoughness: 0.25 });
  assert.ok(d.centerboard.F_0.y < 0, 'board down does push');
});

test('fase 3.3: crew to windward gives a righting moment', () => {
  const phi = deg(15); // heeled to SB, windward = port (-y)
  const centre = P.P4Stab.rollMoments(phi, 0, P.P4C.DEFAULT_CREW);
  const hiked = P.P4Stab.rollMoments(phi, 0, P.P4C.DEFAULT_CREW.map((c) => ({ ...c, y: -0.7 })));
  assert.ok(hiked.K_crew < 0, `K_crew = ${hiked.K_crew}`);
  assert.ok(hiked.K < centre.K, 'more righting than crew on the centreline');
  assert.ok(centre.K_hull_gz < 0, 'hull itself rights the boat');
});

test('fase 3.4: lee freeboard reaches 0 at about 39-41 deg with 225 kg crew', () => {
  assert.equal(P.P4Stab.flooding(deg(39), 225).isFlooding, false);
  assert.equal(P.P4Stab.flooding(deg(41), 225).isFlooding, true);
});

// ---- fase 4: sails & Gentry
// stationary boat, apparent wind FROM gamma (frame b, + = from SB) at 10 m with speed W
const windFrom = (gammaDeg, W) => ({ x: -W * Math.cos(deg(gammaDeg)), y: -W * Math.sin(deg(gammaDeg)), z: 0 });
const calm = { u: 0, v: 0, p: 0, r: 0, phi: 0 };
const sails = (dm, dj, jibMode, gammaDeg, W = 5) => P.P4Sails.computeSails(calm, { deltaMain: deg(dm), omegaMain: 0, deltaJib: deg(dj), omegaJib: 0 }, { jibMode }, windFrom(gammaDeg, W));

test('fase 4.1: jibMode hoisted_none gives no Gentry effect', () => {
  const s = sails(27, 12, 'hoisted_none', -35);
  assert.equal(s.gentryActive, false); assert.equal(s.headerDeg, 0); assert.equal(s.upwashDeg, 0); assert.equal(s.dumpingFactor, 1);
  assert.equal(s.jib.F_0.x, 0); assert.equal(s.jib.F_0.y, 0);
  near(s.mainLow.alpha, s.mainLow1.alpha, 1e-12, 'main sees undisturbed flow');
});

test('fase 4.2: tight jib + eased main -> mainLow luffs', () => {
  const alone = sails(27, 12, 'hoisted_none', -35), both = sails(27, 12, 'auto', -35);
  assert.equal(alone.telltales.mainLow, 'ok', `alone: ${P.P4M.radToDeg(alone.mainLow.alpha)} deg`);
  assert.ok(both.headerDeg > 0 && both.upwashDeg > 0 && both.dumpingFactor > 1);
  assert.equal(both.telltales.mainLow, 'luffing', `with jib: ${P.P4M.radToDeg(both.mainLow.alpha)} deg`);
});

test('fase 4.3: 15-20 deg by the lee switches isByTheLee on', () => {
  for (const lee of [15, 17, 20]) {
    const s = sails(75, -75, 'whisker_bb', 180 - lee); // boom SB, wind from the SB quarter
    assert.equal(s.isByTheLee, true, `${lee} deg by the lee`);
    assert.ok(s.tauLeechGybe < 0, 'leech pushes the boom over to port');
  }
  assert.equal(sails(75, -75, 'whisker_bb', -165).isByTheLee, false, 'wind from the other quarter is a normal run');
});

// ---- fase 5: solver stays stable (no NaN or explosions) at 25 kn with fast gybes
test('fase 5: stable at 25 kn wind with fast gybes', () => {
  const W = 25 * 0.5144, env = { windX: -W, windY: 0 }; // wind from the north
  let gybes = 0, sideChanges = 0, steps = 0;
  for (const startDeg of [-160, -155, -150, 150, 155, 160, -90, -45]) { // 20-30 deg by the lee, beam, close-hauled
    const b = P.P4Solver.createBoat({ psi: deg(startDeg), u: 2 });
    b.sail.deltaMain = deg(startDeg < 0 ? 70 : -70); // boom on the "wrong" side: by the lee -> it slams over
    const inp = { tillerAngle: 0, mainSheetMax: deg(80), jibSheetMax: deg(80), jibMode: 'auto', boardDepth: 1 };
    let side = Math.sign(b.sail.deltaMain);
    for (let i = 0; i < 30 * 120; i++) {
      inp.tillerAngle = deg(30) * Math.sin((i / 120) * (2 * Math.PI / 6)); // tiller swept hard over and back
      const D = P.P4Solver.stepFixed(b, inp, env); steps++;
      if (D.gybeEvent) gybes++;
      const s = Math.sign(b.sail.deltaMain); if (s && s !== side) { sideChanges++; side = s; }
      for (const k of ['X', 'Y', 'psi', 'phi', 'u', 'v', 'p', 'r']) assert.ok(Number.isFinite(b[k]), `${k} is ${b[k]} (start ${startDeg})`);
      assert.ok(Number.isFinite(b.sail.deltaMain) && Number.isFinite(b.sail.omegaMain) && Number.isFinite(b.sail.deltaJib));
      assert.ok(Math.abs(b.u) < 8 && Math.abs(b.v) < 8, `speed exploded: u ${b.u} v ${b.v}`);
      assert.ok(Math.abs(b.p) < 10 && Math.abs(b.r) < 5, `rates exploded: p ${b.p} r ${b.r}`);
      assert.ok(Math.abs(b.sail.deltaMain) <= P.P4Sails.MAIN_MAX + 1e-9);
    }
  }
  assert.ok(gybes >= 6, `gybe events: ${gybes}`);
  assert.ok(sideChanges >= 6, `boom side changes: ${sideChanges}`); // every by-the-lee start gybes
  assert.ok(steps === 8 * 30 * 120);
});

test('fase 5: fixed step accumulator clamps a long frame to 0.05 s', () => {
  const b = P.P4Solver.createBoat({ u: 1 });
  const inp = { tillerAngle: 0, mainSheetMax: deg(40), jibSheetMax: deg(40), jibMode: 'auto', boardDepth: 1 };
  P.P4Solver.advance(b, inp, { windX: -5, windY: 0 }, 1.0); // a 1 s hitch counts as 0.05 s = 6 steps
  near(b.time, 6 / 120, 1e-9, 'time');
  assert.ok(b.diag && 'x_CE' in b.diag && 'x_pivot' in b.diag && 'isFlooding' in b.diag && 'telltales' in b.diag);
});
