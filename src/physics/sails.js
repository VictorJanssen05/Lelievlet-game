// @ts-check
// 4-DOF physics, fase 4: sails. Wind gradient, mainsail in two strips (boom strip + gaff strip with twist), jib,
// boom moment (gravity, damping, leech gybe torque), by-the-lee / gybe impulse, blanketing, jib modes and the
// 2-pass Gentry coupling (header + stall delay on the main, upwash + dumping velocity on the jib; NO venturi boost
// on the main). Pure: no THREE, CANNON or DOM. Hinge integration (semi-implicit Euler) lives in solver.js.

/** @typedef {'auto'|'hoisted_none'|'backed_bb'|'backed_sb'|'whisker_bb'|'whisker_sb'} JibMode */

/**
 * @typedef {Object} SailState
 * @property {number} deltaMain  boom angle (rad, + = SB)
 * @property {number} omegaMain  rad/s
 * @property {number} deltaJib   jib angle (rad, + = SB); only free in 'auto'
 * @property {number} omegaJib   rad/s
 */

const P4Sails = (() => {
  const { clamp, degToRad, radToDeg, smoothstep, bodyToLevel } = P4M;
  const { RHO_AIR, G, MAIN, JIB, AREA_JIB, M_BOOM_GAFF, L_BOOM_CG, I_BOOM, OVERLAP_FACTOR } = P4C;
  const { computeFoilForce, mainCoeffs, jibCoeffs } = P4Foil;

  const MAIN_MAX = 1.45;          // rad, boom fully out (from the twist formula), schatting/tuning
  const K_GYBE = 9;               // m2, leech gybe torque scale, schatting/tuning: from ~19 deg by the lee it beats the
                                  // outward aero hinge torque (~5.4 q_high c_high), so the boom comes over (fase 5)
  const K_GYBE_ROLL = 1.0;        // schatting/tuning
  const K_GYBE_YAW = 0.5;         // schatting/tuning
  const GYBE_OMEGA = 1.2;         // rad/s: a boom hitting the sheet faster than this gives a gybe impulse
  /** fixed jib angles per mode (rad); bb = port (-), sb = starboard (+) */
  const JIB_FIXED = { backed_bb: -degToRad(35), backed_sb: degToRad(35), whisker_bb: -degToRad(75), whisker_sb: degToRad(75) };

  /** @returns {SailState} */
  const createSailState = () => ({ deltaMain: 0, omegaMain: 0, deltaJib: 0, omegaJib: 0 });

  /** wind gradient: 1 at 10 m (reference height of the wind speed) @param {number} z_0 */
  const windFactor = (z_0) => Math.pow(Math.max(0.5, -z_0) / 10.0, 0.14);

  /** @param {Vec3} pivot_b @param {number} phi @param {Vec3} windRef_0 */
  function windAt(pivot_b, phi, windRef_0) {
    const f = windFactor(bodyToLevel(pivot_b, phi).z);
    return { x: windRef_0.x * f, y: windRef_0.y * f, z: 0 };
  }

  /** @param {number} alpha rad @returns {'luffing'|'ok'|'stalled'} */
  function telltale(alpha) {
    const a = Math.abs(radToDeg(alpha));
    return a < 6 ? 'luffing' : a <= 19 ? 'ok' : 'stalled'; // < 6: loef omhoog; 6-19: beide strak; > 19: lij wervelt
  }

  /** @param {SailState} ss @param {JibMode} mode */
  const jibDelta = (ss, mode) => (mode in JIB_FIXED ? JIB_FIXED[/** @type {keyof typeof JIB_FIXED} */ (mode)] : ss.deltaJib);

  /**
   * All sail forces for the current state.
   * @param {FoilState} st
   * @param {SailState} ss
   * @param {{ jibMode: JibMode }} input
   * @param {Vec3} windRef_0  true wind at 10 m, frame 0 (velocity it blows towards)
   */
  function computeSails(st, ss, input, windRef_0) {
    const mode = input.jibMode || 'auto';
    const deltaMain = ss.deltaMain, deltaJib = jibDelta(ss, mode);
    const boomSide = Math.sign(deltaMain) || 1;
    const twistRad = degToRad(6 + 14 * (Math.abs(deltaMain) / MAIN_MAX));

    const lowPivot = { x: MAIN.xTack, y: MAIN.yTack, z: MAIN.low.zB };
    const highPivot = { x: MAIN.xTack, y: MAIN.yTack, z: MAIN.high.zB };
    const jibPivot = { x: JIB.xTack, y: JIB.yTack, z: JIB.zB };
    /** @param {number} shift */
    const mainLowEl = (shift = 0) => ({ pivot_b: lowPivot, delta: deltaMain, cpDist: 0.25 * MAIN.low.chord, chord: MAIN.low.chord, area: MAIN.low.area, rho: RHO_AIR, getCoeffs: mainCoeffs, flowAngleShiftRad: shift });
    const mainHighEl = (shift = 0) => ({ pivot_b: highPivot, delta: deltaMain + boomSide * twistRad, cpDist: 0.25 * MAIN.high.chord, chord: MAIN.high.chord, area: MAIN.high.area, rho: RHO_AIR, getCoeffs: mainCoeffs, flowAngleShiftRad: shift });
    const jibEl = (shift = 0, scale = 1) => ({ pivot_b: jibPivot, delta: deltaJib, cpDist: 0.25 * JIB.chord, chord: JIB.chord, area: mode === 'hoisted_none' ? 0 : AREA_JIB, rho: RHO_AIR, getCoeffs: jibCoeffs, flowAngleShiftRad: shift, flowSpeedScale: scale });
    const wLow = windAt(lowPivot, st.phi, windRef_0), wHigh = windAt(highPivot, st.phi, windRef_0), wJib = windAt(jibPivot, st.phi, windRef_0);

    // pass 1: undisturbed
    const mainLow1 = computeFoilForce(mainLowEl(), st, wLow);
    const jib1 = computeFoilForce(jibEl(), st, wJib);
    const wRaw = mainLow1.wRaw_b;
    const gammaAW = Math.atan2(-wRaw.y, -wRaw.x); // apparent wind FROM, frame b: 0 = ahead, + = from SB
    const absGamma = Math.abs(gammaAW);

    // by the lee / gybe
    const byTheLee = Math.PI - absGamma;
    const isByTheLee = Math.abs(deltaMain) > degToRad(15) && gammaAW * boomSide > 0 && byTheLee < degToRad(50) && byTheLee > degToRad(8);
    const gybeThreshold = degToRad(12 + 6 * (1 - Math.abs(deltaMain) / MAIN_MAX));

    // Gentry coupling (only with a jib on the same side as the main)
    const sameSide = deltaMain * deltaJib > 0;
    const gentryActive = mode !== 'hoisted_none' && sameSide;
    let headerRad = 0, upwashRad = 0, dumpingFactor = 1, slotOn = 0, sheetingRatio = 1;
    const isMainStalled_1 = Math.abs(mainLow1.alpha) > degToRad(20);
    const blanketFactor = sameSide && absGamma > degToRad(125) ? 1 - 0.62 * smoothstep(degToRad(125), degToRad(165), absGamma) : 1;
    if (gentryActive) {
      slotOn = smoothstep(degToRad(115), degToRad(85), absGamma);
      // jib -> main (header, stall delay & backwinding)
      sheetingRatio = clamp((Math.abs(deltaMain) - Math.abs(deltaJib) + degToRad(15)) / degToRad(20), 0.5, 1.5);
      headerRad = degToRad(clamp(4.5 * Math.abs(jib1.CL) * OVERLAP_FACTOR * slotOn * sheetingRatio, 0, 8));
      // main -> jib (upwash & dumping velocity via the Kutta condition)
      upwashRad = degToRad(clamp(3.5 * Math.abs(mainLow1.CL) * OVERLAP_FACTOR * slotOn, 0, 6));
      dumpingFactor = 1.0 + 0.16 * Math.max(0, Math.abs(mainLow1.CL) / 1.25) * OVERLAP_FACTOR * slotOn * (isMainStalled_1 ? 0.35 : 1.0);
    }
    const sailSide = boomSide;

    // pass 2: with the interaction
    const mainLow = gentryActive ? computeFoilForce(mainLowEl(+sailSide * headerRad), st, wLow) : mainLow1;
    const mainHigh = computeFoilForce(mainHighEl(gentryActive ? +sailSide * 0.5 * headerRad : 0), st, wHigh);
    const jibScale = dumpingFactor * blanketFactor;
    const jib = gentryActive || jibScale !== 1 ? computeFoilForce(jibEl(gentryActive ? -sailSide * upwashRad : 0, jibScale), st, wJib) : jib1;

    // boom moment
    const tauGrav = M_BOOM_GAFF * G * L_BOOM_CG * Math.sin(st.phi) * Math.cos(deltaMain);
    const tauDamp = -18 * ss.omegaMain - 12 * ss.omegaMain * Math.abs(ss.omegaMain);
    const tauLeechGybe = isByTheLee && byTheLee > gybeThreshold
      ? -boomSide * K_GYBE * mainHigh.q * MAIN.high.chord * Math.min(1, (byTheLee - gybeThreshold) / degToRad(10)) : 0;
    const tauMain = mainLow.hingeTorque + mainHigh.hingeTorque + tauGrav + tauDamp + tauLeechGybe;
    // jib moment (free only in 'auto'); hinge damping schatting/tuning
    const tauJib = mode === 'auto' ? jib.hingeTorque - 1.5 * ss.omegaJib - 1.0 * ss.omegaJib * Math.abs(ss.omegaJib) : 0;

    return {
      mainLow, mainHigh, jib, mainLow1, jib1, deltaJib, twistRad,
      gammaAW, byTheLee, isByTheLee, gybeThreshold, gentryActive, slotOn, sheetingRatio, isMainStalled_1,
      headerDeg: radToDeg(headerRad), upwashDeg: radToDeg(upwashRad), dumpingFactor, blanketFactor,
      tauGrav, tauDamp, tauLeechGybe, tauMain, tauJib,
      telltales: { mainLow: telltale(mainLow.alpha), mainHigh: telltale(mainHigh.alpha), jib: mode === 'hoisted_none' ? 'none' : telltale(jib.alpha) },
    };
  }

  /**
   * Boom hits the main sheet: roll/yaw impulse when it comes in fast (klapgijp).
   * @param {number} omegaMain rad/s at impact @param {number} sign side of the boom (+1 SB, -1 port)
   * @param {number} J_x @param {number} J_z
   */
  function gybeImpact(omegaMain, sign, J_x, J_z) {
    if (Math.abs(omegaMain) <= GYBE_OMEGA) return { gybeEvent: false, dp: 0, dr: 0 };
    const J_impact = I_BOOM * Math.abs(omegaMain);
    return { gybeEvent: true, dp: sign * K_GYBE_ROLL * J_impact / J_x, dr: -sign * K_GYBE_YAW * J_impact / J_z };
  }

  return { MAIN_MAX, JIB_FIXED, createSailState, windFactor, telltale, computeSails, gybeImpact };
})();

if (typeof module !== 'undefined') module.exports = { P4Sails };
