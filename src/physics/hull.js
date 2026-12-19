// @ts-check
// 4-DOF physics, fase 3: underwater body. Longitudinal hull resistance, 7 hull strips + skeg, centreboard and
// rudder (with wake + flow straightening). Uses P4Foil.computeFoilForce for everything lateral.
// Pure: no THREE, CANNON or DOM.

/**
 * @typedef {Object} HullInput
 * @property {number} boardDepth     0 = centreboard up .. 1 = fully down
 * @property {number} tillerAngle    rad, + = tiller to SB
 * @property {number} hullRoughness  0 = clean .. 1 = foul
 */

const P4Hull = (() => {
  const { clamp, degToRad, interp } = P4M;
  const { RHO_WATER, V_HULL_MAX, DRAFT_BOARD_DOWN, DRAFT_BOARD_UP, BOARD_CHORD, CENTERBOARD, RUDDER } = P4C;
  const { computeFoilForce, boardCoeffs, rudderCoeffs } = P4Foil;
  const RAD = 180 / Math.PI;

  // ---- longitudinal resistance
  /** @param {number} u surge (m/s) @param {number} phi heel (rad) @param {number} hullRoughness 0..1 */
  function longitudinalForce(u, phi, hullRoughness) {
    const Cf = 0.0075 + 0.0055 * clamp(hullRoughness, 0, 1);
    const S_wet = 7.8 + 1.2 * Math.sin(Math.abs(phi));
    const R_fric = 0.5 * RHO_WATER * Cf * S_wet * u * Math.abs(u);
    const R_wave = Math.sign(u) * 260 * Math.pow(Math.min(Math.abs(u) / V_HULL_MAX, 2.0), 4.5);
    const R_heel = Math.sign(u) * 0.5 * RHO_WATER * 0.025 * S_wet * Math.sin(phi) ** 2 * u * Math.abs(u);
    return { Fx_hull: -(R_fric + R_wave + R_heel), R_fric, R_wave, R_heel, S_wet, Cf };
  }

  // ---- 7 hull strips + skeg: symmetric curve, CL_max 0.30 at 18 deg, CL(90) = 0, CD(90) = 1.15
  // CL: linear between the given points. CD: cross-flow only, 1.15 sin^2(alpha). The plan's CD(0) = 0.02 is left
  // out: skin friction of the whole hull is already in R_fric (S_wet), so it was counted twice (fase 6, DECISIONS.md).
  // A straight line 0 -> 1.15 would give CD 0.04 at 3 deg leeway: more drag than the whole hull.
  const HULL_CL = [[0, 0], [18, 0.30], [90, 0], [162, -0.30], [180, 0]]; // CL(180 - a) = -CL(a)
  /** @param {number} a abs alpha (rad) */
  const hullCoeffs = (a) => ({ cl: interp(HULL_CL, a * RAD), cd: 1.15 * Math.sin(a) ** 2 });
  const STRIP_X0 = -2.35, STRIP_DX = 0.67, STRIP_N = 7;
  /** strip centres from aft to bow; the aft 2 are the skeg (0.28 m2), the front 5 0.22 m2 */
  const STRIPS = Array.from({ length: STRIP_N }, (_, i) => ({ x: STRIP_X0 + STRIP_DX * (i + 0.5), area: i < 2 ? 0.28 : 0.22 }));

  /** @param {number} phi */
  function hullStripElements(phi) {
    const y_hull = 0.22 * Math.sin(phi); // asymmetric bilge offset
    return STRIPS.map((s) => ({ pivot_b: { x: s.x, y: y_hull, z: 0.18 }, delta: 0, cpDist: 0, area: s.area, rho: RHO_WATER, getCoeffs: hullCoeffs }));
  }

  // ---- centreboard
  /** @param {number} boardDepth 0..1 @param {number} phi */
  function centerboardElement(boardDepth, phi) {
    const d_sub = (DRAFT_BOARD_DOWN - DRAFT_BOARD_UP) * clamp(boardDepth, 0, 1); // = 0.50 * boardDepth
    const d_eff = d_sub * Math.max(0.25, Math.cos(phi));
    const A_CB = d_sub * BOARD_CHORD;
    const AR_eff = Math.max(0.15, (d_eff * d_eff) / Math.max(1e-4, A_CB));
    const z_CB_center = CENTERBOARD.zTop + 0.5 * d_sub;
    return {
      el: { pivot_b: { x: CENTERBOARD.x, y: CENTERBOARD.y, z: z_CB_center }, delta: 0, cpDist: 0, area: A_CB, rho: RHO_WATER, getCoeffs: boardCoeffs(AR_eff) },
      d_sub, d_eff, A_CB, AR_eff,
    };
  }

  // ---- rudder
  /** @param {number} tillerAngle rad */
  function rudderElement(tillerAngle) {
    const delta_R = clamp(-tillerAngle, -degToRad(35), degToRad(35));
    return { pivot_b: { x: RUDDER.x, y: RUDDER.y, z: RUDDER.z }, delta: delta_R, cpDist: 0, area: RUDDER.area, rho: RHO_WATER, getCoeffs: rudderCoeffs(RUDDER.AR) };
  }
  /** wake + flow straightening at the rudder @param {FoilState} st */
  const rudderPtVel = (st) => ({ x: 0.88 * st.u, y: 0.80 * (st.v + st.r * RUDDER.x) - st.p * RUDDER.z, z: 0 });

  /**
   * All underwater forces.
   * @param {FoilState} st
   * @param {HullInput} input
   */
  function computeHullForces(st, input) {
    const still = { x: 0, y: 0, z: 0 };
    const lon = longitudinalForce(st.u, st.phi, input.hullRoughness);
    const strips = hullStripElements(st.phi).map((el) => computeFoilForce(el, st, still));
    const board = centerboardElement(input.boardDepth, st.phi);
    const centerboard = computeFoilForce(board.el, st, still);
    const rudder = computeFoilForce(rudderElement(input.tillerAngle), st, still, rudderPtVel(st));
    return { lon, strips, centerboard, rudder, board };
  }

  return { STRIPS, hullCoeffs, longitudinalForce, hullStripElements, centerboardElement, rudderElement, rudderPtVel, computeHullForces };
})();

if (typeof module !== 'undefined') module.exports = { P4Hull };
