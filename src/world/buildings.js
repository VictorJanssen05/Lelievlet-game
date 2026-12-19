// ===================== BUILDINGS =====================
function facadeTex(floors, cols, base, win) {
  const c = document.createElement('canvas'); c.width = c.height = 256; const g = c.getContext('2d');
  g.fillStyle = base; g.fillRect(0, 0, 256, 256);
  for (let i = 0; i < 1800; i++) { g.fillStyle = `rgba(0,0,0,${Math.random() * 0.06})`; g.fillRect(Math.random() * 256, Math.random() * 256, 6, 3); }
  const fh = 256 / floors, cw = 256 / cols;
  for (let f = 0; f < floors; f++) for (let k = 0; k < cols; k++) {
    g.fillStyle = '#f4f1ea'; g.fillRect(k * cw + cw * 0.2 - 3, f * fh + fh * 0.22 - 3, cw * 0.6 + 6, fh * 0.56 + 6);
    g.fillStyle = win; g.fillRect(k * cw + cw * 0.2, f * fh + fh * 0.22, cw * 0.6, fh * 0.56);
  }
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4;
  // glow map for the evening: about 60% of the windows lit, warm
  const e = document.createElement('canvas'); e.width = e.height = 256; const eg = e.getContext('2d'); eg.fillStyle = '#000'; eg.fillRect(0, 0, 256, 256);
  for (let f = 0; f < floors; f++) for (let k = 0; k < cols; k++) if (Math.random() < 0.6) { eg.fillStyle = `rgb(${200 + Math.random() * 55},${150 + Math.random() * 60},${70 + Math.random() * 50})`; eg.fillRect(k * cw + cw * 0.2, f * fh + fh * 0.22, cw * 0.6, fh * 0.56); }
  t.userData.glow = new THREE.CanvasTexture(e); t.userData.glow.colorSpace = THREE.SRGBColorSpace;
  return t;
}
function glowMat(tex) { const m = new THREE.MeshLambertMaterial({ map: tex, emissiveMap: tex.userData.glow, emissive: 0x000000 }); GLOW_MATS.push(m); return m; }
function prismGeo() { // unit gable roof: base 1x1 at y=0, ridge along x at y=1
  const v = [-0.5, 0, -0.5, 0.5, 0, -0.5, 0.5, 1, 0, -0.5, 1, 0, -0.5, 0, 0.5, 0.5, 0, 0.5];
  const idx = [0, 3, 1, 1, 3, 2, 4, 5, 2, 4, 2, 3, 0, 4, 3, 1, 2, 5];
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(v, 3)); g.setIndex(idx);
  return g.toNonIndexed();
}
{
  const box = new THREE.BoxGeometry(1, 1, 1).translate(0, 0.5, 0);
  const roofG = prismGeo(); roofG.computeVertexNormals();
  const villaMat = glowMat(facadeTex(2, 3, '#ffffff', '#2a3238'));
  const flatMat = glowMat(facadeTex(5, 6, '#ffffff', '#2c343a'));
  const roofMat = new THREE.MeshLambertMaterial({ side: THREE.DoubleSide });
  const towerMat = new THREE.MeshLambertMaterial({ map: facadeTex(14, 8, '#d0d6dc', '#56636e') });
  const villas = [], flats = [], towers = [];
  const wallCols = [[0.58, 0.27, 0.2], [0.92, 0.9, 0.85], [0.38, 0.22, 0.17], [0.75, 0.62, 0.48]].map((a) => srgb(...a));
  const roofCols = [[0.22, 0.18, 0.18], [0.48, 0.2, 0.14], [0.18, 0.2, 0.22]].map((a) => srgb(...a));
  // houses from the map: villas near the water (Kralingse Plaslaan), city blocks behind (Kralingen), Boszoom in the north-east
  const STEP = isMobile ? 30 : 24;
  for (let x = -1180; x < 1180; x += STEP) for (let z = -1180; z < 1180; z += STEP) {
    const jx = x + (rnd() - 0.5) * 8, jz = z + (rnd() - 0.5) * 8, s = landSDF(jx, jz);
    if (luAt(jx, jz) !== 3 || s < 25 || rnd() < 0.18) continue;
    if (Math.hypot(jx - START.sx, jz - START.sz) < 60) continue;
    const g = landGrad(jx, jz), rot = Math.atan2(-g[1], g[0]) + (rnd() < 0.5 ? 0 : Math.PI / 2);
    if (s < 230) villas.push({ x: jx, z: jz, rot, w: 10 + rnd() * 7, d: 9 + rnd() * 4, h: 6 + rnd() * 4, wall: wallCols[Math.floor(rnd() * 4)], roof: roofCols[Math.floor(rnd() * 3)] });
    else flats.push({ x: jx, z: jz, rot: Math.round(rot / 1.5708) * 1.5708, w: 16 + rnd() * 12, d: 11 + rnd() * 5, h: 10 + rnd() * 9, wall: srgb(...[[0.62, 0.36, 0.28], [0.80, 0.76, 0.68], [0.5, 0.48, 0.45], [0.55, 0.30, 0.24]][Math.floor(rnd() * 4)]) });
  }
  // Rotterdam skyline to the south-west
  for (let i = 0; i < 26; i++) {
    const brg = THREE.MathUtils.degToRad(222 + rnd() * 42), d = 2700 + rnd() * 1500;
    towers.push({ x: Math.sin(brg) * d, z: -Math.cos(brg) * d, rot: rnd() * 3, w: 22 + rnd() * 26, d: 22 + rnd() * 20, h: 50 + rnd() * rnd() * 160, wall: srgb(0.62 + rnd() * 0.15, 0.66 + rnd() * 0.14, 0.72 + rnd() * 0.12) });
  }
  const m = new THREE.Matrix4(), q = new THREE.Quaternion(), s = new THREE.Vector3(), p = new THREE.Vector3(), Y = new THREE.Vector3(0, 1, 0);
  function inst(list, mat, withRoof, flatRoofH) {
    const walls = new THREE.InstancedMesh(box, mat, list.length);
    const roofs = withRoof ? new THREE.InstancedMesh(roofG, roofMat, list.length) : null;
    list.forEach((b, i) => {
      if (!b.y) addSolidBox(b.x, b.z, b.rot, b.w, b.d);
      const y = b.y ?? (groundH(b.x, b.z, landSDF(b.x, b.z)) - 0.3);
      q.setFromAxisAngle(Y, b.rot);
      m.compose(p.set(b.x, y, b.z), q, s.set(b.w, b.h, b.d)); walls.setMatrixAt(i, m); walls.setColorAt(i, b.wall);
      if (roofs) { m.compose(p.set(b.x, y + b.h, b.z), q, s.set(b.w * 1.06, b.d * 0.55, b.d * 1.1)); roofs.setMatrixAt(i, m); roofs.setColorAt(i, b.roof); }
    });
    scene.add(walls); if (roofs) scene.add(roofs);
  }
  applyGlow();
  inst(villas, villaMat, true); inst(flats, flatMat, false); inst(towers.map((t) => ({ ...t, y: 0.5 })), towerMat, false);
  // Euromast-like observation tower
  const em = new THREE.Group(), conc = new THREE.MeshLambertMaterial({ color: srgb(0.8, 0.8, 0.78) });
  em.add(new THREE.Mesh(new THREE.CylinderGeometry(4.5, 4.5, 100, 12).translate(0, 50, 0), conc));
  em.add(new THREE.Mesh(new THREE.CylinderGeometry(15, 15, 6, 20).translate(0, 98, 0), conc));
  em.add(new THREE.Mesh(new THREE.CylinderGeometry(1.8, 2.2, 85, 10).translate(0, 142, 0), conc));
  const eb = THREE.MathUtils.degToRad(243); em.position.set(Math.sin(eb) * 4300, 0, -Math.cos(eb) * 4300); scene.add(em);
}
