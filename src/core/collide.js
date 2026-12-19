// ===================== COLLISIONS (other boats, jetties, swans) =====================
// The player's hull is three circles along the centreline; obstacles are segments with a half width.
// Overlap gives a spring force plus damping, like the shore in stepBoat, applied before world.step().
const HULL_CIRCLES = [1.6, 0, -1.6], HULL_R = 0.85, BOAT_HALF = 2.3, BOAT_R = 0.8;
const _cp = new CANNON.Vec3(), _cf = new CANNON.Vec3();
function pushFrom(body, ox, oz, cx, cz, ax, az, bx, bz, r) {
  // circle (offset ox,oz from the body centre, world position cx,cz) against segment a-b with half width r
  const dx = bx - ax, dz = bz - az, l2 = dx * dx + dz * dz || 1e-6;
  const t = clamp(((cx - ax) * dx + (cz - az) * dz) / l2, 0, 1);
  let nx = cx - (ax + dx * t), nz = cz - (az + dz * t); const d = Math.hypot(nx, nz), over = HULL_R + r - d;
  if (over <= 0) return false;
  if (d > 1e-4) { nx /= d; nz /= d; } else { nx = 1; nz = 0; }
  _cp.set(ox, 0, oz);
  const wy = body.angularVelocity.y, vn = (body.velocity.x + wy * oz) * nx + (body.velocity.z - wy * ox) * nz; // v + w x r, along n
  const F = 9000 * over - 1600 * Math.min(0, vn);
  _cf.set(nx * F, 0, nz * F); body.applyForce(_cf, _cp);
  return true;
}
function boatSeg(x, z, fx, fz) { return [x + fx * BOAT_HALF, z + fz * BOAT_HALF, x - fx * BOAT_HALF, z - fz * BOAT_HALF, BOAT_R]; }
function collideBoat(B) {
  const body = B.body, p = body.position, f = body.quaternion.vmult(new CANNON.Vec3(1, 0, 0)), fl = Math.hypot(f.x, f.z) || 1;
  const fx = f.x / fl, fz = f.z / fl;
  const obs = [];
  const near = (x, z) => (x - p.x) ** 2 + (z - p.z) ** 2 < 60 * 60;
  for (const A of ai) if (near(A.x, A.z)) obs.push(boatSeg(A.x, A.z, Math.sin(A.hd), -Math.cos(A.hd)));
  for (const P of peers.values()) if (P.pos && near(P.pos.x, P.pos.z)) { const q = new THREE.Vector3(1, 0, 0).applyQuaternion(P.quat); obs.push(boatSeg(P.pos.x, P.pos.z, q.x, q.z)); }
  for (const m of moored) if (near(m.position.x, m.position.z)) { const a = m.rotation.y; obs.push(boatSeg(m.position.x, m.position.z, Math.cos(a), -Math.sin(a))); }
  for (const s of PIERS) if (near((s[0] + s[2]) / 2, (s[1] + s[3]) / 2)) obs.push(s);
  let hit = false;
  for (const o of HULL_CIRCLES) {
    const ox = fx * o, oz = fz * o, cx = p.x + ox, cz = p.z + oz;
    for (const s of obs) hit = pushFrom(body, ox, oz, cx, cz, s[0], s[1], s[2], s[3], s[4]) || hit;
  }
  B.bumped = hit;
  // swans swim out of the way
  for (const s of swans) {
    const rx = s.x - p.x, rz = s.z - p.z, d = Math.hypot(rx, rz);
    if (d < 4 && d > 1e-3) { s.x += rx / d * (4 - d) * 0.1; s.z += rz / d * (4 - d) * 0.1; s.a = Math.atan2(rz, rx); }
  }
}
