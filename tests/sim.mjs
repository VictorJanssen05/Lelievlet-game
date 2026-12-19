// Helper: loads src/core/physics.js (the same file the game uses) in Node and sails the boat without graphics.
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import vm from 'node:vm';
const require = createRequire(import.meta.url);
export const CANNON = require('cannon-es');

export function loadPhysics() {
  const code = readFileSync(new URL('../src/core/physics.js', import.meta.url), 'utf8');
  const mod = { exports: {} };
  vm.runInNewContext(code, { module: mod, CANNON, Math, console, Float32Array, Array, Object, Number, JSON });
  const P = mod.exports;
  const M = JSON.parse(readFileSync(new URL('./fixtures/stations.json', import.meta.url), 'utf8'));
  P.BOAT.mastX = M.mastX; P.setHullPoints(M.stations);
  return P;
}

// twa: true wind angle in degrees, sheet/jibSheet 0 = tight .. 1 = eased, wind in m/s.
// Steers a straight course with a simple autopilot unless opts.free. Returns averages over the second half.
export function sim(P, twa, sheet, jibSheet, wind, opts = {}) {
  P.ENV.windSpeed = wind; P.rebuildWaves(); P.ENV.time = 0;
  const world = new CANNON.World({ gravity: new CANNON.Vec3(0, -9.81, 0) });
  const B = P.createBoatBody(world);
  const H = (225 + twa) * Math.PI / 180;
  B.body.quaternion.setFromAxisAngle(new CANNON.Vec3(0, 1, 0), Math.PI / 2 - H);
  if (opts.v0) B.body.velocity.set(Math.sin(H) * opts.v0, 0, -Math.cos(H) * opts.v0);
  const secs = opts.secs || 40, r = { v: 0, lee: 0, heel: 0, n: 0, turned: 0, maxHeel: 0 };
  for (let i = 0; i < secs * 60; i++) {
    const f = B.body.quaternion.vmult(new CANNON.Vec3(1, 0, 0)), hdg = Math.atan2(f.x, -f.z);
    let e = H - hdg; e = Math.atan2(Math.sin(e), Math.cos(e));
    const rud = opts.free ? (opts.rudder || 0) : Math.max(-1, Math.min(1, e * 2.2 + B.body.angularVelocity.y * 1.4));
    const o = P.stepBoat(B, { rudder: rud, sheet, jibSheet, jibMode: opts.mode || 'normal', bakSide: opts.bakSide, board: opts.board ?? 1 }, null, 1 / 60);
    world.step(1 / 60); P.ENV.time += 1 / 60;
    r.maxHeel = Math.max(r.maxHeel, Math.abs(B.heel));
    if (i > secs * 30) { r.v += o.speed; r.lee += B.leeway; r.heel += Math.abs(B.heel); r.n++; }
    r.turned = Math.atan2(Math.sin(hdg - H), Math.cos(hdg - H)) * 57.3;
  }
  r.v /= r.n; r.lee = (r.lee / r.n) * 57.3; r.heel = (r.heel / r.n) * 57.3; r.maxHeel *= 57.3;
  r.kn = r.v * 1.944; r.jside = B.jside;
  return r;
}
