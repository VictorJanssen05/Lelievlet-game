// ===================== ON FOOT: walking, swimming, getting in and out of the boat =====================
// me.mode: 'foot' (walking or swimming) or 'boat' (at the helm). The game starts on the jetty next to the boat.
// While nobody is aboard the boat is held at its mooring spot (B.moor) with its sheets let go.
const WALK_V = 1.7, RUN_V = 3.6, SWIM_V = 0.9, BOARD_R = 3.0, PIER_DECK = 0.695;
const me = { bench: -1, nearBench: -1, ride: null, nearPeer: null, wave: 0, mode: 'foot', x: 0, y: 0, z: 0, yaw: 0, vy: 0, speed: 0, phase: 0, swim: false, air: false, jump: false, near: false };
const move = { x: 0, z: 0, run: false };       // walking input: x = right, z = forward (screen), -1..1
const unmanned = { rudder: 0, sheet: 1, jibSheet: 1, jibMode: 'los', board: 1 };
function loadLook() { try { return cleanLook(JSON.parse(localStorage.getItem('lv_look') || 'null') || DEFAULT_LOOK); } catch (e) { return cleanLook(DEFAULT_LOOK); } }
const sailor = makeSailor(loadLook());
scene.add(sailor.group);
const mate = makeSailor(randomLook(rnd));        // a crew mate who stays in the boat
player.group.add(mate.group);
const seatSide = { me: 1, mate: 1 };
// mooring lines of your own boat while it lies next to a jetty and nobody is aboard (updated every frame)
const myLines = [0, 1].map(() => { const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(13 * 3), 3));
  const l = new THREE.Line(g, new THREE.LineBasicMaterial({ color: 0xd8ccA0 })); l.frustumCulled = false; l.visible = false; scene.add(l); return l; });
const _la = new THREE.Vector3(), _lb = new THREE.Vector3();
function updateMyLines() {
  let show = me.mode === 'foot' && !!B.moor;
  const p = B.body.position, h = boatHeading(), fx = Math.sin(h), fz = -Math.cos(h);
  [0, 1].forEach((k) => {
    const l = myLines[k], off = k ? -2.5 : 2.4;
    _la.set(off, 0.72, 0).applyQuaternion(player.group.quaternion).add(player.group.position);
    // nearest jetty edge point
    let best = null, bd = 4.5;
    for (const s of PIERS) {
      const dx = s[2] - s[0], dz = s[3] - s[1], l2 = dx * dx + dz * dz, t = clamp(((_la.x - s[0]) * dx + (_la.z - s[1]) * dz) / l2, 0, 1);
      const cx = s[0] + dx * t, cz = s[1] + dz * t, d = Math.hypot(_la.x - cx, _la.z - cz);
      if (d < bd) { bd = d; const k2 = Math.min(1, 0.85 / (d || 1)); best = [cx + (_la.x - cx) * k2 + fx * (k ? -0.8 : 0.8), cz + (_la.z - cz) * k2 + fz * (k ? -0.8 : 0.8)]; }
    }
    l.visible = show && !!best; if (!l.visible) return;
    _lb.set(best[0], 0.85, best[1]);
    const a = l.geometry.attributes.position;
    for (let i = 0; i <= 12; i++) { const u = i / 12; a.setXYZ(i, lerp(_la.x, _lb.x, u), lerp(_la.y, _lb.y, u) - Math.sin(Math.PI * u) * 0.25, lerp(_la.z, _lb.z, u)); }
    a.needsUpdate = true;
  });
}

// height of the ground mesh (same grid as terrain.js, bilinear) so the feet stand on what you see
const GROUND_N = Q.ground, GROUND_CELL = SDF_SIZE / GROUND_N;
function groundMeshH(x, z) {
  const fx = clamp((x + SDF_SIZE / 2) / GROUND_CELL, 0, GROUND_N - 1e-6), fz = clamp((z + SDF_SIZE / 2) / GROUND_CELL, 0, GROUND_N - 1e-6);
  const i = Math.floor(fx), j = Math.floor(fz), u = fx - i, v = fz - j;
  const h = (a, b) => { const px = -SDF_SIZE / 2 + a * GROUND_CELL, pz = -SDF_SIZE / 2 + b * GROUND_CELL; return groundH(px, pz, landSDF(px, pz)); };
  return lerp(lerp(h(i, j), h(i + 1, j), u), lerp(h(i, j + 1), h(i + 1, j + 1), u), v);
}
function onPier(x, z) { // deck of a jetty under (x, z)?
  for (const s of PIERS) {
    const dx = s[2] - s[0], dz = s[3] - s[1], l2 = dx * dx + dz * dz, t = ((x - s[0]) * dx + (z - s[1]) * dz) / l2;
    if (t < 0 || t > 1) continue;
    if (Math.hypot(x - s[0] - dx * t, z - s[1] - dz * t) <= s[4]) return true;
  }
  return false;
}
// what is under your feet: { h, water } (water = too deep to stand: swim)
function surfaceAt(x, z) {
  if (onPier(x, z)) return { h: PIER_DECK, water: false };
  const g = groundMeshH(x, z);
  return g > -0.45 ? { h: Math.max(g, -0.45), water: false } : { h: g, water: true };
}
function boatHeading() { const f = B.body.quaternion.vmult(new CANNON.Vec3(1, 0, 0)); return Math.atan2(f.x, -f.z); }
function distToBoat(x, z) { // distance to the hull centreline
  const p = B.body.position, h = boatHeading(), fx = Math.sin(h), fz = -Math.cos(h);
  const t = clamp((x - p.x) * fx + (z - p.z) * fz, -2.3, 2.3);
  return Math.hypot(x - p.x - fx * t, z - p.z - fz * t);
}

// ---- start: on the middle jetty, the boat moored alongside its end
const JETTY = (() => {
  const s = PIERS[Math.floor(PIERS.length / 2)] || [START.sx, START.sz, START.x, START.z, 0.9];
  const L = Math.hypot(s[2] - s[0], s[3] - s[1]) || 1, ux = (s[2] - s[0]) / L, uz = (s[3] - s[1]) / L;
  return { ex: s[2], ez: s[3], ux, uz, vx: -uz, vz: ux };
})();
function mooredStart() {
  const J = JETTY, bx = J.ex + J.ux * 2.0 + J.vx * 2.6, bz = J.ez + J.uz * 2.0 + J.vz * 2.6, hdg = Math.atan2(J.ux, -J.uz);
  resetBoat();
  B.body.position.set(bx, 0.15, bz);
  B.body.quaternion.setFromAxisAngle(new CANNON.Vec3(0, 1, 0), Math.PI / 2 - hdg);
  B.moor = { x: bx, z: bz, hdg };
  toFoot(J.ex - J.ux * 4, J.ez - J.uz * 4, Math.atan2(J.ux, -J.uz)); // a few steps from the boat, facing the lake
}
function resetGame() { if (me.mode === 'boat') resetBoat(); else mooredStart(); } // R / reset button
function toFoot(x, z, yaw) {
  if (me.mode === 'ride') document.body.classList.remove('ride');
  me.mode = 'foot'; me.ride = null; me.bench = -1; me.x = x; me.z = z; me.yaw = yaw; me.vy = 0; me.speed = 0; me.air = false;
  const s = surfaceAt(x, z); me.swim = s.water; me.y = s.water ? waterHeight(x, z, ENV.time) - 0.3 : s.h;
  scene.add(sailor.group); sailor.group.visible = true;
  if (cam.dist < 9) cam.distFoot = cam.dist; else cam.distBoat = cam.dist; cam.dist = cam.distFoot || 5.5;
  cam.yaw = Math.atan2(Math.cos(yaw), Math.sin(yaw)) + Math.PI; cam.idle = 0; // camera behind the sailor
  document.body.classList.add('foot');
}
function boardBoat() {
  me.mode = 'boat'; me.bench = -1; B.moor = null;
  player.group.add(sailor.group);
  seatSide.me = B.crewSide || 1;
  input.sheet = 0.55; input.jibSheet = 0.5; input.jibMode = 'normal'; setJibUI();
  assist.hold = null; assist.idle = 0; B.awx = B.awz = undefined;
  cam.distFoot = cam.dist; cam.dist = cam.distBoat || 12;
  document.body.classList.remove('foot');
  flashTip('Aan boord! Roer en schoten zijn van jou. Enter: uitstappen bij de steiger of de kant.');
}
function leaveBoat() { // only when (almost) still, next to a jetty or the shore
  const p = B.body.position, v = Math.hypot(B.body.velocity.x, B.body.velocity.z);
  if (v > 0.8) { flashTip('Eerst bijna stil liggen: vier de schoten of draai in de wind.'); return; }
  let best = null, bd = 1e9;
  const h = boatHeading();
  for (let a = 0; a < 24; a++) for (const r of [1.6, 2.4, 3.2]) {
    const ang = a / 24 * Math.PI * 2, x = p.x + Math.cos(ang) * r, z = p.z + Math.sin(ang) * r;
    const s = surfaceAt(x, z); if (s.water || s.h < 0.02) continue; // dry jetty or dry land only
    if (r < bd) { bd = r; best = [x, z]; }
  }
  if (!best) { flashTip('Te ver van de steiger of de kant. Vaar tot ongeveer 2 m ervan en ga stil liggen.'); return; }
  B.moor = { x: p.x, z: p.z, hdg: h };
  toFoot(best[0], best[1], Math.atan2(best[0] - p.x, -(best[1] - p.z)));
  flashTip('Je staat aan wal. Je boot blijft hier liggen.');
}
function toggleAboard() {
  if (me.mode === 'foot' && me.bench >= 0) { standUp(); return; }
  if (me.mode === 'foot' && me.nearBench >= 0 && !me.near && !me.nearPeer) { sitDown(me.nearBench); return; }
  if (me.mode === 'boat') leaveBoat();
  else if (me.mode === 'ride') leaveRide();
  else if (me.near) boardBoat();
  else if (me.nearPeer) rideWith(me.nearPeer);
  else flashTip('Loop eerst naar je boot (het rode pijltje op de kaart).');
}
// ---- sitting on a bench (Enter near a bench; walking or Enter again stands you up)
function seatAt(i) { return i >= 1000 ? me.edgeSeat : BENCHES[i]; }
function sitDown(i) { const b = seatAt(i); if (!b) return; me.bench = i; me.x = b[0]; me.z = b[1]; me.yaw = b[2]; me.speed = 0; flashTip('Even zitten. Lopen of Enter: opstaan.'); }
function standUp() { // off a bench: a step forward; off the jetty edge: a step back onto the deck
  const b = seatAt(me.bench), k = me.bench >= 1000 ? -0.6 : 0.7; me.bench = -1; if (b) { me.x = b[0] + Math.sin(b[2]) * k; me.z = b[1] - Math.cos(b[2]) * k; }
}
// ---- sailing along in someone else's boat (multiplayer): you sit as crew, they steer
function rideWith(id) {
  const P = peers.get(id); if (!P || !P.boat) return;
  me.mode = 'ride'; me.ride = id; P.boat.group.add(sailor.group);
  cam.distFoot = cam.dist; cam.dist = 11;
  document.body.classList.add('foot', 'ride');
  flashTip(`Je vaart mee met ${P.s.n || 'een zeiler'}. Enter: uitstappen bij een steiger of de kant.`);
}
function leaveRide() {
  const P = peers.get(me.ride); if (!P) { toFoot(me.x, me.z, me.yaw); return; }
  const p = P.pos;
  let best = null, bd = 1e9;
  for (let a = 0; a < 24; a++) for (const r of [1.6, 2.4, 3.2]) {
    const ang = a / 24 * Math.PI * 2, x = p.x + Math.cos(ang) * r, z = p.z + Math.sin(ang) * r, s = surfaceAt(x, z);
    if (!s.water && s.h >= 0.02 && r < bd) { bd = r; best = [x, z]; }
  }
  if (!best) { flashTip('Uitstappen kan als de boot bijna stil naast een steiger of de kant ligt.'); return; }
  toFoot(best[0], best[1], Math.atan2(best[0] - p.x, -(best[1] - p.z)));
}

// moored: spring towards the mooring spot and heading (only while nobody is aboard)
function holdMooring(Bt) {
  const m = Bt.moor; if (!m) return;
  const b = Bt.body, p = b.position, v = b.velocity;
  _cf.set(-(p.x - m.x) * 900 - v.x * 1600, 0, -(p.z - m.z) * 900 - v.z * 1600); b.applyForce(_cf);
  const err = Math.atan2(Math.sin(m.hdg - boatHeading()), Math.cos(m.hdg - boatHeading()));
  b.torque.y += -err * 1800 - b.angularVelocity.y * 2600;
}

function updateWalker(dt) {
  const t = simT;
  if (me.mode === 'foot' && me.bench >= 0) {
    const b = seatAt(me.bench);
    if (Math.hypot(move.x, move.z) > 0.3 || !b) standUp();
    else {
      me.y = b[3] - 0.02; sailor.group.position.set(b[0], b[3] - HIP_H, b[1]); sailor.group.rotation.set(0, Math.PI / 2 - b[2], 0);
      sailor.pose({ mode: me.wave > 0 ? 'wave' : 'sit', seated: true, swing: true, t }); if (me.wave > 0) me.wave -= dt;
      me.near = false; me.nearPeer = null; me.nearBench = -1;
    }
  } else if (me.mode === 'foot') {
    // direction from the keys / joystick, relative to the camera
    const fwx = -Math.cos(cam.yaw), fwz = Math.sin(cam.yaw), rx = -fwz, rz = fwx;
    let dx = fwx * move.z + rx * move.x, dz = fwz * move.z + rz * move.x; const mag = Math.min(1, Math.hypot(dx, dz));
    const dl = Math.hypot(dx, dz); if (dl > 0.01) { dx /= dl; dz /= dl; }
    const vt = mag * (me.swim ? SWIM_V : move.run ? RUN_V : WALK_V);
    me.speed += (vt - me.speed) * Math.min(1, dt * (vt > me.speed ? 6 : 9));
    if (mag > 0.05) { const want = Math.atan2(dx, -dz); me.yaw += clamp(Math.atan2(Math.sin(want - me.yaw), Math.cos(want - me.yaw)), -dt * 9, dt * 9); }
    let nx = clamp(me.x + Math.sin(me.yaw) * me.speed * dt, -1150, 1150), nz = clamp(me.z - Math.cos(me.yaw) * me.speed * dt, -1150, 1150);
    [nx, nz] = pushOut(nx, nz, 0.3); // houses, trees, windmills
    const s = surfaceAt(nx, nz);
    // a step up of more than ~0.55 m (e.g. from the water onto a jetty) needs a jump, unless you are swimming
    if (!(s.h - me.y > 0.55 && !me.swim && !me.air)) { me.x = nx; me.z = nz; } else me.speed *= 0.3;
    const here = surfaceAt(me.x, me.z), wh = waterHeight(me.x, me.z, ENV.time);
    if (me.jump && !me.air && !me.swim) { me.vy = 4.0; me.air = true; }
    me.jump = false;
    if (me.air) {
      me.vy -= 9.81 * dt; me.y += me.vy * dt;
      if (!here.water && me.y <= here.h) { me.y = here.h; me.air = false; me.vy = 0; }
      if (here.water && me.y <= wh - 0.3) { me.air = false; me.vy = 0; }
    } else if (here.water) {
      if (!me.swim && me.y > wh + 0.2) { me.air = true; me.vy = 0; } // walked off the edge: fall in
      else { me.swim = true; me.y = lerp(me.y, wh - 0.3, Math.min(1, dt * 6)); }
    } else {
      if (me.y - here.h > 0.35 && !me.swim) { me.air = true; me.vy = 0; } // stepped off a jetty onto lower ground
      else { me.swim = false; me.y = lerp(me.y, here.h, Math.min(1, dt * 14)); }
    }
    const ph0 = me.phase;
    me.phase += dt * (me.swim ? 2.6 : 2 * Math.PI * (0.9 + me.speed * 0.42) / 2) * (me.swim ? 1 : Math.min(1, me.speed / 0.3 + 0.2));
    // sounds: a footstep each time a foot comes down (wood on a jetty, softer on grass), splash when falling in
    if (!me.air && me.speed > 0.3 && Math.floor(ph0 / Math.PI) !== Math.floor(me.phase / Math.PI)) sfx(me.swim ? 'swim' : onPier(me.x, me.z) ? 'wood' : 'grass', me.speed > 2.4 ? 1.3 : 1);
    if (me.swim && !me.wasSwim) { sfx('splash', clamp(Math.abs(me.vy) / 3 + 0.5, 0.5, 1.2)); for (let k = 0; k < 4; k++) { const a = k * 1.57; emitSpray(6, me.x - Math.cos(a) * 1.6, me.z - Math.sin(a) * 1.6, Math.cos(a), Math.sin(a), 1.2, 1); } }
    me.wasSwim = me.swim;
    sailor.group.position.set(me.x, me.y, me.z);
    sailor.group.rotation.set(0, Math.PI / 2 - me.yaw, 0);
    if (me.wave > 0) me.wave -= dt;
    if (me.wasAir && !me.air && !me.swim) me.land = 0.22; me.wasAir = me.air; if (me.land > 0) me.land -= dt;
    const mode = me.land > 0 ? 'land' : me.air ? 'jump' : me.swim ? 'swim' : me.speed > 2.4 ? 'run' : me.speed > 0.15 ? 'walk' : me.wave > 0 ? 'wave' : 'stand';
    sailor.pose({ mode, phase: me.phase, speed: me.speed, t });
    me.near = distToBoat(me.x, me.z) < BOARD_R && Math.abs(me.y - B.body.position.y) < 1.6;
    me.nearPeer = null; me.nearBench = -1;
    BENCHES.forEach((b, i) => { if (Math.hypot(me.x - b[0], me.z - b[1]) < 1.3) me.nearBench = i; });
    // standing near the edge of a jetty: you can sit on the edge with your legs over the water
    if (me.nearBench < 0 && !me.air && !me.swim) for (const s of PIERS) {
      const dx = s[2] - s[0], dz = s[3] - s[1], L = Math.hypot(dx, dz), t = ((me.x - s[0]) * dx + (me.z - s[1]) * dz) / (L * L);
      if (t < 0.15 || t > 1) continue;
      const vx = -dz / L, vz = dx / L, lat = (me.x - s[0]) * vx + (me.z - s[1]) * vz;
      if (Math.abs(lat) > 0.3 && Math.abs(lat) < s[4] + 0.05) {
        // seat between two piles (they stand every 4 m from the middle of the jetty)
        const mid = L / 2, a = clamp(Math.round((t * L - mid - 2) / 4) * 4 + 2 + mid, 0.15 * L, L - 0.5) / L;
        const sd = Math.sign(lat), cx = s[0] + dx * a + vx * sd * 0.72, cz = s[1] + dz * a + vz * sd * 0.72;
        me.edgeSeat = [cx, cz, Math.atan2(vx * sd, -vz * sd), PIER_DECK + 0.04]; me.nearBench = 1000; break; }
    }
    if (!me.near) for (const [id, P] of peers) { // someone else's boat with its skipper aboard: you can sail along
      if (!P.boat || !P.s || P.s.m !== 'boat') continue;
      const f = new THREE.Vector3(1, 0, 0).applyQuaternion(P.quat), t = clamp((me.x - P.pos.x) * f.x + (me.z - P.pos.z) * f.z, -2.3, 2.3);
      if (Math.hypot(me.x - P.pos.x - f.x * t, me.z - P.pos.z - f.z * t) < BOARD_R && ridersOf(P.s.id).length < CREW_SEATS.length) { me.nearPeer = id; break; }
    }
  } else if (me.mode === 'ride') {
    const P = peers.get(me.ride);
    if (!P || !P.boat) toFoot(me.x, me.z, me.yaw);
    else {
      const mine = ridersOf(P.s.id).length; // other riders already in that boat sit in front of me
      seat(sailor, CREW_SEATS[Math.min(mine, CREW_SEATS.length - 1)], P.side, 'hike', t, P.s.h || 0);
      me.x = P.pos.x; me.z = P.pos.z; me.near = false; me.nearPeer = null;
    }
  } else {
    // at the helm: sit on the windward side, lean out when the boat heels
    seatSide.me += clamp((B.crewSide || 1) - seatSide.me, -dt * 2.2, dt * 2.2);
    seat(sailor, -1.6, seatSide.me, 'helm', t);
    holdTiller(sailor, player, seatSide.me);
    sailor.group.visible = cam.mode !== 2;    // first-person view from the helm
    me.near = false;
  }
  updateMyLines();
  // the mate sits forward of the helmsman (also in a moored boat)
  seatSide.mate += clamp((B.crewSide || 1) - seatSide.mate, -dt * 2.2, dt * 2.2);
  seat(mate, -0.35, seatSide.mate, me.mode === 'boat' ? 'hike' : 'sit', t + 3);
  updateSheets(seatSide.me);
  // other players sailing along with me take the crew seats; my own crew mate makes room
  const riders = peers.size ? ridersOf(myId) : []; mate.group.visible = riders.length === 0;
}
const _tip = new THREE.Vector3();
// sheets of your own boat: main sheet boom -> block at the stern -> helmsman's hand; jib sheet clew -> fairlead -> crew's hand
const sheetLines = ['main', 'jib'].map(() => { const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(3 * 3), 3));
  const l = new THREE.Line(g, new THREE.LineBasicMaterial({ color: 0xe8dcc0 })); l.frustumCulled = false; player.group.add(l); return l; });
const _s1 = new THREE.Vector3(), _s2 = new THREE.Vector3(), _s3 = new THREE.Vector3();
function setLine(l, a, b, c) { const p = l.geometry.attributes.position; p.setXYZ(0, a.x, a.y, a.z); p.setXYZ(1, b.x, b.y, b.z); p.setXYZ(2, c.x, c.y, c.z); p.needsUpdate = true; }
function updateSheets(helmSide) {
  const P = player.parts, g = player.group, aboard = me.mode === 'boat';
  g.updateMatrixWorld(true);
  // main sheet: block on the aft thwart, the helmsman's forward hand holds the tail
  const tB = (-2.3 - XS) / HL, block = _s2.set(-2.3, hullYS(tB) - 0.12, 0);
  _s1.set(-(P.boom.children[0] ? 2.45 : 2.3), -0.02, 0).applyMatrix4(P.boom.matrix);
  if (aboard) { const fwd = helmSide >= 0 ? 1 : 0; sailor.reach(fwd, g.localToWorld(_s3.set(-1.2, hullYS((-1.2 - XS) / HL) + 0.05, helmSide * 0.3))); g.worldToLocal(sailor.hand(fwd, _s3)); }
  else _s3.copy(block).add(new THREE.Vector3(0.3, 0, 0.1));
  setLine(sheetLines[0], _s1, block, _s3);
  // jib sheet: from the clew to a fairlead on the leeward side deck, the crew's inboard hand holds it
  const jp = P.jib.geometry.attributes.position, clew = _s1.fromBufferAttribute(jp, SAIL_NU);
  const lee = -(B.crewSide || 1), tF = (0.35 - XS) / HL, lead = _s2.set(0.35, hullYS(tF) - 0.02, lee * (hullHB(tF) - 0.06));
  if (mate.group.visible && mate.group.parent === g) { const inb = seatSide.mate >= 0 ? 0 : 1; mate.reach(inb, g.localToWorld(_s3.set(-0.05, hullYS((-0.05 - XS) / HL) + 0.1, seatSide.mate * 0.15))); g.worldToLocal(mate.hand(inb, _s3)); }
  else _s3.copy(lead);
  setLine(sheetLines[1], clew, lead, _s3);
}
function holdTiller(S, boat, side) { // helmsman's aft hand on the end of the tiller (follows the rudder)
  const P = boat.parts; if (!P.tillerTip) return;
  boat.group.updateMatrixWorld(true);
  P.rud.localToWorld(_tip.copy(P.tillerTip));
  S.reach(side >= 0 ? 0 : 1, _tip);
}
function seat(S, x, side, mode, t, heel = B.heel) { // place a sailor on the side deck at station x; side -1..1 (port..starboard)
  const tt = (x - XS) / HL, w = hullHB(tt) - 0.14, ys = hullYS(tt) - 0.04;
  const crossing = Math.abs(side) < 0.7 && mode !== 'sit'; // going about: duck under the boom
  if (crossing) mode = 'duck';
  S.group.position.set(x, ys - HIP_H - (crossing ? 0.22 : 0), side * w);
  S.group.rotation.set(0, side * (Math.PI / 2 - 0.45), 0);     // facing in and a bit forward; crossing over = facing forward
  const lean = mode === 'sit' ? 0 : clamp(0.12 + Math.abs(heel || 0) * 1.3, 0, 0.75) * Math.abs(side);
  const spd = Math.hypot(B.body.velocity.x, B.body.velocity.z);
  S.pose({ mode, lean, t, mood: S === sailor || S === mate ? (Math.abs(B.heel || 0) > 0.55 || B.capsized ? 'oh' : spd > 1.9 ? 'happy' : '') : '' });
}
