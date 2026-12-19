// ===================== AI BOATS & SWANS =====================
const ai = [];
const safeEllipse = (cx, cz, rx, rz) => { for (let k = 0; k < 12; k++) { let ok = landSDF(cx, cz) < -40; for (let a = 0; a < 6.28 && ok; a += 0.2) ok = landSDF(cx + Math.cos(a) * rx, cz + Math.sin(a) * rz) < -35; if (ok) return [cx, cz, rx, rz]; rx *= 0.8; rz *= 0.8; } return [cx, cz, 30, 30]; };
// Speed of a lelievlet (m/s) at 6.2 m/s true wind, by true wind angle in degrees (0 = head to wind).
// Same ballpark as the player's boat with good trim; inside ~40 degrees it does not sail at all.
const AI_POLAR = [[0, 0], [38, 0], [45, 1.6], [60, 1.85], [90, 2.0], [110, 1.95], [135, 1.7], [160, 1.5], [180, 1.4]];
function aiPolar(twaDeg) {
  for (let i = 1; i < AI_POLAR.length; i++) if (twaDeg <= AI_POLAR[i][0]) { const [a0, v0] = AI_POLAR[i - 1], [a1, v1] = AI_POLAR[i]; return v0 + (v1 - v0) * (twaDeg - a0) / (a1 - a0); }
  return AI_POLAR[AI_POLAR.length - 1][1];
}
const wrapA = (a) => Math.atan2(Math.sin(a), Math.cos(a));
const AI_NOGO = 46 * Math.PI / 180;
for (const [cx0, cz0, rx0, rz0, sp] of [[0, -80, 260, 160, 0.010], [100, 150, 170, 110, -0.013], [-60, -250, 140, 170, 0.015], [180, -20, 110, 190, -0.011]]) {
  const [cx, cz, rx, rz] = safeEllipse(cx0, cz0, rx0, rz0);
  const b = buildLelievlet({ logo: false, crew: false, lowDetail: true, white: ai.length % 2 === 1 });
  const helm = makeSailor(randomLook(rnd)), crew = makeSailor(randomLook(rnd)); b.group.add(helm.group, crew.group);
  // a round of 8 marks on a safe ellipse; the boat sails from mark to mark and tacks when a mark is upwind
  const th0 = rnd() * 6.28, dir = Math.sign(sp) || 1, wps = [];
  for (let k = 0; k < 8; k++) { const a = th0 + dir * k * Math.PI / 4; wps.push([cx + Math.cos(a) * rx, cz + Math.sin(a) * rz]); }
  const [x0, z0] = wps[0], [x1, z1] = wps[1];
  scene.add(b.group); ai.push({ helm, crew, side: 1, b, wps, wi: 1, x: x0, z: z0, hd: Math.atan2(x1 - x0, -(z1 - z0)), v: 1.2, tack: 0, tackT: 0, ph: rnd() * 6.28,
    st: { boom: 0, jib: 0, rudder: 0, sailForce: 160, side: 1, flap: 0, fa: -1, fr: 0, heel: 0, board: 1 } });
  shapeSail(b.parts.main, 1, 0.18, 0, 0);
}
function updateAI(A, dt) {
  // course: straight to the next mark, or close-hauled on one tack if the mark is upwind
  let [tx, tz] = A.wps[A.wi];
  if ((tx - A.x) ** 2 + (tz - A.z) ** 2 < 35 * 35) { A.wi = (A.wi + 1) % A.wps.length; [tx, tz] = A.wps[A.wi]; }
  const brg = Math.atan2(tx - A.x, -(tz - A.z)), wf = ENV.windFrom;
  let want = brg;
  A.tackT += dt;
  if (Math.abs(wrapA(brg - wf)) < AI_NOGO) {
    const hS = wf + AI_NOGO, hP = wf - AI_NOGO, dS = Math.abs(wrapA(hS - brg)), dP = Math.abs(wrapA(hP - brg));
    if (!A.tack) A.tack = dS < dP ? 1 : -1;
    else if (A.tackT > 8 && (A.tack === 1 ? dP + 0.35 < dS : dS + 0.35 < dP)) { A.tack = -A.tack; A.tackT = 0; }
    want = A.tack === 1 ? hS : hP;
    // shore ahead on this tack: go about
    if (A.tackT > 8 && landSDF(A.x + Math.sin(want) * 30, A.z - Math.cos(want) * 30) > -12) { A.tack = -A.tack; A.tackT = 0; want = A.tack === 1 ? hS : hP; }
  } else A.tack = 0;
  A.hd += clamp(wrapA(want - A.hd), -0.35 * dt, 0.35 * dt);
  // speed from the polar, the local wind (gusts) and the wind strength; keeps way through a tack
  const ws = ENV.windSpeed * gustAt(A.x, A.z, ENV.time), twa = Math.abs(wrapA(A.hd - wf)) * 57.3;
  let vt = aiPolar(twa) * clamp(Math.sqrt(ws / 6.2), 0.45, 1.25);
  const bp = B.body.position, rx = bp.x - A.x, rz = bp.z - A.z, fx = Math.sin(A.hd), fz = -Math.cos(A.hd);
  const ahead = rx * fx + rz * fz, side = Math.abs(rx * fz - rz * fx);
  if (ahead > 0 && ahead < 16 && side < 4.5) vt = 0; // the player is right in front: stop instead of sailing through
  A.v += (vt - A.v) * Math.min(1, dt / 4);
  A.x += fx * A.v * dt; A.z += fz * A.v * dt;
  // sails and heel from the wind relative to the boat
  const hd = A.hd, x = A.x, z = A.z, y = waterHeight(x, z, ENV.time);
  const wv = windVec(), fa = wv.x * Math.sin(hd) + wv.z * -Math.cos(hd), fr = wv.x * Math.cos(hd) + wv.z * Math.sin(hd);
  const phi = Math.atan2(fr, -fa), sd = Math.sign(phi) || 1, twaR = Math.PI - Math.abs(phi);
  A.st.boom = lerp(A.st.boom, sd * clamp(Math.abs(phi) - 0.35, 0.12, 1.4), 0.03); A.st.jib = A.st.boom * 0.8;
  A.st.fa = fa; A.st.fr = fr; A.st.side = sd;
  A.b.parts.main.scale.z = sd;
  poseBoat(A.b.parts, A.st, simT, false);
  A.b.group.position.set(x, y + 0.1, z);
  A.b.group.rotation.set(0, Math.PI / 2 - hd, 0);
  A.b.group.rotateX(-sd * (0.05 + 0.12 * Math.sin(Math.min(twaR, Math.PI / 2))) * ENV.windSpeed / 6 * clamp(A.v / 1.6, 0, 1));
  A.b.group.rotateZ(Math.sin(simT * 1.3 + A.ph) * 0.03);
  // the crew sits on the high side and leans out a bit more when it blows
  A.side += clamp((A.st.crewSide || 1) - A.side, -dt * 2, dt * 2);
  const heelVis = (0.05 + 0.12 * Math.sin(Math.min(twaR, Math.PI / 2))) * ENV.windSpeed / 6 * clamp(A.v / 1.6, 0, 1);
  seat(A.helm, -1.6, A.side, 'helm', simT + A.ph, heelVis); holdTiller(A.helm, A.b, A.side);
  const myPos = me.mode === 'foot' ? [me.x, me.z] : [B.body.position.x, B.body.position.z], dMe = Math.hypot(myPos[0] - A.x, myPos[1] - A.z);
  if (dMe < 18 && !A.waved) { A.waved = true; A.waveT = 2.5; } if (dMe > 40) A.waved = false; if (A.waveT > 0) A.waveT -= dt;
  seat(A.crew, -0.35, A.side, 'hike', simT + A.ph * 2, heelVis);
  if (A.waveT > 0 && Math.abs(A.side) > 0.7) A.crew.pose({ mode: 'wave', seated: true, t: simT + A.ph }); // a friendly wave to you
}
const swans = [];
{
  const wm = new THREE.MeshStandardMaterial({ color: 0xf6f6f2, roughness: 0.6 }), bm = new THREE.MeshStandardMaterial({ color: 0xe0701a });
  for (let i = 0; i < 7; i++) {
    let x, z, tr = 0; do { const P = LAKE[Math.floor(rnd() * LAKE.length)]; x = P[0] + (rnd() - 0.5) * 40; z = P[1] + (rnd() - 0.5) * 40; } while ((landSDF(x, z) > -8 || landSDF(x, z) < -30) && tr++ < 50);
    const g = new THREE.Group();
    g.add(new THREE.Mesh(new THREE.SphereGeometry(1, 12, 8).scale(0.42, 0.2, 0.22).translate(0, 0.1, 0), wm));
    g.add(new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.05, 0.45).rotateZ(-0.25).translate(0.3, 0.35, 0), wm));
    g.add(new THREE.Mesh(new THREE.SphereGeometry(0.06, 8, 6).scale(1.4, 1, 1).translate(0.38, 0.57, 0), wm));
    g.add(new THREE.Mesh(new THREE.ConeGeometry(0.025, 0.1, 6).rotateZ(-Math.PI / 2).translate(0.48, 0.56, 0), bm));
    g.position.set(x, 0, z); scene.add(g); swans.push({ g, x, z, a: rnd() * 6.28, ph: rnd() * 10 });
  }
}
// ducks: small families near the shore, the young ones follow the mother in a line
const ducks = [];
{
  const brown = new THREE.MeshStandardMaterial({ color: 0x7a5a3a, roughness: 0.8 }), green = new THREE.MeshStandardMaterial({ color: 0x1f5a34, roughness: 0.5 }), bill = new THREE.MeshStandardMaterial({ color: 0xe8a21a });
  const duck = (s, head) => { const g = new THREE.Group();
    g.add(new THREE.Mesh(new THREE.SphereGeometry(1, 10, 8).scale(0.2 * s, 0.1 * s, 0.11 * s).translate(0, 0.05 * s, 0), brown));
    g.add(new THREE.Mesh(new THREE.SphereGeometry(0.06 * s, 8, 6).translate(0.15 * s, 0.16 * s, 0), head));
    g.add(new THREE.Mesh(new THREE.ConeGeometry(0.022 * s, 0.07 * s, 5).rotateZ(-Math.PI / 2).translate(0.22 * s, 0.155 * s, 0), bill));
    scene.add(g); return g; };
  for (let f = 0; f < 5; f++) {
    let x = 0, z = 0; for (let tr = 0; tr < 60; tr++) { const P = LAKE[Math.floor(rnd() * LAKE.length)]; x = P[0] + (rnd() - 0.5) * 30; z = P[1] + (rnd() - 0.5) * 30; const s = landSDF(x, z); if (s < -5 && s > -18) break; }
    const fam = { x, z, a: rnd() * 6.28, members: [] };
    const n = 2 + Math.floor(rnd() * 4);
    for (let i = 0; i <= n; i++) fam.members.push({ g: duck(i ? 0.6 : 1, i ? brown : green), x: x - i * 0.5, z, ph: rnd() * 6 });
    ducks.push(fam);
  }
}
function updateDucks(dt) {
  const bp = B.body.position;
  for (const F of ducks) {
    F.a += Math.sin(simT * 0.2 + F.x) * dt * 0.3;
    const away = Math.hypot(F.x - bp.x, F.z - bp.z) < 12, sp = away ? 0.9 : 0.25; // hurry away from boats
    if (away) F.a = Math.atan2(F.z - bp.z, F.x - bp.x);
    const nx = F.x + Math.cos(F.a) * sp * dt, nz = F.z + Math.sin(F.a) * sp * dt, s = landSDF(nx, nz);
    if (s > -3 || s < -40) F.a += Math.PI * 0.6 * dt * 5; else { F.x = nx; F.z = nz; }
    let px = F.x, pz = F.z;
    F.members.forEach((m, i) => {
      if (i) { const dx = px - m.x, dz = pz - m.z, d = Math.hypot(dx, dz); if (d > 0.55) { m.x += dx / d * (d - 0.55); m.z += dz / d * (d - 0.55); } m.a = Math.atan2(dz, dx); } else { m.x = F.x; m.z = F.z; m.a = F.a; }
      m.g.position.set(m.x, waterHeight(m.x, m.z, ENV.time) + Math.sin(simT * 3 + m.ph) * 0.01, m.z); m.g.rotation.y = -m.a;
      px = m.x; pz = m.z;
    });
  }
}
// gulls: circling over the lake, flapping now and then and gliding
const gulls = [];
{
  const white = new THREE.MeshLambertMaterial({ color: 0xf4f4f0, side: THREE.DoubleSide }), grey = new THREE.MeshLambertMaterial({ color: 0x9aa0a8, side: THREE.DoubleSide });
  const wingG = new THREE.BufferGeometry(); wingG.setAttribute('position', new THREE.Float32BufferAttribute([0, 0, 0, -0.18, 0, 0.55, 0.12, 0, 0.5, 0.05, 0, 0.9, -0.12, 0, 0.85], 3)); wingG.setIndex([0, 1, 2, 2, 1, 3, 1, 4, 3]); wingG.computeVertexNormals();
  for (let i = 0; i < 7; i++) {
    const g = new THREE.Group();
    g.add(new THREE.Mesh(new THREE.SphereGeometry(1, 8, 6).scale(0.28, 0.08, 0.08), white));
    const wl = new THREE.Mesh(wingG, grey), wr = new THREE.Mesh(wingG, grey); wr.scale.z = -1; g.add(wl, wr);
    const P = LAKE[Math.floor(rnd() * LAKE.length)];
    scene.add(g); gulls.push({ g, wl, wr, cx: P[0] * 0.6, cz: P[1] * 0.6, r: 30 + rnd() * 60, h: 14 + rnd() * 18, a: rnd() * 6.28, sp: (0.12 + rnd() * 0.1) * (rnd() < 0.5 ? 1 : -1), ph: rnd() * 10 });
  }
}
function updateGulls(dt) {
  for (const G of gulls) {
    G.a += G.sp * dt; G.cx += Math.sin(simT * 0.03 + G.ph) * dt * 0.8;
    const x = G.cx + Math.cos(G.a) * G.r, z = G.cz + Math.sin(G.a) * G.r, y = G.h + Math.sin(simT * 0.4 + G.ph) * 2;
    G.g.position.set(x, y, z); G.g.rotation.set(Math.sign(G.sp) * 0.25, -G.a - Math.sign(G.sp) * Math.PI / 2, 0);
    const flap = (Math.sin(simT * 0.5 + G.ph) > 0.3) ? Math.sin(simT * 9 + G.ph) * 0.6 : 0.12; // flap for a while, then glide
    G.wl.rotation.x = -flap; G.wr.rotation.x = flap;
  }
}
