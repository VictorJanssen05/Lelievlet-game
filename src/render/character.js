// ===================== CHARACTER: the sailor (on foot and in the boat) =====================
// Option A from PLAN-PERSONAGES.md: built from simple shapes and animated in code. Keep this interface when the
// figure is swapped for glTF models later (option B):
//   makeSailor(look) -> { group, look, setLook(look), pose(state) }
//   state = { mode: 'stand'|'wave'|'walk'|'run'|'jump'|'swim'|'sit'|'helm'|'hike', phase, speed, lean, t }
// The figure faces +x (like the boat), +z is its right side, feet at y = 0 when standing.
// HIP_H is the height of the hip joint: when sitting, place the group at seatY - HIP_H.
const HIP_H = 0.75;
const LOOK_SKIN = ['#f7d5bb', '#eab792', '#cd9064', '#94613f', '#5e3b27'];
const LOOK_HAIR = ['kort', 'lang', 'staart', 'krullen', 'knot', 'kaal', 'pony', 'stekels'];
const LOOK_HAIRCOL = ['#2a1c13', '#5b3a1f', '#9c6330', '#d8b26a', '#c0442c', '#e7e2d8'];
const LOOK_HAT = ['geen', 'pet', 'muts', 'zonnehoed', 'scoutshoed'];
const LOOK_COL = ['#c0392b', '#1f5fa8', '#2e8b57', '#f1c40f', '#e67e22', '#8e44ad', '#1d2b3a', '#ecf0f1', '#16a085', '#d35480'];
const DEFAULT_LOOK = { skin: 1, hair: 0, hairCol: 1, hat: 1, hatCol: 1, jacket: 0, pants: 6, vest: true, das: [3, 1], shorts: false };
function randomLook(r = Math.random) {
  const pick = (a) => Math.floor(r() * a.length);
  return { skin: pick(LOOK_SKIN), hair: pick(LOOK_HAIR), hairCol: pick(LOOK_HAIRCOL), hat: pick(LOOK_HAT), hatCol: pick(LOOK_COL),
    jacket: pick(LOOK_COL), pants: pick(LOOK_COL), vest: r() < 0.7, das: [pick(LOOK_COL), pick(LOOK_COL)], shorts: r() < 0.35 };
}
function lookToArr(l) { return [l.skin, l.hair, l.hairCol, l.hat, l.hatCol, l.jacket, l.pants, l.vest ? 1 : 0, l.das[0], l.das[1], l.shorts ? 1 : 0]; } // compact, for multiplayer
function arrToLook(a) { if (!Array.isArray(a)) return cleanLook(null); return cleanLook({ skin: a[0], hair: a[1], hairCol: a[2], hat: a[3], hatCol: a[4], jacket: a[5], pants: a[6], vest: a[7] === 1, das: [a[8], a[9]], shorts: a[10] === 1 }); }
function cleanLook(l) { // fill in missing or broken fields (e.g. an old saved look)
  const o = { ...DEFAULT_LOOK, ...(l || {}) }, ok = (v, a) => (Number.isInteger(v) && v >= 0 && v < a.length ? v : 0);
  o.skin = ok(o.skin, LOOK_SKIN); o.hair = ok(o.hair, LOOK_HAIR); o.hairCol = ok(o.hairCol, LOOK_HAIRCOL); o.hat = ok(o.hat, LOOK_HAT);
  o.hatCol = ok(o.hatCol, LOOK_COL); o.jacket = ok(o.jacket, LOOK_COL); o.pants = ok(o.pants, LOOK_COL); o.vest = !!o.vest; o.shorts = !!o.shorts;
  o.das = Array.isArray(o.das) ? [ok(o.das[0], LOOK_COL), ok(o.das[1], LOOK_COL)] : [...DEFAULT_LOOK.das];
  return o;
}

// shared geometries (one set for all sailors)
const SG = (() => {
  const cap = (r, l) => new THREE.CapsuleGeometry(r, l, 4, 10);
  return {
    thigh: cap(0.072, 0.24).translate(0, -0.17, 0), shin: cap(0.062, 0.24).translate(0, -0.17, 0),
    shoe: new THREE.BoxGeometry(0.17, 0.075, 0.105).translate(0.02, -0.365, 0), toe: new THREE.SphereGeometry(0.056, 12, 8).scale(1.1, 0.72, 0.95).translate(0.1, -0.375, 0),
    sole: new THREE.BoxGeometry(0.235, 0.026, 0.115).translate(0.04, -0.41, 0),
    pelvis: new THREE.SphereGeometry(0.15, 14, 10).scale(0.85, 0.6, 1.05),
    torso: cap(0.155, 0.24).translate(0, 0.25, 0), vest: cap(0.175, 0.17).translate(0, 0.27, 0),
    upper: cap(0.05, 0.19).translate(0, -0.13, 0), lower: cap(0.045, 0.17).translate(0, -0.12, 0),
    hand: new THREE.SphereGeometry(0.05, 12, 10).scale(0.85, 1.15, 0.75).translate(0, -0.255, 0), thumb: new THREE.SphereGeometry(0.022, 8, 6).scale(1, 1.5, 1).translate(0.03, -0.235, 0),
    zip: new THREE.BoxGeometry(0.012, 0.42, 0.016).translate(0.158, 0.25, 0), jcollar: new THREE.TorusGeometry(0.075, 0.03, 6, 16).rotateX(Math.PI / 2),
    belt: new THREE.TorusGeometry(0.135, 0.022, 6, 20).rotateX(Math.PI / 2).scale(0.92, 1, 1.08), buckle: new THREE.BoxGeometry(0.02, 0.045, 0.06),
    neck: new THREE.CylinderGeometry(0.05, 0.055, 0.08, 10).translate(0, 0.04, 0),
    head: new THREE.SphereGeometry(0.19, 22, 18).scale(1, 0.98, 0.96),
    eye: new THREE.SphereGeometry(0.03, 10, 8).scale(0.6, 1.15, 1), glint: new THREE.SphereGeometry(0.01, 6, 4),
    nose: new THREE.SphereGeometry(0.03, 10, 8), cheek: new THREE.CircleGeometry(0.032, 12).rotateY(Math.PI / 2),
    mouth: new THREE.TorusGeometry(0.038, 0.009, 5, 10, Math.PI).rotateY(Math.PI / 2).rotateX(Math.PI),
    brow: new THREE.BoxGeometry(0.012, 0.013, 0.05),
    ear: new THREE.SphereGeometry(0.045, 10, 8).scale(0.5, 1, 0.5),
    hairCap: new THREE.SphereGeometry(0.2, 22, 12, 0, Math.PI * 2, 0, 1.45),
    hairBack: cap(0.13, 0.2).scale(0.7, 1, 1.3), tail: cap(0.055, 0.22), curl: new THREE.SphereGeometry(0.07, 10, 8), bun: new THREE.SphereGeometry(0.085, 12, 10),
    capDome: new THREE.SphereGeometry(0.205, 22, 10, 0, Math.PI * 2, 0, 1.5), brim: new THREE.CylinderGeometry(0.16, 0.16, 0.018, 18, 1, false, 0, Math.PI),
    beanie: new THREE.SphereGeometry(0.205, 22, 12, 0, Math.PI * 2, 0, 1.62).scale(1, 1.18, 1), pom: new THREE.SphereGeometry(0.06, 10, 8),
    sunBrim: new THREE.CylinderGeometry(0.33, 0.33, 0.016, 26), fringe: new THREE.SphereGeometry(0.2, 18, 8, -1.1, 2.2, 0.45, 0.72),
    spike: new THREE.ConeGeometry(0.045, 0.12, 6), scoutCrown: new THREE.CylinderGeometry(0.13, 0.2, 0.17, 4, 1).rotateY(Math.PI / 4), scoutBrim: new THREE.CylinderGeometry(0.34, 0.34, 0.016, 26), scoutBand: new THREE.CylinderGeometry(0.205, 0.205, 0.035, 22, 1, true),
    dasBack: new THREE.ConeGeometry(0.15, 0.26, 3).rotateZ(Math.PI).scale(0.18, 1, 1), collar: new THREE.TorusGeometry(0.085, 0.024, 6, 16).rotateX(Math.PI / 2),
    woggle: new THREE.TorusGeometry(0.025, 0.012, 6, 10).rotateY(Math.PI / 2),
  };
})();

// small parts that are hidden when the sailor is further than ~24 m away
const SG_DETAIL = new Set([SG.eye, SG.glint, SG.cheek, SG.brow, SG.ear, SG.nose, SG.mouth, SG.thumb, SG.toe, SG.sole, SG.belt, SG.buckle, SG.zip, SG.jcollar, SG.woggle, SG.curl]);
const _sw = new THREE.Vector3();
function makeSailor(look0) {
  const group = new THREE.Group();
  const mat = (c, r = 0.75) => new THREE.MeshStandardMaterial({ color: c, roughness: r }); // hex = sRGB, three converts
  const M = { skin: mat('#fff'), hair: mat('#000', 0.9), hat: mat('#fff'), jacket: mat('#fff', 0.8), pants: mat('#fff', 0.85), vest: mat('#ff6a13', 0.6),
    shin: mat('#fff', 0.85), das1: mat('#fff'), das2: mat('#fff'), shoe: mat('#2b2622', 0.6), sole: mat('#f1efe8', 0.7), metal: new THREE.MeshStandardMaterial({ color: '#c9c3b5', roughness: 0.35, metalness: 0.7 }), eye: mat('#1a1410', 0.3), white: mat('#ffffff', 0.2), cheek: mat('#f09a8a', 0.9), mouth: mat('#7a3326', 0.8), strap: mat('#1d1d1d', 0.7) };
  M.cheek.transparent = true; M.cheek.opacity = 0.55;
  // layer 2: seen by the main camera and the sun's shadow camera, not by the water reflection (saves a lot of draw calls)
  const mesh = (g, m, parent, cast = true) => { const o = new THREE.Mesh(g, m); o.castShadow = cast && !SG_DETAIL.has(g); o.layers.set(2); parent.add(o); return o; };
  const grp = (parent, x = 0, y = 0, z = 0) => { const o = new THREE.Group(); o.position.set(x, y, z); parent.add(o); return o; };

  const body = grp(group);                         // whole figure: bob and lean (swimming)
  const hips = grp(body, 0, HIP_H, 0);              // hip joint
  mesh(SG.pelvis, M.pants, hips);
  const belt = mesh(SG.belt, M.strap, hips); belt.position.y = 0.045; mesh(SG.buckle, M.metal, hips).position.set(0.128, 0.045, 0);
  const legs = [-1, 1].map((sd) => {                // -1 = left (-z), +1 = right (+z)
    const thigh = grp(hips, 0, 0, sd * 0.085); mesh(SG.thigh, M.pants, thigh);
    const knee = grp(thigh, 0, -0.34, 0); mesh(SG.shin, M.shin, knee); mesh(SG.shoe, M.shoe, knee); mesh(SG.toe, M.shoe, knee); mesh(SG.sole, M.sole, knee);
    return { thigh, knee };
  });
  const chest = grp(hips, 0, 0.02, 0);              // torso pivots at the hips
  mesh(SG.torso, M.jacket, chest); mesh(SG.zip, M.strap, chest, false);
  mesh(SG.jcollar, M.jacket, chest).position.y = 0.5;
  const vest = new THREE.Group(); chest.add(vest);
  mesh(SG.vest, M.vest, vest);
  const strap = mesh(new THREE.BoxGeometry(0.36, 0.035, 0.37), M.strap, vest); strap.position.y = 0.2;
  const arms = [-1, 1].map((sd) => {
    const sh = grp(chest, 0, 0.42, sd * 0.215); mesh(SG.upper, M.jacket, sh);
    const el = grp(sh, 0, -0.26, 0); mesh(SG.lower, M.jacket, el); mesh(SG.hand, M.skin, el); const th = mesh(SG.thumb, M.skin, el); th.position.z = -sd * 0.012;
    return { sh, el };
  });
  const neck = grp(chest, 0, 0.5, 0); mesh(SG.neck, M.skin, neck);
  const head = grp(neck, 0, 0.2, 0); mesh(SG.head, M.skin, head);
  const eyes = [], blinkSeed = Math.random() * 10;
  for (const sd of [-1, 1]) {
    const e = mesh(SG.eye, M.eye, head, false); e.position.set(0.165, 0.025, sd * 0.07); eyes.push(e);
    const g = mesh(SG.glint, M.white, head, false); g.position.set(0.183, 0.04, sd * 0.07 - 0.008); eyes.push(g);
    const c = mesh(SG.cheek, M.cheek, head, false); c.position.set(0.165, -0.045, sd * 0.11); c.rotation.y = -sd * 0.55;
    const b = mesh(SG.brow, M.hair, head, false); b.position.set(0.17, 0.085, sd * 0.07); b.rotation.x = sd * 0.15;
    const ear = mesh(SG.ear, M.skin, head); ear.position.set(-0.01, 0, sd * 0.185);
  }
  mesh(SG.nose, M.skin, head, false).position.set(0.19, -0.01, 0);
  const mouth = mesh(SG.mouth, M.mouth, head, false); mouth.position.set(0.18, -0.07, 0);
  const mouthO = mesh(new THREE.SphereGeometry(0.026, 10, 8).scale(0.5, 1.2, 1), M.mouth, head, false); mouthO.position.set(0.178, -0.078, 0); mouthO.visible = false;
  // scouting neckerchief: collar + triangle on the back + woggle in front
  const das = grp(chest, 0, 0.47, 0);
  mesh(SG.collar, M.das1, das);
  const tri = mesh(SG.dasBack, M.das1, das); tri.position.set(-0.13, -0.11, 0); tri.rotation.z = -0.2;
  const edge = mesh(new THREE.ConeGeometry(0.155, 0.27, 3).rotateZ(Math.PI).scale(0.12, 1, 1), M.das2, das); edge.position.set(-0.137, -0.112, 0); edge.rotation.z = -0.2;
  const wog = mesh(SG.woggle, M.das2, das); wog.position.set(0.1, -0.06, 0);
  const hairG = grp(head), hatG = grp(head);

  function setLook(l0) {
    const l = cleanLook(l0); api.look = l;
    const set = (m, c) => m.color.set(c);
    set(M.skin, LOOK_SKIN[l.skin]); set(M.hair, LOOK_HAIRCOL[l.hairCol]); set(M.hat, LOOK_COL[l.hatCol]); set(M.jacket, LOOK_COL[l.jacket]);
    set(M.pants, LOOK_COL[l.pants]); set(M.shin, l.shorts ? LOOK_SKIN[l.skin] : LOOK_COL[l.pants]); set(M.das1, LOOK_COL[l.das[0]]); set(M.das2, LOOK_COL[l.das[1]]);
    vest.visible = l.vest; // the neckerchief sits on top of the life jacket when it is worn
    tri.position.x = l.vest ? -0.19 : -0.13; edge.position.x = tri.position.x - 0.007; das.children[0].scale.setScalar(l.vest ? 1.4 : 1);
    hairG.clear(); hatG.clear();
    const style = LOOK_HAIR[l.hair], hat = LOOK_HAT[l.hat];
    if (style !== 'kaal') { const c = mesh(SG.hairCap, M.hair, hairG); c.position.set(-0.012, 0.012, 0); c.rotation.z = 0.32; }
    if (style === 'lang') { const b = mesh(SG.hairBack, M.hair, hairG); b.position.set(-0.1, -0.14, 0); }
    api.tail = null;
    if (style === 'staart') { const t = mesh(SG.tail, M.hair, hairG); t.position.set(-0.24, -0.05, 0); t.rotation.z = -0.5; api.tail = t; }
    if (style === 'knot') { const b = mesh(SG.bun, M.hair, hairG); b.position.set(-0.1, 0.17, 0); }
    if (style === 'krullen') for (let i = 0; i < 11; i++) { const a = i / 11 * Math.PI * 2, b = mesh(SG.curl, M.hair, hairG); b.position.set(-0.03 + Math.cos(a) * 0.15 * (Math.cos(a) > 0.3 ? 0.6 : 1), 0.1 + (i % 2) * 0.05, Math.sin(a) * 0.16); }
    if (hat === 'pet') { mesh(SG.capDome, M.hat, hatG).position.y = 0.02; const br = mesh(SG.brim, M.hat, hatG); br.position.set(0.08, 0.05, 0); br.rotation.z = -0.12; }
    if (hat === 'muts') { mesh(SG.beanie, M.hat, hatG).position.y = 0.0; mesh(SG.pom, M.white, hatG).position.y = 0.25; }
    if (style === 'pony') { const f = mesh(SG.fringe, M.hair, hairG); f.rotation.y = Math.PI; f.position.set(0.004, 0.01, 0); } // band over the forehead (phi 0 = back, so turned to the front)
    if (style === 'stekels') for (let i = 0; i < 9; i++) { const a = (i / 9) * Math.PI * 2, s = mesh(SG.spike, M.hair, hairG); s.position.set(-0.02 + Math.cos(a) * 0.09, 0.19, Math.sin(a) * 0.09); s.rotation.set(Math.sin(a) * 0.5, 0, -Math.cos(a) * 0.5); }
    if (hat === 'scoutshoed') { mesh(SG.scoutBrim, M.hat, hatG).position.y = 0.075; const c = mesh(SG.scoutCrown, M.hat, hatG); c.position.y = 0.17; mesh(SG.scoutBand, M.strap, hatG).position.y = 0.1; }
    if (hat === 'zonnehoed') { mesh(SG.capDome, M.hat, hatG).position.y = 0.03; mesh(SG.sunBrim, M.hat, hatG).position.y = 0.06; }
    if (hat !== 'geen') hairG.children.forEach((o, i) => { if (i === 0) o.scale.set(0.97, 0.9, 0.97); });
  }

  // ---- pose: rotations around z = swing forward/back, around x = sideways (positive moves a limb to -z)
  function pose(st) {
    // level of detail: far away = no small parts, very far = not drawn at all
    const d2 = group.getWorldPosition(_sw).distanceToSquared(camera.position);
    body.visible = d2 < 170 * 170; if (!body.visible) return;
    const far = d2 > 24 * 24;
    if (far !== api.far) { api.far = far; group.traverse((o) => { if (o.isMesh && SG_DETAIL.has(o.geometry)) o.visible = !far; }); }
    const t = st.t || 0, ph = st.phase || 0, lean = st.lean || 0;
    const bl = (t + blinkSeed) % 4.3, blink = bl < 0.13 ? 0.12 : (bl > 2.1 && bl < 2.2 && blinkSeed > 5) ? 0.12 : 1; // blink, sometimes twice
    for (const e of eyes) e.scale.y = blink;
    if (api.tail) { const sw = st.mode === 'run' ? 0.35 : st.mode === 'walk' ? 0.18 : 0.04; api.tail.rotation.z = -0.5 + Math.abs(Math.sin(ph)) * sw * 0.8; api.tail.rotation.x = Math.sin(ph) * sw; }
    // face: 'happy' = big smile, 'oh' = round mouth and wide eyes, otherwise a friendly smile
    const mood = st.mood || (st.mode === 'wave' ? 'happy' : st.mode === 'swim' || st.mode === 'jump' ? 'oh' : '');
    mouth.visible = mood !== 'oh' && !far; mouthO.visible = mood === 'oh' && !far; mouth.scale.set(1, mood === 'happy' ? 1.7 : 1, mood === 'happy' ? 1.25 : 1);
    if (mood === 'oh' && blink === 1) for (const e of eyes) e.scale.y = 1.25;
    body.position.set(0, 0, 0); body.rotation.set(0, 0, 0); hips.position.y = HIP_H; hips.rotation.set(0, 0, 0);
    chest.rotation.set(0, 0, 0); neck.rotation.set(0, 0, 0); head.rotation.set(0, 0, 0); chest.scale.set(1, 1, 1);
    for (const g of [...legs.map((l) => l.thigh), ...legs.map((l) => l.knee), ...arms.map((a) => a.sh), ...arms.map((a) => a.el)]) g.rotation.set(0, 0, 0);
    const [L, R] = legs, [AL, AR] = arms;
    const armsDown = (out = 0.08) => { AL.sh.rotation.x = out; AR.sh.rotation.x = -out; AL.el.rotation.z = AR.el.rotation.z = 0.15; };
    switch (st.mode) {
      case 'walk': case 'run': {
        const run = st.mode === 'run', a = clamp((st.speed || 0) / (run ? 3.2 : 1.5), 0, 1.25) * (run ? 1.25 : 1);
        L.thigh.rotation.z = Math.sin(ph) * 0.55 * a; R.thigh.rotation.z = -Math.sin(ph) * 0.55 * a;
        L.knee.rotation.z = -a * (0.12 + 0.8 * Math.max(0, Math.cos(ph))); R.knee.rotation.z = -a * (0.12 + 0.8 * Math.max(0, -Math.cos(ph)));
        armsDown(0.1); AL.sh.rotation.z = -Math.sin(ph) * 0.5 * a; AR.sh.rotation.z = Math.sin(ph) * 0.5 * a;
        AL.el.rotation.z = AR.el.rotation.z = 0.25 + (run ? 0.9 : 0.2) * a;
        hips.position.y = HIP_H - 0.02 * a + Math.abs(Math.cos(ph)) * 0.035 * a; hips.rotation.y = Math.sin(ph) * 0.12 * a;
        chest.rotation.z = -0.06 * a - (run ? 0.12 : 0); chest.rotation.y = -Math.sin(ph) * 0.18 * a; head.rotation.z = 0.05 * a;
        break;
      }
      case 'jump':
        L.thigh.rotation.z = 0.7; R.thigh.rotation.z = 0.2; L.knee.rotation.z = -1.0; R.knee.rotation.z = -0.5;
        AL.sh.rotation.z = AR.sh.rotation.z = 2.4; AL.sh.rotation.x = 0.3; AR.sh.rotation.x = -0.3; break;
      case 'swim': {
        body.rotation.z = -1.25; head.rotation.z = 0.9; // place the group ~0.3 m below the water surface
        AL.sh.rotation.z = ph % (Math.PI * 2); AR.sh.rotation.z = (ph + Math.PI) % (Math.PI * 2); AL.el.rotation.z = AR.el.rotation.z = 0.3;
        L.thigh.rotation.z = Math.sin(ph * 2) * 0.25; R.thigh.rotation.z = -Math.sin(ph * 2) * 0.25; break;
      }
      case 'sit': case 'helm': case 'hike': {
        L.thigh.rotation.z = R.thigh.rotation.z = 1.45; L.knee.rotation.z = R.knee.rotation.z = -1.35;
        if (st.swing) { L.knee.rotation.z += Math.sin(t * 2.1) * 0.35; R.knee.rotation.z += Math.sin(t * 2.1 + 2.2) * 0.35; }
        L.thigh.rotation.x = 0.12; R.thigh.rotation.x = -0.12;
        chest.rotation.z = st.mode === 'sit' ? -0.05 : lean;   // + = leaning back (out over the side when hiking)
        neck.rotation.z = -lean * 0.6;                           // keep looking at the boat
        if (st.mode === 'helm') { AL.sh.rotation.z = 0.6; AL.el.rotation.z = 0.5; AR.sh.rotation.z = 1.1; AR.el.rotation.z = 0.9; AR.sh.rotation.x = 0.25; }
        else if (st.mode === 'hike') { AL.sh.rotation.z = AR.sh.rotation.z = 0.9; AL.el.rotation.z = AR.el.rotation.z = 0.7; AL.sh.rotation.x = 0.15; AR.sh.rotation.x = -0.15; }
        else armsDown(0.12);
        head.rotation.y = Math.sin(t * 0.4) * 0.25;
        break;
      }
      case 'duck': // crossing the boat during a tack or gybe: low, under the boom
        L.thigh.rotation.z = R.thigh.rotation.z = 1.9; L.knee.rotation.z = R.knee.rotation.z = -2.3; L.thigh.rotation.x = 0.15; R.thigh.rotation.x = -0.15;
        chest.rotation.z = -0.6; neck.rotation.z = 0.45; AL.sh.rotation.z = AR.sh.rotation.z = 0.9; AL.el.rotation.z = AR.el.rotation.z = 0.6; AL.sh.rotation.x = 0.2; AR.sh.rotation.x = -0.2;
        break;
      case 'wave': // hello: right arm up, forearm waving
        armsDown(0.1); AR.sh.rotation.x = -2.5; AR.el.rotation.x = Math.sin(t * 10) * 0.55; AR.el.rotation.z = 0.2; head.rotation.z = 0.08; head.rotation.x = 0.12;
        if (st.seated) { L.thigh.rotation.z = R.thigh.rotation.z = 1.45; L.knee.rotation.z = R.knee.rotation.z = -1.35; }
        break;
      case 'land': // touching down after a jump: knees give
        L.thigh.rotation.z = R.thigh.rotation.z = 0.7; L.knee.rotation.z = R.knee.rotation.z = -1.2; hips.position.y = HIP_H - 0.14; chest.rotation.z = -0.25; armsDown(0.3); break;
      default: // stand: breathing, looking around and shifting weight from one leg to the other
        hips.rotation.x = Math.sin(t * 0.45) * 0.04; L.knee.rotation.z = -Math.max(0, Math.sin(t * 0.45)) * 0.12; R.knee.rotation.z = -Math.max(0, -Math.sin(t * 0.45)) * 0.12;
        armsDown(0.1); chest.scale.y = 1 + Math.sin(t * 2.2) * 0.012; head.rotation.y = Math.sin(t * 0.35) * 0.35; head.rotation.z = Math.sin(t * 0.23) * 0.06;
    }
  }
  // reach: put hand i (0 = left, 1 = right) on a point in the world (two-bone IK); call after pose().
  // The group's matrices must be up to date (parent.updateMatrixWorld(true)).
  const _rv = new THREE.Vector3(), DOWN = new THREE.Vector3(0, -1, 0);
  function reach(i, world) {
    const A = arms[i]; chest.updateMatrixWorld(true);
    chest.worldToLocal(_rv.copy(world)).sub(A.sh.position);
    const L1 = 0.26, L2 = 0.255, d = clamp(_rv.length(), 0.1, L1 + L2 - 0.005);
    A.sh.quaternion.setFromUnitVectors(DOWN, _rv.normalize());
    const a = Math.acos(clamp((L1 * L1 + d * d - L2 * L2) / (2 * L1 * d), -1, 1)), e = Math.PI - Math.acos(clamp((L1 * L1 + L2 * L2 - d * d) / (2 * L1 * L2), -1, 1));
    A.sh.rotateZ(-a); A.el.rotation.set(0, 0, e);
  }
  const hand = (i, out) => arms[i].el.localToWorld(out.set(0, -0.255, 0)); // world position of hand i
  const api = { group, look: null, setLook, pose, reach, hand };
  setLook(look0);
  pose({ mode: 'stand', t: 0 });
  return api;
}
