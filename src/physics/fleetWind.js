// @ts-check
// 4-DOF physics, fase 9: fleet wind. Other boats disturb the wind around them (Arvel Gentry 1971, figure 17,
// calibrated at V_ref = 10 kn). Zones are fixed to the DISTURBING boat: a = metres ahead of it, b = metres to its
// leeward side (its lateral axis is mirrored with the tack it sails on), both in boat lengths L.
//   A  lee bow ("safe leeward position"), 0.2-1.2 L ahead and to leeward: faster and lifted wind
//   B  dirty air, behind the transom and to leeward, up to ~3.5 L:        slower and headed wind
//   C  ahead of the bow, up to ~2 L:                                       about the same speed, lifted
// angleShift > 0 = lift (for the boat that feels it, the wind comes from further aft), < 0 = header.
// Zones blend smoothly (10 deg at the angular edges, 0.3-0.5 L at the outer edge), so nothing jumps.
// Pure: no THREE, CANNON or DOM.

const P4Fleet = (() => {
  const { smoothstep, clamp, degToRad, normalizeAngle } = P4M;
  const L = 5.6;                    // m, boat length (LOA), used as the unit for the zones
  const RANGE = 4.2 * L;            // m, beyond this a boat disturbs nothing
  const EDGE = degToRad(10);        // angular blend at zone edges

  // zone values: near -> far (linear in distance), outside: fades to neutral (scale 1, shift 0)
  // Values from the plan (Gentry fig. 17). Which end is near/far: schatting/tuning (the plan only gives ranges).
  const ZONES = [
    { name: 'lijboeg', th0: degToRad(0), th1: degToRad(90), d0: 0.2, d1: 1.2, fade: 0.3, s: [1.25, 1.09], sh: [8.0, 2.4] },
    { name: 'voor de boeg', th0: degToRad(-35), th1: degToRad(0), d0: 0.0, d1: 2.0, fade: 0.5, s: [0.99, 1.05], sh: [6.4, 4.9] },
    { name: 'vuile wind', th0: degToRad(90), th1: degToRad(200), d0: 0.5, d1: 3.5, fade: 0.5, s: [0.72, 0.97], sh: [-12.2, -6.4] },
  ];

  /**
   * Wind disturbance at a world position from the other boats.
   * @param {{X: number, Y: number}} worldPos  SNAME world (m)
   * @param {{X: number, Y: number, psi: number}[]} otherBoats
   * @param {{x: number, y: number}} wind  true wind velocity (towards), SNAME world (m/s)
   * @returns {{speedScale: number, angleShiftRad: number, zone: string}}
   */
  function getDisturbedWindOffset(worldPos, otherBoats, wind) {
    let speedScale = 1, angleShift = 0, zone = '', strongest = 0;
    const windFromAngle = Math.atan2(-wind.y, -wind.x);       // direction the wind comes from (world)
    for (const o of otherBoats) {
      const dX = worldPos.X - o.X, dY = worldPos.Y - o.Y, dist = Math.hypot(dX, dY);
      if (dist > RANGE || dist < 1e-3) continue;
      const c = Math.cos(o.psi), s = Math.sin(o.psi);
      const ax = dX * c + dY * s, ay = -dX * s + dY * c;       // in the other boat's frame (x ahead, y starboard)
      const gammaO = normalizeAngle(windFromAngle - o.psi);    // wind FROM, seen from the other boat (+ = from SB)
      const lee = gammaO >= 0 ? -1 : 1;                        // its leeward side: port when the wind is from SB
      const a = ax / L, b = (ay * lee) / L, d = Math.hypot(a, b);
      const th = Math.atan2(b, a);                             // 0 = dead ahead, +90 deg = abeam to leeward, 180 = astern
      const thW = th < degToRad(-160) ? th + 2 * Math.PI : th; // keep the dirty-air sector (90..200 deg) continuous
      let wSum = 0, sAcc = 0, shAcc = 0;
      for (const z of ZONES) {
        const wAng = smoothstep(z.th0 - EDGE, z.th0 + EDGE, thW) * smoothstep(z.th1 + EDGE, z.th1 - EDGE, thW);
        const wRad = smoothstep(z.d1 + z.fade, z.d1, d);
        const w = wAng * wRad;
        if (w <= 1e-4) continue;
        const t = clamp((d - z.d0) / (z.d1 - z.d0), 0, 1);
        sAcc += w * (z.s[0] + (z.s[1] - z.s[0]) * t - 1);
        shAcc += w * (z.sh[0] + (z.sh[1] - z.sh[0]) * t);
        wSum += w;
        if (w > strongest) { strongest = w; zone = z.name; }
      }
      const n = Math.max(1, wSum);
      speedScale *= 1 + sAcc / n;
      angleShift += degToRad(shAcc / n);
    }
    return { speedScale: clamp(speedScale, 0.5, 1.4), angleShiftRad: clamp(angleShift, degToRad(-15), degToRad(15)), zone };
  }

  /**
   * The true wind this boat's sails feel: scaled, and turned by the lift/header for this boat's tack.
   * @param {number} windX @param {number} windY  true wind (towards), SNAME world (m/s)
   * @param {{X: number, Y: number, psi: number}} me
   * @param {{X: number, Y: number, psi: number}[]} otherBoats
   */
  function applyFleetWind(windX, windY, me, otherBoats) {
    const off = getDisturbedWindOffset(me, otherBoats, { x: windX, y: windY });
    if (off.speedScale === 1 && off.angleShiftRad === 0) return { x: windX, y: windY, ...off };
    const gamma = normalizeAngle(Math.atan2(-windY, -windX) - me.psi); // + = wind from my SB
    const th = (gamma >= 0 ? 1 : -1) * off.angleShiftRad;             // lift: the wind moves aft on my side
    const c = Math.cos(th) * off.speedScale, s = Math.sin(th) * off.speedScale;
    return { x: windX * c - windY * s, y: windX * s + windY * c, ...off };
  }

  return { L, RANGE, ZONES, getDisturbedWindOffset, applyFleetWind };
})();

if (typeof module !== 'undefined') module.exports = { P4Fleet };
