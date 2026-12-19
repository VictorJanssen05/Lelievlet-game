// @ts-check
// 4-DOF physics, fase 1: SNAME axis systems, rotations and small helpers. Pure: no THREE, CANNON or DOM.
// Everything lives in P4M because all game files share one scope after the build (there is already a global clamp).
//
// World (SNAME):            +X = north, +Y = east, +Z = down. Heading psi: 0 = north, +PI/2 = east.
//                           Canvas: screenX = centerX + Y * ppm, screenY = centerY - X * ppm.
//                           Wind is stored as the velocity it blows TOWARDS (wind from north -> windX = -windSpeed, windY = 0).
// Level boat frame (0):     origin amidships on the waterline (z = 0). +x bow, +y starboard (SB), +z down
//                           (underwater z > 0, mast z < 0).
// Heeled boat frame (b):    heel phi > 0 = SB down, roll rate p = dphi/dt, yaw rate r = dpsi/dt > 0 = bow to SB.

/** @typedef {{x: number, y: number}} Vec2 */
/** @typedef {{x: number, y: number, z: number}} Vec3 */

const P4M = (() => {
  /** @param {number} v @param {number} lo @param {number} hi */
  const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
  /** @param {number} d */
  const degToRad = (d) => (d * Math.PI) / 180;
  /** @param {number} r */
  const radToDeg = (r) => (r * 180) / Math.PI;
  /** Angle to [-PI, PI]. @param {number} a */
  const normalizeAngle = (a) => Math.atan2(Math.sin(a), Math.cos(a));

  /**
   * Linear interpolation in a table of [x, y] rows (x ascending); clamped at both ends.
   * @param {ReadonlyArray<ReadonlyArray<number>>} table
   * @param {number} x
   */
  function interp(table, x) {
    const n = table.length;
    if (x <= table[0][0]) return table[0][1];
    if (x >= table[n - 1][0]) return table[n - 1][1];
    let i = 0;
    while (x > table[i + 1][0]) i++;
    const [x0, y0] = table[i], [x1, y1] = table[i + 1];
    return y0 + ((y1 - y0) * (x - x0)) / (x1 - x0);
  }

  /**
   * Hermite smoothstep. Unlike GLSL it also works with edge0 > edge1 (then it falls from 1 to 0).
   * @param {number} edge0 @param {number} edge1 @param {number} x
   */
  function smoothstep(edge0, edge1, x) {
    const t = clamp((x - edge0) / (edge1 - edge0), 0, 1);
    return t * t * (3 - 2 * t);
  }

  // ---- World <-> level boat frame (0), horizontal vectors
  /** @param {number} vx_w @param {number} vy_w @param {number} psi @returns {Vec2} */
  function worldToLevel(vx_w, vy_w, psi) {
    const c = Math.cos(psi), s = Math.sin(psi);
    return { x: vx_w * c + vy_w * s, y: -vx_w * s + vy_w * c };
  }
  /** @param {number} vx_0 @param {number} vy_0 @param {number} psi @returns {Vec2} */
  function levelToWorld(vx_0, vy_0, psi) {
    const c = Math.cos(psi), s = Math.sin(psi);
    return { x: vx_0 * c - vy_0 * s, y: vx_0 * s + vy_0 * c };
  }

  // ---- Heeled frame (b) <-> level frame (0)
  /** Positions and forces. @param {Vec3} v_b @param {number} phi @returns {Vec3} */
  function bodyToLevel(v_b, phi) {
    const c = Math.cos(phi), s = Math.sin(phi);
    return { x: v_b.x, y: v_b.y * c - v_b.z * s, z: v_b.y * s + v_b.z * c };
  }
  /** Flow vectors. @param {Vec3} v_0 @param {number} phi @returns {Vec3} */
  function levelToBody(v_0, phi) {
    const c = Math.cos(phi), s = Math.sin(phi);
    return { x: v_0.x, y: v_0.y * c + v_0.z * s, z: -v_0.y * s + v_0.z * c };
  }

  return { clamp, degToRad, radToDeg, normalizeAngle, interp, smoothstep, worldToLevel, levelToWorld, bodyToLevel, levelToBody };
})();

if (typeof module !== 'undefined') module.exports = { P4M };
