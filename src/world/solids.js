// ===================== SOLIDS: what you cannot walk through =====================
// Circles (tree trunks, windmills) and boxes (houses, clubhouse) in a grid of 16 m cells, so a lookup only checks a
// few nearby objects. addSolidCircle / addSolidBox are called by the world files; pushOut() is used by walker.js.
const SOLID_CELL = 16, SOLID_GRID = new Map();
function solidKey(i, j) { return i * 100003 + j; }
function addSolidAt(o, x0, z0, x1, z1) {
  for (let i = Math.floor(x0 / SOLID_CELL); i <= Math.floor(x1 / SOLID_CELL); i++) for (let j = Math.floor(z0 / SOLID_CELL); j <= Math.floor(z1 / SOLID_CELL); j++) {
    const k = solidKey(i, j); let a = SOLID_GRID.get(k); if (!a) SOLID_GRID.set(k, (a = [])); a.push(o);
  }
}
function addSolidCircle(x, z, r) { addSolidAt({ c: 1, x, z, r }, x - r, z - r, x + r, z + r); }
function addSolidBox(x, z, rot, w, d) { // w along local x, d along local z, rotation like object3d.rotation.y
  const hw = w / 2, hd = d / 2, R = Math.hypot(hw, hd);
  addSolidAt({ c: 0, x, z, cs: Math.cos(rot), sn: Math.sin(rot), hw, hd }, x - R, z - R, x + R, z + R);
}
// move point (x, z) with radius r out of every solid it overlaps; returns [x, z]
function pushOut(x, z, r) {
  for (let pass = 0; pass < 2; pass++) {
    const list = SOLID_GRID.get(solidKey(Math.floor(x / SOLID_CELL), Math.floor(z / SOLID_CELL))); if (!list) break;
    for (const o of list) {
      if (o.c) { const dx = x - o.x, dz = z - o.z, d = Math.hypot(dx, dz), m = o.r + r; if (d < m && d > 1e-6) { x = o.x + dx / d * m; z = o.z + dz / d * m; } continue; }
      // box: into local space (rotation.y = rot maps local (lx, lz) to world (lx cos + lz sin, -lx sin + lz cos))
      const dx = x - o.x, dz = z - o.z, lx = dx * o.cs - dz * o.sn, lz = dx * o.sn + dz * o.cs;
      const cx = clamp(lx, -o.hw, o.hw), cz = clamp(lz, -o.hd, o.hd);
      let ex = lx - cx, ez = lz - cz, d = Math.hypot(ex, ez);
      if (d >= r) continue;
      let nx, nz;
      if (d > 1e-6) { nx = cx + ex / d * r; nz = cz + ez / d * r; }
      else { // inside: out through the nearest side
        const px = o.hw - Math.abs(lx), pz = o.hd - Math.abs(lz);
        if (px < pz) { nx = Math.sign(lx || 1) * (o.hw + r); nz = lz; } else { nx = lx; nz = Math.sign(lz || 1) * (o.hd + r); }
      }
      x = o.x + nx * o.cs + nz * o.sn; z = o.z - nx * o.sn + nz * o.cs;
    }
  }
  return [x, z];
}
