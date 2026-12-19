// ===================== VEGETATION =====================
const swayUniform = { value: 0 };
function addSway(mat, amount) {
  mat.onBeforeCompile = (sh) => {
    sh.uniforms.uSwayT = swayUniform;
    sh.vertexShader = 'uniform float uSwayT;\n' + sh.vertexShader.replace('#include <begin_vertex>', `#include <begin_vertex>
      { vec4 ip = instanceMatrix[3]; float h = max(position.y + 1.0, 0.0);
        float sw = sin(uSwayT * 1.6 + ip.x * 0.11 + ip.z * 0.07) * 0.6 + sin(uSwayT * 3.1 + ip.x * 0.3) * 0.25;
        transformed.x += sw * ${amount.toFixed(3)} * h * h; transformed.z += sw * ${(amount * 0.6).toFixed(3)} * h * h; }`);
  };
}
{
  // crown: lumpy icosphere with darker underside
  const crownGeo = (() => {
    const pos = [], nor = [], col = [];
    const blobs = [[0, 0.1, 0, 0.75], [0.45, -0.15, 0.2, 0.55], [-0.4, -0.1, -0.25, 0.58], [0.1, -0.25, -0.5, 0.5], [-0.15, 0.45, 0.2, 0.5], [0.3, 0.3, -0.3, 0.45]];
    for (const [bx, by, bz, br] of blobs) {
      const g = new THREE.IcosahedronGeometry(1, 1), p = g.attributes.position;
      for (let i = 0; i < p.count; i++) {
        const x = p.getX(i), y = p.getY(i), z = p.getZ(i), k = br * (0.9 + 0.2 * vnoise(x * 3 + bx * 7, y * 3 + z * 2));
        const wx = bx + x * k, wy = by + y * k, wz = bz + z * k;
        pos.push(wx, wy, wz); nor.push(x, y + 0.25, z);
        const ao = 0.5 + 0.5 * clamp((wy + 0.9) / 1.6, 0, 1); col.push(ao, ao, ao);
      }
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
    g.setAttribute('normal', new THREE.Float32BufferAttribute(nor, 3));
    g.setAttribute('color', new THREE.Float32BufferAttribute(col, 3));
    g.normalizeNormals();
    return g;
  })();
  const trunkGeo = new THREE.CylinderGeometry(0.55, 1, 1, 6, 1, true).translate(0, 0.5, 0);
  const crownMat = new THREE.MeshLambertMaterial({ vertexColors: true }); addSway(crownMat, 0.012);
  const trunkMat = new THREE.MeshLambertMaterial({ color: srgb(0.28, 0.22, 0.17) });
  const crowns = new THREE.InstancedMesh(crownGeo, crownMat, Q.trees), trunks = new THREE.InstancedMesh(trunkGeo, trunkMat, Q.trees);
  const m = new THREE.Matrix4(), qq = new THREE.Quaternion(), sc = new THREE.Vector3(), ps = new THREE.Vector3(), col = new THREE.Color();
  let n = 0, tries = 0;
  while (n < Q.trees && tries++ < Q.trees * 40) {
    const x = (rnd() * 2 - 1) * 1150, z = (rnd() * 2 - 1) * 1150, s = landSDF(x, z);
    if (s < 6 || (s > 15 && s < 23)) continue;
    if (isBeach(x, z, s + 8) || (isCity(x, z, s) && rnd() > 0.12)) continue;
    let p;
    if (s < 15) p = 0.35;                       // willows along the water
    else if (s < 40) p = 0.85;                  // tree line around the lake
    else if (isVilla(x, z, s)) p = 0.5;
    else p = forestDens(x, z);
    if (rnd() > p) continue;
    const y = groundH(x, z, s);
    let r, h, type = rnd();
    if (s < 15 && type < 0.7) { r = 4 + rnd() * 2; h = 7 + rnd() * 3; col.copy(srgb(0.42, 0.52, 0.24)); sc.set(r, r * 0.7, r); }
    else if (type < 0.15) { r = 1.8 + rnd() * 0.6; h = 20 + rnd() * 8; col.copy(srgb(0.20, 0.32, 0.12)); sc.set(r, h * 0.33, r); }
    else { r = 3.4 + rnd() * 3; h = 11 + rnd() * 9; col.copy(srgb(0.18 + rnd() * 0.1, 0.30 + rnd() * 0.12, 0.10 + rnd() * 0.05)); sc.set(r, r * (0.8 + rnd() * 0.4), r); }
    qq.setFromAxisAngle(new THREE.Vector3(0, 1, 0), rnd() * 6.28);
    const cy = y + h - sc.y * 0.7;
    m.compose(ps.set(x, cy, z), qq, sc); crowns.setMatrixAt(n, m); crowns.setColorAt(n, col);
    m.compose(ps.set(x, y - 0.2, z), qq, sc.set(0.22 + r * 0.04, cy - y, 0.22 + r * 0.04)); trunks.setMatrixAt(n, m);
    addSolidCircle(x, z, 0.22 + r * 0.04);
    n++;
  }
  crowns.count = trunks.count = n;
  scene.add(crowns, trunks);

  // reeds (riet) along the shore
  const blades = [];
  for (let b = 0; b < 9; b++) {
    const a = rnd() * 6.28, r = rnd() * 0.5, h = 1.5 + rnd() * 0.9, lean = (rnd() - 0.5) * 0.4;
    const bx = Math.cos(a) * r, bz = Math.sin(a) * r, w = 0.035, ca = Math.cos(a + 1.57) * w, sa = Math.sin(a + 1.57) * w;
    blades.push(bx - ca, 0, bz - sa, bx + ca, 0, bz + sa, bx + lean, h, bz + lean * 0.5);
  }
  const reedGeo = new THREE.BufferGeometry();
  reedGeo.setAttribute('position', new THREE.Float32BufferAttribute(blades, 3));
  const rc = []; for (let i = 0; i < blades.length / 3; i++) { const top = i % 3 === 2; rc.push(...(top ? [0.75, 0.68, 0.42] : [0.28, 0.40, 0.16])); }
  reedGeo.setAttribute('color', new THREE.Float32BufferAttribute(rc.map((v) => Math.pow(v, 2.2)), 3));
  reedGeo.computeVertexNormals();
  const reedMat = new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide }); addSway(reedMat, 0.03);
  const reeds = new THREE.InstancedMesh(reedGeo, reedMat, Q.reeds);
  let rn = 0, rt = 0;
  while (rn < Q.reeds && rt++ < Q.reeds * 30) {
    const P = LAKE[Math.floor(rnd() * LAKE.length)];
    const x = P[0] + (rnd() - 0.5) * 18, z = P[1] + (rnd() - 0.5) * 18, s = landSDF(x, z);
    if (s < -4.5 || s > 4.5 || isBeach(x, z, s) || vnoise(x / 45, z / 45) < 0.32) continue;
    if (Math.hypot(x - START.x, z - START.z) < 70) continue;
    const k = 0.8 + rnd() * 0.5;
    m.compose(ps.set(x, groundH(x, z, s) - 0.1, z), qq.setFromAxisAngle(new THREE.Vector3(0, 1, 0), rnd() * 6.28), sc.set(k, k, k));
    reeds.setMatrixAt(rn++, m);
  }
  reeds.count = rn; scene.add(reeds);

  // water lilies (waterlelies) in sheltered shallow corners: pads with a notch, some with a white flower
  const padGeo = new THREE.CircleGeometry(0.32, 14, 0.25, Math.PI * 2 - 0.5).rotateX(-Math.PI / 2);
  const padMat = new THREE.MeshLambertMaterial({ color: srgb(0.20, 0.42, 0.16), side: THREE.DoubleSide });
  const flowerGeo = new THREE.ConeGeometry(0.11, 0.12, 8, 1, true).rotateX(Math.PI).translate(0, 0.08, 0);
  const flowerMat = new THREE.MeshLambertMaterial({ color: 0xf8f4ee, side: THREE.DoubleSide, emissive: 0x221f18 });
  const nPads = isMobile ? 500 : 1300, pads = new THREE.InstancedMesh(padGeo, padMat, nPads), flowers = new THREE.InstancedMesh(flowerGeo, flowerMat, Math.ceil(nPads * 0.12));
  let pn = 0, fn = 0, pt = 0;
  while (pn < nPads && pt++ < 4000) { // a cluster: 10-30 pads within a few metres around a calm, shallow spot
    const P = LAKE[Math.floor(rnd() * LAKE.length)];
    const cx = P[0] + (rnd() - 0.5) * 22, cz = P[1] + (rnd() - 0.5) * 22, s0 = landSDF(cx, cz);
    if (s0 > -4 || s0 < -14 || ampAt(cx, cz, 0) > 0.6 || Math.hypot(cx - START.x, cz - START.z) < 90) continue;
    const n = 10 + Math.floor(rnd() * 20), R = 2 + rnd() * 3;
    for (let i = 0; i < n && pn < nPads; i++) {
      const a = rnd() * 6.28, r = Math.sqrt(rnd()) * R, x = cx + Math.cos(a) * r, z = cz + Math.sin(a) * r, s = landSDF(x, z);
      if (s > -2 || s < -17) continue;
      const k = 0.6 + rnd() * 0.7;
      m.compose(ps.set(x, 0.035, z), qq.setFromAxisAngle(new THREE.Vector3(0, 1, 0), rnd() * 6.28), sc.set(k, 1, k));
      pads.setMatrixAt(pn++, m);
      if (fn < flowers.count && rnd() < 0.14) { m.compose(ps.set(x + 0.05, 0.035, z), qq, sc.set(1, 1, 1)); flowers.setMatrixAt(fn++, m); }
    }
  }
  pads.count = pn; flowers.count = fn; scene.add(pads, flowers);
}
