// @ts-check
// 4-DOF physics, fase 2: one foil function for mainsail, jib, centreboard, rudder and hull strips,
// valid over -180..+180 deg (so also going astern (deinzen) and a backed jib). Pure: no THREE, CANNON or DOM.
// Convention: delta = 0 points straight aft (-x_b), delta > 0 to SB (+y_b). Chord vector c_b = (-cos delta, +sin delta).

/**
 * @typedef {Object} FoilCoeffs
 * @property {number} cl   lift coefficient for |alpha| (sign is applied by computeFoilForce)
 * @property {number} cd   drag coefficient
 * @property {number=} xcp centre of pressure as fraction of the chord (sails only)
 */

/**
 * @typedef {Object} FoilElement
 * @property {Vec3} pivot_b                 hinge / reference point, frame b
 * @property {number} delta                 chord angle (rad)
 * @property {number} cpDist                distance pivot -> centre of pressure along the chord (m)
 * @property {number=} chord                m; with coefficients that give xcp, the final CP is xcp * chord
 * @property {number} area                  m2
 * @property {number} rho                   kg/m3
 * @property {(absAlpha: number) => FoilCoeffs} getCoeffs  absAlpha in rad, 0..PI
 * @property {number=} clScale
 * @property {number=} cdScale
 * @property {number=} flowAngleShiftRad    Gentry: turns the incoming flow (frame b, about z)
 * @property {number=} flowSpeedScale       Gentry: scales the incoming flow speed
 */

/**
 * @typedef {Object} FoilState
 * @property {number} u    surge (m/s)
 * @property {number} v    sway (m/s)
 * @property {number} p    roll rate (rad/s)
 * @property {number} r    yaw rate (rad/s)
 * @property {number} phi  heel (rad)
 */

/**
 * @typedef {Object} FoilResult
 * @property {Vec3} F_0          force, frame 0 (N)
 * @property {Vec3} r_0          point of application, frame 0 (m)
 * @property {number} K          roll moment (Nm, + = heel to SB)
 * @property {number} N          yaw moment (Nm, + = bow to SB)
 * @property {number} alpha      angle of attack (rad, -PI..PI)
 * @property {number} CL
 * @property {number} CD
 * @property {number} W          relative flow speed (m/s)
 * @property {number} q          dynamic pressure (Pa)
 * @property {number} hingeTorque  torque about the pivot that increases delta (Nm)
 * @property {Vec3} wRaw_b       relative flow before Gentry shift, frame b
 */

const P4Foil = (() => {
  const { bodyToLevel, levelToBody, interp } = P4M;
  const RAD = 180 / Math.PI;

  // ---- lookup tables (abs alpha in degrees, linear interpolation)
  // sails: [absAlpha, main CL, main CD, jib CL, jib CD, xCP/c]
  const SAIL_TABLE = [
    [0, 0.00, 0.06, 0.00, 0.05, 0.25],
    [5, 0.35, 0.05, 0.45, 0.05, 0.27],
    [10, 0.95, 0.08, 1.10, 0.07, 0.29],
    [14, 1.22, 0.12, 1.32, 0.11, 0.31],
    [18, 1.28, 0.21, 1.40, 0.18, 0.33],
    [24, 1.04, 0.39, 1.15, 0.35, 0.39],
    [30, 0.86, 0.56, 0.92, 0.52, 0.43],
    [45, 0.85, 0.88, 0.80, 0.85, 0.47],
    [60, 0.62, 1.08, 0.58, 1.02, 0.49],
    [90, 0.00, 1.25, 0.00, 1.20, 0.50],
    [120, -0.55, 1.05, -0.50, 0.98, 0.51],
    [135, -0.70, 0.90, -0.65, 0.85, 0.53],
    [160, -0.35, 0.38, -0.30, 0.35, 0.65],
    [180, 0.00, 0.08, 0.00, 0.07, 0.75],
  ];
  // symmetric blades: [absAlpha, board CL, board CD_0, rudder CL, rudder CD_0]; CL(PI - a) = -CL(a) for going astern
  const BLADE_TABLE = [
    [0, 0.00, 0.02, 0.00, 0.02],
    [4, 0.24, 0.03, 0.30, 0.03],
    [8, 0.48, 0.06, 0.58, 0.05],
    [12, 0.72, 0.11, 0.80, 0.09],
    [15, 0.82, 0.17, 0.90, 0.14],
    [18, 0.74, 0.26, 0.92, 0.20],
    [25, 0.58, 0.48, 0.72, 0.42],
    [35, 0.50, 0.76, 0.60, 0.72],
    [45, 0.46, 0.96, 0.52, 0.94],
    [60, 0.35, 1.14, 0.40, 1.12],
    [90, 0.00, 1.25, 0.00, 1.25],
    [120, -0.35, 1.14, -0.40, 1.12],
    [135, -0.46, 0.96, -0.52, 0.94],
    [155, -0.58, 0.48, -0.72, 0.42],
    [165, -0.82, 0.17, -0.90, 0.14],
    [172, -0.48, 0.06, -0.58, 0.05],
    [180, 0.00, 0.03, 0.00, 0.03],
  ];
  /** @param {number[][]} t @param {number} col */
  const column = (t, col) => t.map((row) => [row[0], row[col]]);
  const MAIN_CL = column(SAIL_TABLE, 1), MAIN_CD = column(SAIL_TABLE, 2);
  const JIB_CL = column(SAIL_TABLE, 3), JIB_CD = column(SAIL_TABLE, 4), SAIL_XCP = column(SAIL_TABLE, 5);
  const BOARD_CL = column(BLADE_TABLE, 1), BOARD_CD = column(BLADE_TABLE, 2);
  const RUDDER_CL = column(BLADE_TABLE, 3), RUDDER_CD = column(BLADE_TABLE, 4);

  /** @param {number} a abs alpha (rad) @returns {FoilCoeffs} */
  const mainCoeffs = (a) => ({ cl: interp(MAIN_CL, a * RAD), cd: interp(MAIN_CD, a * RAD), xcp: interp(SAIL_XCP, a * RAD) });
  /** @param {number} a abs alpha (rad) @returns {FoilCoeffs} */
  const jibCoeffs = (a) => ({ cl: interp(JIB_CL, a * RAD), cd: interp(JIB_CD, a * RAD), xcp: interp(SAIL_XCP, a * RAD) });

  // induced drag for centreboard and rudder: CD += CL^2 / (PI * 0.65 * AR_eff)
  /** @param {number} arEff @returns {(a: number) => FoilCoeffs} */
  const boardCoeffs = (arEff) => (a) => {
    const cl = interp(BOARD_CL, a * RAD);
    return { cl, cd: interp(BOARD_CD, a * RAD) + (cl * cl) / (Math.PI * 0.65 * arEff) };
  };
  /** @param {number} arEff @returns {(a: number) => FoilCoeffs} */
  const rudderCoeffs = (arEff) => (a) => {
    const cl = interp(RUDDER_CL, a * RAD);
    return { cl, cd: interp(RUDDER_CD, a * RAD) + (cl * cl) / (Math.PI * 0.65 * arEff) };
  };

  /** @param {Vec3} r_0 @returns {FoilResult} */
  const zeroResult = (r_0) => ({ F_0: { x: 0, y: 0, z: 0 }, r_0, K: 0, N: 0, alpha: 0, CL: 0, CD: 0, W: 0, q: 0, hingeTorque: 0, wRaw_b: { x: 0, y: 0, z: 0 } });

  /**
   * Force and moments of one foil element.
   * @param {FoilElement} el
   * @param {FoilState} state
   * @param {Vec3} mediumVel_0       velocity of the air or water, frame 0 (still water = 0)
   * @param {Vec3=} overridePtVel_0  point velocity to use instead of v + omega x r (rudder: wake + flow straightening)
   * @returns {FoilResult}
   */
  function computeFoilForce(el, state, mediumVel_0, overridePtVel_0) {
    // 1. point of application (CP) in frame b -> frame 0
    const cx_b = -Math.cos(el.delta), cy_b = Math.sin(el.delta);
    let r_b = { x: el.pivot_b.x + el.cpDist * cx_b, y: el.pivot_b.y + el.cpDist * cy_b, z: el.pivot_b.z };
    let r_0 = bodyToLevel(r_b, state.phi);

    // 2. local velocity of the point (v_0 + omega x r_0; -p*z_0 gives aerodynamic roll damping)
    const vPt_0 = overridePtVel_0 ?? {
      x: state.u - state.r * r_0.y,
      y: state.v + state.r * r_0.x - state.p * r_0.z,
      z: state.p * r_0.y,
    };

    // 3. relative flow -> frame b, plus optional Gentry shift / scale
    const wRaw_b = levelToBody({ x: mediumVel_0.x - vPt_0.x, y: mediumVel_0.y - vPt_0.y, z: mediumVel_0.z - vPt_0.z }, state.phi);
    const s = el.flowAngleShiftRad ?? 0, sc = el.flowSpeedScale ?? 1;
    const wx_b = (wRaw_b.x * Math.cos(s) - wRaw_b.y * Math.sin(s)) * sc;
    const wy_b = (wRaw_b.x * Math.sin(s) + wRaw_b.y * Math.cos(s)) * sc;
    const W2 = wx_b * wx_b + wy_b * wy_b;
    if (W2 < 1e-8 || el.area <= 0) return { ...zeroResult(r_0), wRaw_b };
    const W = Math.sqrt(W2), wHatX = wx_b / W, wHatY = wy_b / W;

    // 4. angle of attack alpha in [-PI, PI]
    const alpha = Math.atan2(cx_b * wHatY - cy_b * wHatX, cx_b * wHatX + cy_b * wHatY);
    const raw = el.getCoeffs(Math.abs(alpha));
    const CL = (alpha >= 0 ? 1 : -1) * raw.cl * (el.clScale ?? 1);
    const CD = Math.max(0, raw.cd) * (el.cdScale ?? 1);

    // sails: the centre of pressure moves along the chord with alpha (xCP/c column)
    let cpDist = el.cpDist;
    if (raw.xcp !== undefined && el.chord) {
      cpDist = raw.xcp * el.chord;
      r_b = { x: el.pivot_b.x + cpDist * cx_b, y: el.pivot_b.y + cpDist * cy_b, z: el.pivot_b.z };
      r_0 = bodyToLevel(r_b, state.phi);
    }

    // 5. force in frame b (drag along wHat, lift along n_perp = (-wHatY, +wHatX)) -> frame 0
    const q = 0.5 * el.rho * W2 * el.area;
    const Fx_b = q * (CD * wHatX + CL * -wHatY);
    const Fy_b = q * (CD * wHatY + CL * wHatX);
    const F_0 = bodyToLevel({ x: Fx_b, y: Fy_b, z: 0 }, state.phi);
    const K = r_0.y * F_0.z - r_0.z * F_0.y;
    const N = r_0.x * F_0.y - r_0.y * F_0.x;
    const hingeTorque = cpDist * (Fx_b * Math.sin(el.delta) + Fy_b * Math.cos(el.delta));
    return { F_0, r_0, K, N, alpha, CL, CD, W, q: 0.5 * el.rho * W2, hingeTorque, wRaw_b };
  }

  return { SAIL_TABLE, BLADE_TABLE, mainCoeffs, jibCoeffs, boardCoeffs, rudderCoeffs, computeFoilForce };
})();

if (typeof module !== 'undefined') module.exports = { P4Foil };
