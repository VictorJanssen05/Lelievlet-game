// ===================== WINDMILLS (De Ster & De Lelie) =====================
const mills = [];
function placeOnLand(x, z, minS) { for (let i = 0; i < 60 && landSDF(x, z) < minS; i++) { const g = landGrad(x, z); x += g[0] * 3; z += g[1] * 3; } return [x, z]; }
function latticeTex() {
  const c = document.createElement('canvas'); c.width = 64; c.height = 256; const g = c.getContext('2d');
  g.strokeStyle = '#e8e2d6'; g.lineWidth = 4;
  for (let y = 0; y <= 256; y += 21) { g.beginPath(); g.moveTo(0, y); g.lineTo(64, y); g.stroke(); }
  g.beginPath(); g.moveTo(2, 0); g.lineTo(2, 256); g.moveTo(62, 0); g.lineTo(62, 256); g.stroke();
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; return t;
}
{
  const body = new THREE.MeshLambertMaterial({ color: srgb(0.24, 0.26, 0.2) });
  const white = new THREE.MeshLambertMaterial({ color: srgb(0.9, 0.9, 0.86) });
  const base = new THREE.MeshLambertMaterial({ color: srgb(0.45, 0.22, 0.17) });
  const lat = new THREE.MeshLambertMaterial({ map: latticeTex(), transparent: true, alphaTest: 0.5, side: THREE.DoubleSide });
  for (const [mx, mz] of POI.mills) {
    const [x, z] = placeOnLand(mx, mz, 26);
    const g = new THREE.Group(), y = groundH(x, z, landSDF(x, z)); addSolidCircle(x, z, 5);
    g.add(new THREE.Mesh(new THREE.CylinderGeometry(4.6, 5, 6, 8).translate(0, 3, 0), base));
    g.add(new THREE.Mesh(new THREE.CylinderGeometry(2.6, 4.4, 13, 8).translate(0, 12.5, 0), body));
    g.add(new THREE.Mesh(new THREE.CylinderGeometry(7, 7, 0.4, 16).translate(0, 6.2, 0), white));
    const cap = new THREE.Mesh(new THREE.SphereGeometry(3, 12, 8, 0, Math.PI * 2, 0, Math.PI / 2).scale(1, 0.8, 1.2).translate(0, 19, 0), body);
    g.add(cap);
    const rotor = new THREE.Group(); rotor.position.set(0, 19.5, -3.6);
    for (let k = 0; k < 4; k++) {
      const arm = new THREE.Group(); arm.rotation.z = k * Math.PI / 2;
      arm.add(new THREE.Mesh(new THREE.BoxGeometry(0.35, 12, 0.35).translate(0, 6, 0), white));
      const sail = new THREE.Mesh(new THREE.PlaneGeometry(2.2, 10).translate(1.3, 6.8, 0), lat); arm.add(sail);
      rotor.add(arm);
    }
    g.add(rotor); g.position.set(x, y, z);
    scene.add(g); mills.push({ g, rotor });
  }
}
