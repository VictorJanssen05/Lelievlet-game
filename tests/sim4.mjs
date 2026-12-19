// Sail the 4-DOF boat (src/physics/) headless with the GAME's controls (P4Ctl), on a fixed true wind angle.
// Used by tools/polar.mjs and tests/polar.test.mjs. Wind from the north; the boat sails on port tack.
import { loadPhys4 } from './phys4-load.mjs';

export const P4 = loadPhys4();

/**
 * @param {number} twa  true wind angle (deg)
 * @param {number} sheet  0..1 (game slider)
 * @param {number} jibSheet  0..1
 * @param {number} wind  m/s (ENV.windSpeed)
 * @param {{secs?: number, v0?: number, board?: number}} [o]
 */
export function sim4(twa, sheet, jibSheet, wind, o = {}) {
  const { P4Solver, P4Ctl } = P4, secs = o.secs ?? 26, H = (twa * Math.PI) / 180;
  const b = P4Solver.createBoat({ psi: H, u: o.v0 ?? 1.5 });
  const mem = P4Ctl.createMemory(), env = { windX: -wind, windY: 0 };
  let rud = 0, v = 0, aoa = 0, jaoa = 0, heel = 0, n = 0;
  const fold = (a) => Math.min(Math.abs(a), Math.PI - Math.abs(a));
  for (let i = 0; i < secs * 60; i++) {
    const e = Math.atan2(Math.sin(H - b.psi), Math.cos(H - b.psi));
    rud += (Math.max(-1, Math.min(1, e * 2.2 - b.r * 1.4)) - rud) * (4 / 60);      // same smoothing as the game
    const ctrl = P4Ctl.gameControls({ rudder: rud, sheet, jibSheet, jibMode: 'normal', board: o.board ?? (twa > 120 ? 0.4 : 1) }, b, b.diag, 1 / 60, mem);
    const D = P4Solver.advance(b, ctrl, env, 1 / 60);
    if (i > secs * 30 && D) { v += Math.hypot(b.u, b.v); aoa += fold(D.alphaMain); jaoa += fold(D.alphaJib); heel += Math.abs(b.phi); n++; }
  }
  return { v: v / n, aoa: (aoa / n) * 57.3, jaoa: (jaoa / n) * 57.3, heel: (heel / n) * 57.3 };
}
