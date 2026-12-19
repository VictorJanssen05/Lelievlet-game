// Generates tests/physics4_golden.json from the JavaScript reference of the 4-DOF physics (web version,
// src/physics/ in the Lelievlet-game repository on main). Run from the web repository:
//   node <path-to-godot-repo>/tools/physics4_golden.mjs <path-to-web-repo> > tests/physics4_golden.json
// tests/test_physics4.gd checks that the GDScript port gives the same numbers.
import { pathToFileURL } from 'node:url';
const web = process.argv[2] || '.';
const { loadPhys4 } = await import(pathToFileURL(`${web}/tests/phys4-load.mjs`).href);
const P = loadPhys4();
const deg = (d) => (d * Math.PI) / 180;

// 1. single force evaluations at fixed states
const states = [
  { name: 'aan de wind', s: [0, 0, 0, deg(8), 1.4, 0.06, 0.02, 0.01], sail: { deltaMain: 0.25, omegaMain: 0, deltaJib: 0.2, omegaJib: 0 }, wind: [-4, -4], ctl: { tillerAngle: 0.05, mainSheetMax: 0.3, jibSheetMax: 0.25, jibMode: 'auto', boardDepth: 1 } },
  { name: 'ruim + bak', s: [0, 0, deg(30), deg(-5), 1.8, -0.1, -0.03, -0.02], sail: { deltaMain: -1.1, omegaMain: 0.1, deltaJib: 0, omegaJib: 0 }, wind: [5, -2], ctl: { tillerAngle: -0.2, mainSheetMax: 1.2, jibSheetMax: 1.0, jibMode: 'backed_sb', boardDepth: 0.5 } },
  { name: 'deinzen', s: [0, 0, deg(-100), 0, -0.6, 0.2, 0, 0.05], sail: { deltaMain: 0.05, omegaMain: 0, deltaJib: 0, omegaJib: 0 }, wind: [-3, 1], ctl: { tillerAngle: 0.4, mainSheetMax: 1.45, jibSheetMax: 1.45, jibMode: 'auto', boardDepth: 1 } },
  { name: 'vloot', s: [10, 4, deg(20), deg(3), 1.5, 0.05, 0, 0], sail: { deltaMain: 0.4, omegaMain: 0, deltaJib: 0.35, omegaJib: 0 }, wind: [-5, 0], ctl: { tillerAngle: 0, mainSheetMax: 0.5, jibSheetMax: 0.4, jibMode: 'auto', boardDepth: 1 }, fleet: [{ X: 20, Y: 6, psi: deg(25) }, { X: 5, Y: 0, psi: deg(-40) }] },
];
const crew = P.P4C.DEFAULT_CREW;
const forces = states.map((c) => {
  const f = P.P4Solver.forces(c.s, c.sail, c.ctl, { windX: c.wind[0], windY: c.wind[1], fleet: c.fleet }, crew);
  return { ...c, out: { fx: f.sumFx, fy: f.sumFy, k: f.sumK, n: f.sumN, tauMain: f.sails.tauMain, tauJib: f.sails.tauJib, gamma: f.sails.gammaAW } };
});

// 2. full runs through the game controls (crew moves, sheets, rudder schedule)
function run(name, windX, windY, psi0, schedule, secs) {
  const b = P.P4Solver.createBoat({ psi: psi0, u: 1.2 });
  const mem = P.P4Ctl.createMemory();
  const env = { windX, windY };
  const samples = [];
  let last = null;
  const n = Math.round(secs * 60);
  for (let i = 1; i <= n; i++) {
    const t = i / 60;
    const ctl = P.P4Ctl.gameControls(schedule(t), b, last, 1 / 60, mem);
    last = P.P4Solver.advance(b, ctl, env, 1 / 60);
    if (i % 60 === 0) samples.push({ t, X: b.X, Y: b.Y, psi: b.psi, phi: b.phi, u: b.u, v: b.v, p: b.p, r: b.r, dm: b.sail.deltaMain, dj: b.sail.deltaJib });
  }
  return { name, windX, windY, psi0, secs, samples };
}
const runs = [
  run('halve wind', 0, -5.2, 0, () => ({ rudder: 0, sheet: 0.5, jibSheet: 0.45, jibMode: 'normal', board: 1 }), 20),
  run('overstag', -5.2, 0, deg(50), (t) => ({ rudder: t > 4 && t < 14 ? -1 : 0, sheet: 0.12, jibSheet: 0.15, jibMode: 'normal', board: 1 }), 22),
];
// the GDScript test rebuilds the schedules from these descriptions
runs[0].schedule = 'constant'; runs[1].schedule = 'tack';
console.log(JSON.stringify({ generated_from: 'src/physics/ (JS reference, web version)', forces, runs }, null, 1));
