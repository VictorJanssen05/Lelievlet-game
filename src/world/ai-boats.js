// ===================== AI BOATS & SWANS =====================
const ai = [];
const safeEllipse = (cx, cz, rx, rz) => { for (let k = 0; k < 12; k++) { let ok = landSDF(cx, cz) < -40; for (let a = 0; a < 6.28 && ok; a += 0.2) ok = landSDF(cx + Math.cos(a) * rx, cz + Math.sin(a) * rz) < -35; if (ok) return [cx, cz, rx, rz]; rx *= 0.8; rz *= 0.8; } return [cx, cz, 30, 30]; };
for (const [cx0, cz0, rx0, rz0, sp] of [[0, -80, 260, 160, 0.010], [100, 150, 170, 110, -0.013], [-60, -250, 140, 170, 0.015], [180, -20, 110, 190, -0.011]]) {
  const [cx, cz, rx, rz] = safeEllipse(cx0, cz0, rx0, rz0);
  const b = buildLelievlet({ logo: false, crew: true, lowDetail: true, white: ai.length % 2 === 1 });
  scene.add(b.group); ai.push({ b, cx, cz, rx, rz, sp, th: rnd() * 6.28, side: 1, st: { boom: 0, jib: 0, rudder: 0, sailForce: 160, side: 1, flap: 0, fa: -1, fr: 0, heel: 0, board: 1 } });
  shapeSail(b.parts.main, 1, 0.18, 0, 0);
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
