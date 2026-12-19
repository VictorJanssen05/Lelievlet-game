// ===================== 4-DOF PHYSICS IN THE GAME (USE_NEW_PHYSICS, fase 7) =====================
// Bridge between the pure model in src/physics/ (SNAME axes) and the game (cannon body, three.js axes, input).
//   game world: x = east, z = south, y = up   <->   SNAME: X = north = -z, Y = east = x, Z = down
//   heading psi: compass (0 = north, + = clockwise) = the game's atan2(f.x, -f.z); heel phi > 0 = SB down.
// The cannon body stays the boat's pose for render, HUD, collisions and multiplayer: it is made STATIC
// (world.step leaves it alone) and this file writes position, attitude and velocities into it.
// Heave and pitch follow the water (waterHeight at bow and stern); surge, sway, yaw and roll come from the solver.
const P4_WL = 0.057;            // body origin above the waterline (rest waterline body-y ~ -0.057)
const P4_HALF = 1.8;            // m: bow / stern sample points for heave and pitch
const _p4f = new CANNON.Vec3(), _p4r = new CANNON.Vec3(), _p4u = new CANNON.Vec3();
const _p4qy = new CANNON.Quaternion(), _p4qp = new CANNON.Quaternion(), _p4qr = new CANNON.Quaternion(), _p4q = new CANNON.Quaternion();
const P4_AXIS_X = new CANNON.Vec3(1, 0, 0), P4_AXIS_Y = new CANNON.Vec3(0, 1, 0), P4_AXIS_Z = new CANNON.Vec3(0, 0, 1);

/** solver state from the cannon body (start, reset, rightBoat, mooring: anything that moved the body) */
function p4FromBody(B) {
  const b = B.body, q = b.quaternion;
  q.vmult(P4_AXIS_X, _p4f); q.vmult(P4_AXIS_Z, _p4r);
  const psi = Math.atan2(_p4f.x, -_p4f.z), phi = Math.asin(clamp(-_p4r.y, -1, 1));
  const vN = -b.velocity.z, vE = b.velocity.x, c = Math.cos(psi), s = Math.sin(psi);
  const S = P4Solver.createBoat({ X: -b.position.z, Y: b.position.x, psi, phi, u: vN * c + vE * s, v: -vN * s + vE * c, r: -b.angularVelocity.y, p: b.angularVelocity.dot(_p4f) });
  S.sail.deltaMain = B.boom || 0; S.sail.deltaJib = B.jib || 0;
  return S;
}

/** solver state -> cannon body (pose + velocities), remembers what it wrote */
function p4ToBody(B, S, t, dt) {
  const b = B.body, x = S.Y, z = -S.X, fx = Math.sin(S.psi), fz = -Math.cos(S.psi);
  const hb = waterHeight(x + fx * P4_HALF, z + fz * P4_HALF, t), hs = waterHeight(x - fx * P4_HALF, z - fz * P4_HALF, t);
  const y = (hb + hs) / 2 + P4_WL, pitch = Math.atan2(hb - hs, 2 * P4_HALF);
  const vy = B.p4w ? (y - B.p4w.y) / Math.max(dt, 1e-3) : 0;
  _p4qy.setFromAxisAngle(P4_AXIS_Y, Math.PI / 2 - S.psi);
  _p4qp.setFromAxisAngle(P4_AXIS_Z, pitch);
  _p4qr.setFromAxisAngle(P4_AXIS_X, S.phi);
  _p4qy.mult(_p4qp, _p4q); _p4q.mult(_p4qr, b.quaternion);
  b.position.set(x, y, z);
  const c = Math.cos(S.psi), s = Math.sin(S.psi), dX = S.u * c - S.v * s, dY = S.u * s + S.v * c;
  b.velocity.set(dY, vy, -dX);
  b.angularVelocity.set(fx * S.p, -S.r, fz * S.p);
  const q = b.quaternion;
  B.p4w = { x, y, z, qx: q.x, qy: q.y, qz: q.z, qw: q.w };
}

/** did something else (reset, rightBoat, mooring start, hot reload) move the body since we wrote it? */
function p4Moved(B) {
  const w = B.p4w, p = B.body.position, q = B.body.quaternion;
  return !w || Math.abs(p.x - w.x) > 1e-6 || Math.abs(p.y - w.y) > 1e-6 || Math.abs(p.z - w.z) > 1e-6 ||
    Math.abs(q.x - w.qx) > 1e-6 || Math.abs(q.y - w.qy) > 1e-6 || Math.abs(q.z - w.qz) > 1e-6 || Math.abs(q.w - w.qw) > 1e-6;
}

// input: { rudder -1..1 (+ = turn to SB), sheet 0..1, jibSheet 0..1, jibMode 'normal'|'bak'|'los', board 0..1 }
// env:   { landSDF(x,z) -> metres (positive on land) }
function stepBoat4(B, input, env, dt) {
  const body = B.body, t = ENV.time;
  if (!B.p4 || p4Moved(B)) { B.p4 = p4FromBody(B); B.p4crewY = 0; B.p4bak = null; }
  const S = B.p4, last = S.diag;
  const p = body.position;

  // ---- world forces collected on the body this frame (collideBoat, holdMooring) + the shore
  B.onLand = false;
  if (env && env.landSDF) {
    const s = env.landSDF(p.x, p.z);
    if (s > -2.2) {
      B.onLand = true;
      const e = 1.5, gx = env.landSDF(p.x + e, p.z) - env.landSDF(p.x - e, p.z), gz = env.landSDF(p.x, p.z + e) - env.landSDF(p.x, p.z - e);
      const gl = Math.hypot(gx, gz) || 1, push = 2600 * (s + 2.2);
      body.force.x += -gx / gl * push - 900 * body.velocity.x; body.force.z += -gz / gl * push - 900 * body.velocity.z;
    }
  }
  const lvl = P4M.worldToLevel(-body.force.z, body.force.x, S.psi);
  const ext = { x: lvl.x, y: lvl.y, N: -body.torque.y };
  B.p4ext = ext;
  body.force.setZero(); body.torque.setZero();
  body.type = CANNON.Body.STATIC;      // world.step must not move it: the pose comes from the solver

  // ---- controls (same smoothing as the old physics)
  B.rudder += (input.rudder - B.rudder) * Math.min(1, dt * 4);
  B.board += ((input.board ?? 1) - B.board) * Math.min(1, dt * 0.6);
  B.sheet = input.sheet;
  const mode = input.jibMode || 'normal';
  let jibMode = 'auto', jibSheetMax = 0.1 + (input.jibSheet ?? 0.4) * 1.1;
  if (mode === 'los') jibSheetMax = P4Sails.MAIN_MAX;                     // let fly
  if (mode === 'bak') { if (!B.p4bak) B.p4bak = last && last.apparentAngle < 0 ? 'backed_bb' : 'backed_sb'; jibMode = B.p4bak; } // held to windward
  else B.p4bak = null;
  // crew moves to windward as the boat heels to leeward (0.6 m/s, at most 0.6 m off the centreline)
  const windSide = last ? Math.sign(last.apparentAngle) || 1 : 1;     // + = wind from SB
  const lean = Math.max(0, -S.phi * windSide);
  const crewTarget = windSide * 0.6 * clamp(lean / 0.21, 0, 1);
  B.p4crewY += clamp(crewTarget - B.p4crewY, -0.6 * dt, 0.6 * dt);
  const crew = P4C.DEFAULT_CREW.map((c) => ({ ...c, y: B.p4crewY }));
  const ctrl = { tillerAngle: -B.rudder * 0.6, mainSheetMax: Math.min(P4Sails.MAIN_MAX, 0.08 + input.sheet * 1.4), jibSheetMax, jibMode, boardDepth: B.board, crew };

  // ---- wind at the boat (gusts and shifts as in the old physics), SNAME world
  const wv = windVecAt(p.x, p.z, t), gust = gustAt(p.x, p.z, t), ws = ENV.windSpeed * gust;
  // other sailing boats (AI fleet and other players) for the fleet wind (fase 9): SNAME X = -z, Y = x
  const fleet = [];
  for (const A of ai) fleet.push({ X: -A.z, Y: A.x, psi: A.hd });
  for (const P of peers.values()) if (P.pos && P.quat && P.s && P.s.m !== 'foot') { const f = new THREE.Vector3(1, 0, 0).applyQuaternion(P.quat); fleet.push({ X: -P.pos.z, Y: P.pos.x, psi: Math.atan2(f.x, -f.z) }); }
  const D = P4Solver.advance(S, ctrl, { windX: -wv.z * ws, windY: wv.x * ws, ext, fleet }, dt) || last;
  p4ToBody(B, S, t, dt);
  if (!D) return { apparent: ws, awa: 0, gust, speed: 0, vx: 0 };

  // ---- results for HUD, compass, sail visuals, audio and multiplayer (same fields as stepBoat)
  const fold = (a) => Math.min(Math.abs(a), Math.PI - Math.abs(a)); // angle between flow and chord line, 0..PI/2
  B.boom = S.sail.deltaMain; B.jib = S.sail.deltaJib;
  B.heel = -S.phi;                      // old convention: + = SB up
  B.leeway = D.leewayAngle;
  B.boardLoad = Math.abs(D.alphaBoard) / 0.26;
  B.ce = D.x_CE; B.clr = D.x_CLR; B.latForce = D.sumFy;
  B.aoa = fold(D.alphaMain); B.jaoa = jibMode === 'auto' || mode === 'bak' ? fold(D.alphaJib) : 0;
  B.flap = Math.max(0, 1 - B.aoa / 0.1); B.jflap = mode === 'los' ? 1 : Math.max(0, 1 - B.jaoa / 0.1);
  B.side = Math.sign(B.boom || 1) || 1; B.jside = Math.sign(B.jib || B.side) || 1;
  B.mainF = D.mainF; B.jibF = D.jibF; B.sailForce = D.mainF + D.jibF; B.drive = D.sumFx;
  B.stallMain = D.telltales.mainLow === 'stalled'; B.stallJib = D.telltales.jib === 'stalled' && mode === 'normal';
  const aw = D.apparentSpeed, awa = D.apparentAngle;   // FROM, frame b: 0 = ahead, + = from SB
  B.fa = -aw * Math.cos(awa); B.fr = -aw * Math.sin(awa);   // air flow in the boat frame (towards)
  const fx = Math.sin(S.psi), fz = -Math.cos(S.psi);   // game-world bow; SB = (-fz, fx)
  B.awx = B.fa * fx - B.fr * fz; B.awz = B.fa * fz + B.fr * fx;
  B.gybe = D.gybeEvent; B.byTheLee = D.isByTheLee; B.flooding = D.isFlooding; B.p4diag = D;
  return { apparent: aw, awa: Math.atan2(B.fr, -B.fa), gust, speed: Math.hypot(S.u, S.v), vx: S.u };
}

if (typeof module !== 'undefined') module.exports = { stepBoat4 };
