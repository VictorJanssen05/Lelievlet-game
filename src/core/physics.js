// ===================== WIND, WAVES & BOAT PHYSICS =====================
// World axes: +x = east, -z = north, +y = up. Boat local: +x = bow, +y = up, +z = starboard.

const G = 9.81, RHO_W = 1000, RHO_A = 1.225;

const ENV = {
  windFrom: 225 * Math.PI / 180,   // meteorological: where the wind comes FROM (SW)
  windSpeed: 5.5,                  // m/s (≈ 4 Bft)
  time: 0,
  waves: [],                       // filled by rebuildWaves()
};

function windVec() { // direction the air moves towards (x,z), unit
  return { x: -Math.sin(ENV.windFrom), z: Math.cos(ENV.windFrom) };
}

// ---------- gusts: value noise, identical in GLSL ----------
function hash2(x, y) { const h = Math.sin(x * 127.1 + y * 311.7) * 43758.5453; return h - Math.floor(h); }
function vnoise(x, y) {
  const ix = Math.floor(x), iy = Math.floor(y), fx = x - ix, fy = y - iy;
  const ux = fx * fx * (3 - 2 * fx), uy = fy * fy * (3 - 2 * fy);
  const a = hash2(ix, iy), b = hash2(ix + 1, iy), c = hash2(ix, iy + 1), d = hash2(ix + 1, iy + 1);
  return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy;
}
// Wind field: smooth, irregular gust and lull areas that drift with the wind and slowly change shape, plus a
// gently varying wind direction across the lake. Pure function of (x, z, clock): the same for every player.
// The water shader does not recompute this (GPU float precision gives other noise values); it reads a texture that
// is filled from gustAt/windDirOffset (see water.js), so what you see is what the boat feels.
ENV.shelter = null; // (x,z) -> 0..1: wind shadow behind the trees on the windward shore
ENV.gusts = [];      // kept for compatibility (no blobs any more)
function updateGusts() {}
const GUST_L = 120;  // m: typical size of a gust patch
// The gust field drifts with the BASE wind direction (ENV.windBaseFrom), not with the slow natural wind shifts:
// the drift is speed x time, so a direction that wobbles would swing the whole field sideways at tens of m/s.
// ENV.gustBase keeps the gust clock running when the 2-hour wave clock wraps (otherwise everything jumps).
ENV.windBaseFrom = null;
ENV.gustBase = 0;
function driftVec() { const a = ENV.windBaseFrom ?? ENV.windFrom; return { x: -Math.sin(a), z: Math.cos(a) }; }
function gustRaw(x, z, t) {
  const T = t + ENV.gustBase, w = driftVec(), adv = ENV.windSpeed * 0.85 * T;
  let qx = (x - w.x * adv) / GUST_L + T * 0.004, qz = (z - w.z * adv) / GUST_L - T * 0.003;
  const wx = vnoise(qx * 0.6 + 3.1, qz * 0.6 + 1.7) - 0.5, wz = vnoise(qx * 0.6 + 7.7, qz * 0.6 + 4.2) - 0.5; // domain warp: irregular shapes
  qx += wx * 1.4; qz += wz * 1.4;
  const v = 0.55 * vnoise(qx, qz) + 0.3 * vnoise(qx * 2.07 + 5.3, qz * 2.07 + 2.9) + 0.15 * vnoise(qx * 4.3 + 9.1, qz * 4.3 + 6.4);
  return 1 + (v - 0.5) * 1.25 * Math.min(1, ENV.windSpeed / 3);
}
function gustAt(x, z, t) {
  let g = gustRaw(x, z, t);
  if (ENV.shelter) g *= ENV.shelter(x, z);
  return Math.max(0.3, Math.min(1.8, g));
}
// local wind direction offset (rad): +-~12 degrees over the lake, drifting with the wind
function windDirOffset(x, z, t) {
  const T = t + ENV.gustBase, w = driftVec(), adv = ENV.windSpeed * 0.6 * T;
  return (vnoise((x - w.x * adv) / 420 + 11.3, (z - w.z * adv) / 420 + 5.1) - 0.5) * 0.42;
}
function windVecAt(x, z, t) { const a = ENV.windFrom + windDirOffset(x, z, t); return { x: -Math.sin(a), z: Math.cos(a) }; }

// ---------- Gerstner waves (same maths in the water shader) ----------
const WAVE_SHAPE = [ // dir offset (rad), wavelength (m), relative amplitude, phase — irregular short lake chop
  [0.0, 3.6, 1.0, 0.0], [0.62, 2.7, 0.62, 1.7], [-0.71, 2.3, 0.58, 4.1], [0.27, 1.55, 0.42, 2.6],
  [-0.38, 1.25, 0.33, 5.3], [1.05, 1.9, 0.3, 0.9], [-1.12, 3.1, 0.36, 3.4], [0.14, 5.2, 0.45, 6.0],
];
function rebuildWaves() {
  const base = Math.atan2(windVec().z, windVec().x);
  const A0 = Math.min(0.09, 0.0029 * Math.pow(ENV.windSpeed, 1.5));
  ENV.waves = WAVE_SHAPE.map(([off, L, ra, ph]) => {
    const k = 2 * Math.PI / L, a = A0 * ra;
    return { dx: Math.cos(base + off), dz: Math.sin(base + off), k, a, w: Math.sqrt(G * k), ph, q: 0.5 / (k * Math.max(a, 1e-4) * WAVE_SHAPE.length) };
  });
}
rebuildWaves();

function gerstner(x, z, t, out) {
  let dx = 0, dy = 0, dz = 0;
  const sc = ENV.ampScale ? ENV.ampScale(x, z) : 1;   // waves die out near the shore
  for (const W of ENV.waves) {
    const ph = W.k * (W.dx * x + W.dz * z) - W.w * t + W.ph;
    const a = W.a * sc;
    const c = Math.cos(ph), s = Math.sin(ph), qa = Math.min(W.q, 1) * a;
    dx += qa * W.dx * c; dz += qa * W.dz * c; dy += a * s;
  }
  out.x = dx; out.y = dy; out.z = dz; return out;
}
const _g = { x: 0, y: 0, z: 0 };
function waterHeight(x, z, t) {
  let px = x, pz = z;
  for (let i = 0; i < 3; i++) { gerstner(px, pz, t, _g); px = x - _g.x; pz = z - _g.z; }
  return gerstner(px, pz, t, _g).y;
}

// ---------- boat ----------
const BOAT = {
  mass: 800,           // steel lelievlet hull ~650 kg + 2 crew
  sailArea: 10.8,      // total, for reference
  mainArea: 8.2,       // gaffel-grootzeil (m2)
  jibArea: 2.6,        // fok (m2)
  jibTackX: 2.82,      // fok tack, local x
  mastX: 1.15,         // mast forward of centre
  boomLen: 2.7,
  ceHeight: 2.5,       // centre of effort above body origin
  clr0: -0.05,         // centre of lateral resistance (board down, upright)
};

let HULL_PTS = null; // [{x, y, z, a}] from the real hull, set by setHullPoints()
function setHullPoints(st) {
  const at = (x, k) => { let i = 0; while (i < st.length - 2 && st[i + 1][0] < x) i++; const u = Math.max(0, Math.min(1, (x - st[i][0]) / (st[i + 1][0] - st[i][0]))); return st[i][k] + (st[i + 1][k] - st[i][k]) * u; };
  HULL_PTS = [];
  for (const x of [-2.1, -1.15, -0.2, 0.75, 1.7]) {
    const hb = at(x, 1), yc = Math.max(at(x, 3), -0.26), ys = at(x, 4);
    for (const zf of [-1, 0, 1]) HULL_PTS.push({ x, y: zf ? ys + 0.02 : yc, z: zf * hb * 0.7, a: (zf ? 0.46 : 0.6) * (x > 1.5 ? 0.6 : 1) * Math.min(1, hb / 0.85) });
  }
}
function createBoatBody(world) {
  const body = new CANNON.Body({ mass: BOAT.mass });
  // keep CG low: box placed so origin is near waterline, inertia ~ hull
  body.addShape(new CANNON.Box(new CANNON.Vec3(2.6, 0.4, 0.85)), new CANNON.Vec3(0, 0.0, 0));
  body.linearDamping = 0.01; body.angularDamping = 0.02;
  body.allowSleep = false;
  world.addBody(body);
  // buoyancy sample points (local)
  const pts = [];
  if (HULL_PTS) for (const h of HULL_PTS) pts.push({ p: new CANNON.Vec3(h.x, h.y, h.z), a: h.a });
  const xs = HULL_PTS ? [] : [-2.15, -1.1, 0, 1.1, 2.05], zs = [-0.62, 0, 0.62];
  for (const x of xs) for (const z of zs) {
    const rocker = 0.14 * Math.pow(x / 2.3, 2) + (x > 1.5 ? 0.06 : 0);
    const narrow = x > 1.5 ? 0.6 : (x < -1.9 ? 0.85 : 1);
    pts.push({ p: new CANNON.Vec3(x, -0.24 + rocker + Math.abs(z) * 0.05, z * narrow), a: (z === 0 ? 0.62 : 0.4) * (x > 1.5 ? 0.6 : 1) });
  }
  return { body, pts, board: 1, side: 1, fa: -1, fr: 0, boom: 0.3, jib: 0.3, rudder: 0, sheet: 0.6, aoa: 0, sailForce: 0, heel: 0, onLand: false, flap: 0 };
}

const _v = new CANNON.Vec3(), _w = new CANNON.Vec3(), _r = new CANNON.Vec3(), _f = new CANNON.Vec3(), _tmp = new CANNON.Vec3();
const _fwd = new CANNON.Vec3(), _right = new CANNON.Vec3(), _up = new CANNON.Vec3();

function pointVel(body, worldPt, out) { // v + ω × r
  _r.copy(worldPt); _r.vsub(body.position, _r);
  body.angularVelocity.cross(_r, out); out.vadd(body.velocity, out); return out;
}
function forceAtLocal(body, local, fx, fy, fz) {
  body.quaternion.vmult(local, _w); // cannon-es: point relative to centre of mass
  _f.set(fx, fy, fz); body.applyForce(_f, _w);
}

// input: { rudder:-1..1 (+ = turn to starboard/right), sheet:0..1 (0=strak aangetrokken, 1=helemaal gevierd) }
// env:   { landSDF(x,z) -> metres (positive on land) }
function stepBoat(B, input, env, dt) {
  const body = B.body, q = body.quaternion, t = ENV.time;
  q.vmult(_tmp.set(1, 0, 0), _fwd); q.vmult(_tmp.set(0, 0, 1), _right); q.vmult(_tmp.set(0, 1, 0), _up);

  // ---- buoyancy & vertical damping per point
  let wet = 0;
  for (const P of B.pts) {
    q.vmult(P.p, _w); _w.vadd(body.position, _w);
    const h = waterHeight(_w.x, _w.z, t);
    const d = Math.min(Math.max(h - _w.y, 0), 0.75);
    if (d <= 0) continue;
    wet++;
    pointVel(body, _w, _v);
    const fy = RHO_W * G * P.a * d - 2600 * P.a * _v.y;
    // a bit of horizontal skin friction against wave orbital motion
    _f.set(-3 * P.a * _v.x, fy, -3 * P.a * _v.z);
    _w.vsub(body.position, _w);
    body.applyForce(_f, _w);
  }

  // ---- hydrodynamics in boat frame: hull resistance + foils (centreboard, hull, rudder) --------------------------
  const v = body.velocity;
  const vx = v.dot(_fwd), vz = v.dot(_right);
  const inWater = wet > 0 ? 1 : 0;
  const om = body.angularVelocity, wy = om.dot(_up);
  // hull resistance: skin friction + wave-making (heavy steel hull, hull speed ~5 kn)
  const wm = Math.max(0, Math.abs(vx) - 1.55);
  const fxH = -(7 * vx * Math.abs(vx) + 4 * vx + Math.sign(vx) * 560 * wm * wm) * inWater;
  _tmp.set(0, -0.15, 0); forceAtLocal(body, _tmp, fxH * _fwd.x, fxH * _fwd.y, fxH * _fwd.z);
  // generic foil in the horizontal plane of the boat: returns local force (fx, fz)
  // a = area m2, kL = lift slope /rad, aS = stall angle, ar = aspect ratio, off = extra angle (rudder)
  let latSum = 0, latMom = 0;
  const foil = (px, py, a, kL, aS, ar, off, cdCross, noClr) => {
    const ux = vx - wy * 0 + 0, uz = vz + wy * px * -1; // velocity of the foil point (yaw adds -w*x sideways... see below)
    // ω×r for r = (px, 0, 0) about up: v_z += -wy * px  (boat local frame: +x fwd, +z stbd, +y up)
    const U2 = ux * ux + uz * uz; if (U2 < 1e-6) return;
    const U = Math.sqrt(U2), sx = Math.abs(ux) < 1e-3 ? 1e-3 * (Math.sign(ux) || 1) : ux;
    const alpha = Math.atan(uz / sx) + off;                         // angle of attack
    const aa = Math.abs(alpha), sg = Math.sign(alpha);
    const clLin = kL * aa, clMax = kL * aS;
    const cl = sg * (aa < aS ? clLin : Math.max(0.45 * clMax, clMax - (aa - aS) * kL * 0.6) * Math.min(1, Math.cos(aa) * 1.4)); // stall
    const cd = 0.012 + (cl * cl) / (Math.PI * ar * 0.85) + (aa > aS ? cdCross * Math.sin(aa) * Math.sin(aa) : 0);
    const q = 0.5 * RHO_W * U2 * a * inWater;
    // lift perpendicular to the flow, drag along it (both in local x,z)
    const fx = q * (cl * (Math.sin(off) * 0 + uz / U) - cd * ux / U), fz = q * (cl * (-ux / U) - cd * uz / U);
    _tmp.set(px, py, 0); forceAtLocal(body, _tmp, fx * _fwd.x + fz * _right.x, fx * _fwd.y + fz * _right.y, fx * _fwd.z + fz * _right.z);
    if (!noClr) { latSum += fz; latMom += fz * px; }
    return { cl, aa, aS };
  };
  // centreboard (midzwaard): raised = less area, centre moves aft and up into the case
  B.board += ((input.board ?? 1) - B.board) * Math.min(1, dt * 0.6);
  const bA = 0.3 * Math.max(0.03, B.board), bX = 0.26 + (1 - B.board) * 0.35, bY = -0.45 + (1 - B.board) * 0.22;
  const cb = foil(bX, bY, bA, 4.0, 0.23, 1.6, 0, 1.15);
  // hull as a low aspect-ratio foil, in three slices so that turning is damped along the length
  for (const [hx, ha] of [[-1.5, 0.2], [0, 0.3], [1.5, 0.34]]) foil(hx, -0.12, ha, 1.4, 0.6, 0.4, 0, 1.0); // bow carries more
  // rudder: + = trailing edge to starboard = turn to starboard
  B.rudder += (input.rudder - B.rudder) * Math.min(1, dt * 4);
  const delta = B.rudder * 0.6;
  const rd = foil(-2.55, -0.2, 0.22, 4.0, 0.3, 0.9, delta, 1.2, true);
  B.leeway = Math.atan2(vz, Math.max(0.05, Math.abs(vx)));
  B.boardLoad = cb ? cb.aa / cb.aS : 0;  // >1 = centreboard stalled, the boat slides sideways
  B.clr = Math.abs(latSum) > 1 ? latMom / latSum : bX;  // lateral resistance centre (x, m)
  B.latForce = latSum;

  // ---- angular damping (local axes)
  const wr = om.dot(_fwd), wp = om.dot(_right);
  // a heeled hull is asymmetric in the water and wants to luff up (weather helm grows with heel and speed)
  const heelNow = Math.asin(Math.max(-1, Math.min(1, _right.y)));
  const tyHeel = -1500 * heelNow * vx * Math.abs(vx) * inWater;
  const tr = -900 * wr, ty = (-(300 * wy) + tyHeel) * inWater, tp = -2400 * wp;
  body.torque.x += _fwd.x * tr + _up.x * ty + _right.x * tp;
  body.torque.y += _fwd.y * tr + _up.y * ty + _right.y * tp;
  body.torque.z += _fwd.z * tr + _up.z * ty + _right.z * tp;

  // ---- sails: mainsail and jib, each with its own sheet, lift/drag curve and centre of effort ----------------
  const fh = Math.hypot(_fwd.x, _fwd.z) || 1, fwx = _fwd.x / fh, fwz = _fwd.z / fh;
  const rtx = -fwz, rtz = fwx;
  _tmp.set(BOAT.mastX - 1.0, BOAT.ceHeight, 0); q.vmult(_tmp, _w); _w.vadd(body.position, _w);
  pointVel(body, _w, _v);
  const wv = windVecAt(_w.x, _w.z, t), gust = gustAt(_w.x, _w.z, t), ws = ENV.windSpeed * gust;
  const kf = Math.min(1, dt / 0.6);                       // apparent wind low-pass, ~0.6 s
  B.awx = (B.awx ?? wv.x * ws) + (wv.x * ws - _v.x - (B.awx ?? wv.x * ws)) * kf;
  B.awz = (B.awz ?? wv.z * ws) + (wv.z * ws - _v.z - (B.awz ?? wv.z * ws)) * kf;
  const ax = B.awx, az = B.awz, aSpd = Math.hypot(ax, az);
  const fa = ax * fwx + az * fwz, fr = ax * rtx + az * rtz;   // flow in boat frame (f = forward, r = starboard)
  B.fa = fa; B.fr = fr;
  const ff = fa / (aSpd || 1), fq = fr / (aSpd || 1);          // unit flow direction
  let phi = Math.atan2(fr, -fa);                               // flow angle measured from aft (+ = blows to starboard)
  if (Math.abs(phi) > 2.95 && Math.sign(phi) !== Math.sign(B.boom || 1)) phi = Math.sign(B.boom || 1) * Math.abs(phi);
  const heelCos = Math.max(0, _up.y), depower = heelCos * heelCos;
  const qa = 0.5 * RHO_A * aSpd * aSpd;
  // sail coefficients vs angle of attack (rad): luffing < ~6 deg, max lift ~23 deg, stalled beyond, flat plate at 90.
  // Upwind the best drive comes a bit below max lift (better lift/drag, less heel): ~15-20 deg; reaching ~20-25;
  // broad reach partly stalled; running fully stalled at ~80-90 deg (drag pushes). See tools/polar.mjs.
  const sailCL = (al) => { const as = 0.40, lf = Math.min(1, Math.max(0, (al - 0.04) / 0.1)); return lf * (al < as ? 1.55 * Math.sin(al / as * Math.PI / 2) : Math.max(0, 1.55 - (al - as) * 1.25)); };
  const sailCD = (al) => { const as = 0.40, cl = sailCL(al); return 0.05 + 0.07 * cl * cl + (al > as ? 1.3 : 0.45) * Math.sin(al) * Math.sin(al); };
  // one sail: chord angle beta (from aft, + = to starboard), area, centre of effort (local)
  let ceSum = 0, ceMom = 0, drive = 0;
  const sail = (beta, area, cex, cey, cez) => {
    const cf = -Math.cos(beta), cr = Math.sin(beta);           // chord direction luff -> leech
    const dot = cf * ff + cr * fq, al = Math.acos(Math.min(1, Math.abs(dot)));  // angle between flow and chord line
    let nf = Math.sin(beta), nr = Math.cos(beta); if (nf * ff + nr * fq < 0) { nf = -nf; nr = -nr; }
    let lf = nf - (nf * ff + nr * fq) * ff, lr = nr - (nf * ff + nr * fq) * fq; const ll = Math.hypot(lf, lr) || 1; lf /= ll; lr /= ll;
    const cl = sailCL(al), cd = sailCD(al), k = qa * area * depower;
    const Ff = k * (cl * lf + cd * ff), Fr = k * (cl * lr + cd * fq);
    _tmp.set(cex, cey, cez); forceAtLocal(body, _tmp, Ff * fwx + Fr * rtx, 0, Ff * fwz + Fr * rtz);
    ceSum += Fr; ceMom += Fr * cex; drive += Ff;
    return { al, side: nr * Math.cos(beta) + nf * Math.sin(beta) >= 0 ? 1 : -1, F: Math.hypot(Ff, Fr) };
  };
  // mainsail: the boom swings out with the wind until the main sheet stops it
  const S = 0.08 + input.sheet * 1.4; B.sheet = input.sheet;
  const target = Math.max(-S, Math.min(S, phi));
  B.boom += (target - B.boom) * Math.min(1, dt * 3);
  B.boom = Math.max(-S, Math.min(S, B.boom));
  const ms = sail(B.boom, BOAT.mainArea, BOAT.mastX - Math.cos(B.boom) * 1.38, BOAT.ceHeight, Math.sin(B.boom) * 1.38);
  // jib: normal (leeward, own sheet) | bak (held on the windward side: pushes the bow away) | los (let fly)
  const mode = input.jibMode || 'normal', Sj = 0.1 + (input.jibSheet ?? 0.4) * 1.1;
  let jt;
  // bak: held on the side chosen when it was backed (input.bakSide, the windward side at that moment, 'te loevert').
  // It stays there when the bow goes through the wind, so it helps a tack instead of fighting it.
  const bakSide = input.bakSide || -Math.sign(phi || 1);
  if (mode === 'bak') jt = bakSide * 0.5;
  else if (mode === 'los') jt = phi;                          // flies freely: no angle of attack, no force
  else jt = Math.max(-Sj, Math.min(Sj, phi * 0.95));
  B.jib += (jt - B.jib) * Math.min(1, dt * 3.5);
  const jx = BOAT.jibTackX - 0.7, js = sail(B.jib, BOAT.jibArea, jx - Math.cos(B.jib) * 0.5, BOAT.ceHeight * 0.85, Math.sin(B.jib) * 0.5);
  // results for HUD, compass and sail visuals
  B.aoa = ms.al; B.jaoa = js.al;
  B.flap = Math.max(0, 1 - ms.al / 0.1); B.jflap = mode === 'los' ? 1 : Math.max(0, 1 - js.al / 0.1);
  B.side = Math.sign(B.boom || 1) || 1; B.jside = mode === 'bak' ? bakSide : B.side;
  B.sailForce = ms.F + js.F; B.mainF = ms.F; B.jibF = js.F; B.drive = drive;
  B.ce = Math.abs(ceSum) > 1 ? ceMom / ceSum : BOAT.mastX - 0.5;   // centre of effort (x, m)
  B.stallMain = ms.al > 0.5; B.stallJib = js.al > 0.5 && mode === 'normal';
  // windage of mast, rigging and crew
  const par = 0.5 * RHO_A * aSpd * 0.8;
  _tmp.set(BOAT.mastX, 2.0, 0); forceAtLocal(body, _tmp, ax * par, 0, az * par);
  const aw = { awa: Math.atan2(fr, -fa) };

  // ---- crew hikes out automatically (righting moment)
  const heel = Math.asin(Math.max(-1, Math.min(1, _right.y)));  // + = starboard up (heeled to port)
  B.heel = heel;
  const hike = 750 * Math.max(-1, Math.min(1, heel / 0.22)) * (Math.abs(heel) < 1.2 ? 1 : 0);
  body.torque.x += _fwd.x * hike; body.torque.y += _fwd.y * hike; body.torque.z += _fwd.z * hike;

  // ---- shore
  B.onLand = false;
  if (env && env.landSDF) {
    const p = body.position, s = env.landSDF(p.x, p.z);
    if (s > -2.2) {
      B.onLand = true;
      const e = 1.5, gx = env.landSDF(p.x + e, p.z) - env.landSDF(p.x - e, p.z), gz = env.landSDF(p.x, p.z + e) - env.landSDF(p.x, p.z - e);
      const gl = Math.hypot(gx, gz) || 1, push = 2600 * (s + 2.2);
      _f.set(-gx / gl * push - 900 * v.x, 0, -gz / gl * push - 900 * v.z);
      body.applyForce(_f);
    }
  }
  return { apparent: aSpd, awa: aw.awa, gust, speed: Math.hypot(v.x, v.z), vx };
}

if (typeof module !== 'undefined') module.exports = { windDirOffset, updateGusts, setHullPoints, ENV, BOAT, rebuildWaves, waterHeight, gerstner, gustAt, createBoatBody, stepBoat, windVec };
