// Fase 6: headless acceptance tests for the 4-DOF physics (no canvas, no DOM). Each test logs
// u, v, heelDeg, leewayDeg, alphaMain, alphaJib, headerDeg, upwashDeg, dumpingFactor, x_CE, x_CLR, x_pivot, rudderStalled.
// Run with: npm run test:phys4 (not part of npm test while test 2 is open, see DECISIONS.md)
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadPhys4 } from './phys4-load.mjs';

const P = loadPhys4();
const { normalizeAngle } = P.P4M;
const deg = (d) => (d * Math.PI) / 180, toDeg = (r) => (r * 180) / Math.PI, KN = 0.5144;
const f = (x, n = 2) => (x === null || x === undefined ? '  -  ' : x.toFixed(n));

// Wind always FROM the north. A boat on SB tack (wind from SB) at true wind angle twa has heading psi = -twa.
const envKn = (kn) => ({ windX: -kn * KN, windY: 0 });
const psiFor = (twaDeg, tack = 'sb') => deg(tack === 'sb' ? -twaDeg : twaDeg);
const controls = (o = {}) => ({ tillerAngle: 0, mainSheetMax: deg(30), jibSheetMax: deg(25), jibMode: 'auto', boardDepth: 1, ...o });

/** run with an optional autopilot (holds heading `hold`) for `secs`; returns last diag */
function run(b, inp, env, secs, hold = null) {
  let D = b.diag;
  for (let i = 0; i < Math.round(secs * 120); i++) {
    if (hold !== null) { const e = normalizeAngle(hold - b.psi); inp.tillerAngle = -Math.max(-0.6, Math.min(0.6, 1.6 * e - 1.2 * b.r)); }
    D = P.P4Solver.stepFixed(b, inp, typeof env === 'function' ? env(b.time) : env);
  }
  return D;
}
/** average of the diagnostics over `secs` */
function avg(b, inp, env, secs, hold = null) {
  const keys = ['u', 'v', 'heelDeg', 'leewayAngle', 'alphaMain', 'alphaJib', 'headerDeg', 'upwashDeg', 'dumpingFactor', 'x_CE', 'x_CLR'];
  const acc = Object.fromEntries(keys.map((k) => [k, 0])); let n = 0, D;
  for (let i = 0; i < Math.round(secs * 120); i++) { D = run(b, inp, env, 1 / 120, hold); for (const k of keys) acc[k] += D[k]; n++; }
  for (const k of keys) acc[k] /= n;
  return { ...D, ...acc };
}
function log(name, D) {
  console.log(`  ${name.padEnd(26)} u ${f(D.u)} v ${f(D.v)} heel ${f(D.heelDeg, 1)} leeway ${f(toDeg(D.leewayAngle), 1)} aMain ${f(toDeg(D.alphaMain), 1)} aJib ${f(toDeg(D.alphaJib), 1)} header ${f(D.headerDeg, 1)} upwash ${f(D.upwashDeg, 1)} dump ${f(D.dumpingFactor, 3)} xCE ${f(D.x_CE)} xCLR ${f(D.x_CLR)} xPivot ${f(D.x_pivot)} rudderStalled ${D.rudderStalled}`);
}

test('1. opstarten vanuit stilstand: dichte schoten stallen, vieren + afvallen geeft vaart', () => {
  const b = P.P4Solver.createBoat({ psi: psiFor(35) });
  const inp = controls({ mainSheetMax: deg(10), jibSheetMax: deg(10) });
  const D1 = avg(b, inp, envKn(10), 10, psiFor(35));
  log('35 deg, schoten 10 deg', D1);
  assert.equal(D1.telltales.mainLow, 'stalled');
  assert.ok(D1.u < 1.0, `weinig vaart: u ${D1.u}`);
  assert.ok(Math.abs(toDeg(D1.leewayAngle)) > 10, `veel drift: ${toDeg(D1.leewayAngle)}`);
  Object.assign(inp, { mainSheetMax: deg(26), jibSheetMax: deg(27) });
  run(b, inp, envKn(10), 60, psiFor(55)); // a heavy boat needs time to pick up speed after a stall
  const D2 = avg(b, inp, envKn(10), 10, psiFor(55));
  log('55 deg, gevierd', D2);
  assert.ok(Math.abs(toDeg(D2.alphaMain)) > 10 && Math.abs(toDeg(D2.alphaMain)) < 18, `alpha ~14: ${toDeg(D2.alphaMain)}`);
  assert.ok(D2.u > 1.5, `u > 1.5 m/s: ${D2.u}`);
});

test('2. zwaard op vs. neer: zwaard op geeft minstens 1.7x meer drift', () => {
  const res = {};
  for (const board of [1, 0]) {
    const b = P.P4Solver.createBoat({ psi: psiFor(50), u: 1.5 });
    const inp = controls({ boardDepth: board, mainSheetMax: deg(22), jibSheetMax: deg(17) });
    run(b, inp, envKn(10), 40, psiFor(50));
    res[board] = avg(b, inp, envKn(10), 10, psiFor(50));
    log(`aan de wind, boardDepth ${board}`, res[board]);
  }
  const down = Math.abs(toDeg(res[1].leewayAngle)), up = Math.abs(toDeg(res[0].leewayAngle));
  assert.ok(down >= 4 && down <= 8, `zwaard neer 4-8 deg drift: ${down}`);
  assert.ok(up >= 1.7 * down, `zwaard op ${up} >= 1.7 x ${down}`);
});

test('3. fok bak: pal in de wind stil -> roer doet niets, backed_bb draait de boeg naar SB', () => {
  const b1 = P.P4Solver.createBoat({ psi: 0 });
  const D1 = run(b1, controls({ tillerAngle: deg(30), jibMode: 'hoisted_none', mainSheetMax: deg(80) }), envKn(10), 3);
  log('in de wind, roer 30 deg', D1);
  const b2 = P.P4Solver.createBoat({ psi: 0 });
  const D2 = run(b2, controls({ jibMode: 'backed_bb', mainSheetMax: deg(80) }), envKn(10), 6);
  log('in de wind, fok backed_bb', D2);
  assert.ok(Math.abs(toDeg(b1.psi)) < 2, `roer zonder vaart draait nauwelijks: ${toDeg(b1.psi)} deg`);
  assert.ok(b2.r > 0 && toDeg(b2.psi) > 5, `boeg naar SB: psi ${toDeg(b2.psi)} deg, r ${b2.r}`);
});

test('4. deinzen: u = -0.8, helmstok -20 deg -> boeg naar BB, draaipunt achter midscheeps', () => {
  const b = P.P4Solver.createBoat({ psi: 0, u: -0.8 });
  const D = run(b, controls({ tillerAngle: deg(-20), mainSheetMax: deg(80) }), envKn(0), 6); // once the turn is established
  log('deinzen', D);
  assert.ok(b.r < 0, `boeg naar BB: r ${b.r}`);
  assert.ok(D.x_pivot !== null && D.x_pivot < 0, `draaipunt achter midscheeps: ${D.x_pivot}`);
});

test('5. roer geven = makkelijker verlijeren: flink roer naar loef -> minder vaart, meer drift', () => {
  const b = P.P4Solver.createBoat({ psi: psiFor(55), u: 1.5 });
  const inp = controls({ mainSheetMax: deg(26), jibSheetMax: deg(27) });
  run(b, inp, envKn(10), 40, psiFor(55));
  const D0 = avg(b, inp, envKn(10), 3, psiFor(55));
  log('voor', D0);
  inp.tillerAngle = deg(-25); // wind van SB: helmstok naar BB (lij) = roerblad naar SB -> boot loeft (roer naar loef)
  const D1 = avg(b, inp, envKn(10), 1.5);
  log('flink roer naar loef', D1);
  assert.ok(D1.u < D0.u, `snelheid omlaag: ${D0.u} -> ${D1.u}`);
  assert.ok(Math.abs(D1.leewayAngle) > Math.abs(D0.leewayAngle), `drift omhoog: ${toDeg(D0.leewayAngle)} -> ${toDeg(D1.leewayAngle)}`);
});

// Gekozen gedrag (Victor): zonder stuurinput vaart de boot rechtdoor, hij loeft NIET zelf op in een vlaag.
// In de game doet "Koers houden" (assist in loop.js) dat: rudder = clamp(err * 2.2 + angVel.y * 1.4, +-0.45),
// helmstok = -rudder * 0.6 rad. Dezelfde regelaar hier; de natuurkunde zelf blijft ongewijzigd.
function courseKeeper(b, hold) {
  const err = normalizeAngle(hold - b.psi);
  const rudder = Math.max(-0.45, Math.min(0.45, err * 2.2 - b.r * 1.4)); // game angVel.y = -r
  return -rudder * 0.6;
}
test('6. vlaag zonder stuurinput: boot vaart rechtdoor, helling op; bemanning naar loef dempt de helling', () => {
  const out = {};
  for (const [name, gust, crewY] of [['geen vlaag', false, 0], ['vlaag', true, 0], ['vlaag, crew loef', true, 0.35]]) {
    const b = P.P4Solver.createBoat({ psi: psiFor(90), u: 1.5 });
    const inp = controls({ mainSheetMax: deg(45), jibSheetMax: deg(40) });
    const hold = psiFor(90);
    for (let i = 0; i < 40 * 120; i++) { inp.tillerAngle = courseKeeper(b, hold); P.P4Solver.stepFixed(b, inp, envKn(8)); }
    inp.crew = P.P4C.DEFAULT_CREW.map((c) => ({ ...c, y: crewY })); // wind from SB -> windward = +y
    let maxHeel = 0, maxDev = 0, D;
    for (let i = 0; i < 6 * 120; i++) {
      inp.tillerAngle = courseKeeper(b, hold);
      D = P.P4Solver.stepFixed(b, inp, envKn(gust ? 18 : 8));
      maxHeel = Math.max(maxHeel, -D.heelDeg); // heel to leeward (port) is negative phi
      maxDev = Math.max(maxDev, Math.abs(toDeg(normalizeAngle(b.psi - hold))));
    }
    out[name] = { maxHeel, maxDev };
    log(name, D);
    console.log(`  ${''.padEnd(26)} max koersafwijking ${f(maxDev, 1)} deg, max helling naar lij ${f(maxHeel, 1)} deg`);
  }
  for (const k of Object.keys(out)) assert.ok(out[k].maxDev < 3, `${k}: koers blijft (${out[k].maxDev} deg)`);
  assert.ok(out.vlaag.maxHeel > out['geen vlaag'].maxHeel + 3, 'helling op in de vlaag');
  assert.ok(out['vlaag, crew loef'].maxHeel < out.vlaag.maxHeel, 'crew naar loef: minder helling');
});

test('7. klapgijp: voor de wind (giek SB ~75 deg), 15-20 deg binnen de wind sturen -> isByTheLee, giek slaat over', () => {
  // giek over SB = wind van BB-kant achter (psi = +170: wind from 170 deg on port)
  const b = P.P4Solver.createBoat({ psi: deg(170), u: 1.8 });
  b.sail.deltaMain = deg(75);
  const inp = controls({ mainSheetMax: deg(75), jibSheetMax: deg(75) });
  let byLee = false, gybe = false, D;
  for (let i = 0; i < 15 * 120; i++) {
    D = run(b, inp, envKn(12), 1 / 120, deg(-162)); // 18 deg binnen de wind (wind now from the boom side, SB)
    byLee = byLee || D.isByTheLee; gybe = gybe || D.gybeEvent;
  }
  log('binnen de wind', D);
  assert.ok(byLee, 'isByTheLee');
  assert.ok(gybe, 'gybeEvent');
  assert.ok(b.sail.deltaMain < 0, `giek nu over BB: ${toDeg(b.sail.deltaMain)}`);
});

test('8. melkmeisje: pal voor de wind 12 kn -> whisker_bb sneller dan auto', () => {
  const res = {};
  for (const mode of ['auto', 'whisker_bb']) {
    const b = P.P4Solver.createBoat({ psi: deg(178), u: 1.5 }); // wind from just port of astern: boom SB
    b.sail.deltaMain = deg(80); b.sail.deltaJib = deg(80);
    const inp = controls({ jibMode: mode, mainSheetMax: deg(80), jibSheetMax: deg(80) });
    run(b, inp, envKn(12), 40, deg(178));
    res[mode] = avg(b, inp, envKn(12), 10, deg(178));
    log(mode, res[mode]);
  }
  assert.ok(res.whisker_bb.u > res.auto.u, `whisker ${res.whisker_bb.u} > auto ${res.auto.u}`);
});

test('9. Gentry: auto vs hoisted_none -> header op mainLow, dumping > 1 op fok; strakke fok + gevierd grootzeil kilt', () => {
  const res = {};
  for (const mode of ['hoisted_none', 'auto']) {
    const b = P.P4Solver.createBoat({ psi: psiFor(50), u: 1.5 });
    const inp = controls({ jibMode: mode, mainSheetMax: deg(22), jibSheetMax: deg(17) });
    run(b, inp, envKn(10), 30, psiFor(50));
    res[mode] = avg(b, inp, envKn(10), 5, psiFor(50));
    log(mode, res[mode]);
  }
  assert.equal(res.hoisted_none.headerDeg, 0);
  assert.ok(res.auto.headerDeg > 0, `header ${res.auto.headerDeg}`);
  assert.ok(res.auto.dumpingFactor > 1, `dumping ${res.auto.dumpingFactor}`);
  const b = P.P4Solver.createBoat({ psi: psiFor(50), u: 1.5 });
  const inp = controls({ mainSheetMax: deg(22), jibSheetMax: deg(17) });
  run(b, inp, envKn(10), 30, psiFor(50));
  Object.assign(inp, { mainSheetMax: deg(34), jibSheetMax: deg(12) }); // fok strak, grootzeil gevierd
  const D = avg(b, inp, envKn(10), 4, psiFor(50));
  log('strakke fok, gevierd groot', D);
  assert.equal(D.telltales.mainLow, 'luffing');
});

// Fase 7 (game): a player must be able to tack and gybe with full helm. Tiller 0.6 rad = full rudder in the game.
test('10. overstag en gijpen met vol roer (10 kn): lukt binnen 20 s, boot houdt vaart', () => {
  const env = envKn(10);
  // tack: SB tack at 50 deg, then full helm to windward until the wind is on the other side
  const b = P.P4Solver.createBoat({ psi: psiFor(50), u: 1.4 });
  const inp = controls({ mainSheetMax: 0.43, jibSheetMax: 0.375 });
  run(b, inp, env, 40, psiFor(50));
  const kn0 = b.u / KN; let t = 0, maxR = 0;
  inp.tillerAngle = -0.6;                                         // bow to SB = towards the wind (wind from SB)
  while (b.psi < deg(40) && t < 25) { run(b, inp, env, 0.1); t += 0.1; maxR = Math.max(maxR, toDeg(Math.abs(b.r))); }
  run(b, inp, env, 15, psiFor(50, 'bb'));
  console.log(`# overstag: ${t.toFixed(1)} s, max ${maxR.toFixed(1)} deg/s, ${f(kn0)} kn -> ${f(b.u / KN)} kn`);
  assert.ok(t < 20, `overstag duurde ${t.toFixed(1)} s`);
  assert.ok(b.u / KN > 1.5, 'weer op snelheid na overstag');

  // gybe: broad reach on SB tack (wind from SB, boom to port), full helm away from the wind until the boom comes over
  const g = P.P4Solver.createBoat({ psi: psiFor(120), u: 1.4 });
  const gi = controls({ mainSheetMax: 1.06, jibSheetMax: 0.87 });
  run(g, gi, env, 30, psiFor(120));
  const side0 = Math.sign(g.sail.deltaMain); let tg = 0;
  gi.tillerAngle = 0.6;                                           // bow to port = away from the wind
  while (Math.sign(g.sail.deltaMain) === side0 && tg < 25) { run(g, gi, env, 0.1); tg += 0.1; }
  run(g, gi, env, 15, psiFor(130, 'bb'));
  console.log(`# gijp: giek over na ${tg.toFixed(1)} s, daarna ${f(g.u / KN)} kn`);
  assert.ok(tg < 20, `gijp duurde ${tg.toFixed(1)} s`);
  assert.ok(g.u / KN > 1.5, 'weer op snelheid na gijp');
});
