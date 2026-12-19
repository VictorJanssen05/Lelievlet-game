// @ts-check
// 4-DOF physics, fase 1: lelievlet dimensions and tuning values. SI units (m, kg, s, rad); positions in frame b.
// Every value is labelled: "officieel" = class/boat data, "schatting/tuning" = estimate, may be tuned.
// Pure: no THREE, CANNON or DOM. Comes after math.js in the manifest.

/**
 * @typedef {Object} CrewMember
 * @property {number} mass  kg
 * @property {number} x     m, frame b
 * @property {number} y     m, frame b (+ = SB)
 * @property {number} z     m, frame b (+ = down)
 */

const P4C = (() => {
  // ---- officieel
  const LOA = 5.60;                 // m
  const BEAM = 1.80;                // m
  const DEPTH_HULL = 0.92;          // m
  const MASS_HULL_RIGGED = 950;     // kg
  const DRAFT_BOARD_UP = 0.30;      // m
  const DRAFT_BOARD_DOWN = 0.80;    // m
  const AREA_MAIN = 8.15;           // m2
  const AREA_JIB = 4.00;            // m2
  const MAST_HEIGHT = 5.60;         // m
  const BOOM_LENGTH = 2.75;         // m
  const GAFF_LENGTH = 2.70;         // m
  const TILLER_LENGTH = 0.95;       // m
  const BOARD_LENGTH = 0.90;        // m
  const BOARD_CHORD = 0.45;         // m

  // ---- natuur & tuning
  const RHO_AIR = 1.225;            // kg/m3, natuur
  const RHO_WATER = 1000;           // kg/m3, natuur (zoet water)
  const G = 9.81;                   // m/s2, natuur
  const L_WL = 4.70;                // m, schatting/tuning
  const A_WP = 7.0;                 // m2 waterline area, schatting/tuning
  const V_HULL_MAX = 1.25 * Math.sqrt(L_WL); // m/s (~2.71), schatting/tuning

  // ---- aangrijpingspunten (frame b), schatting/tuning
  // Fase 6: x-posities en koorden uit het 3D-model (STL: mast x 0.895, giek 2.88 m, gaffel 2.84 m onder 54 graden,
  // zwaard x -0.10..0.85) en het zeilplan (assets-src/lelievlet-zeilplan.png) in plaats van de eerste schatting
  // (mast 1.05, koorden 2.40 / 1.65, fok 2.55 / 1.60, zwaard 0.15): daarmee lag het zeilpunt > 1 m voor het
  // lateraal punt en kon de boot aan de wind geen koers houden. Zie DECISIONS.md.
  const MAIN = {
    xTack: 0.895, yTack: 0,
    low: { area: 4.89, zB: -1.60, chord: 2.80 },   // onderstrook (giek 2.88 m)
    high: { area: 3.26, zB: -3.35, chord: 2.60 },  // bovenstrook / gaffel: een gaffelzeil is boven breed
  };
  const JIB = { xTack: 2.00, yTack: 0, zB: -1.65, chord: 1.15 }; // voorlijk op 1/3 hoogte (hals op 2.6 aan dek)
  const CENTERBOARD = { x: 0.39, y: 0, zTop: 0.28 };
  const RUDDER = { x: -2.65, y: 0, z: 0.33, area: 0.20, AR: 1.6 };

  // ---- scharnier-inertie, schatting/tuning
  const I_BOOM = 18;                // kg m2
  const M_BOOM_GAFF = 22;           // kg
  const L_BOOM_CG = 1.25;           // m
  const I_JIB_PIVOT = 3.5;          // kg m2

  // ---- Gentry-overlap, schatting/tuning
  const OVERLAP_FACTOR = 0.45;

  // ---- standaard bemanning: 3 scouts, 225 kg (schatting/tuning)
  /** @type {CrewMember[]} */
  const DEFAULT_CREW = [
    { mass: 75, x: -1.90, y: 0, z: -0.40 }, // roerganger
    { mass: 75, x: -0.60, y: 0, z: -0.40 },
    { mass: 75, x: 0.40, y: 0, z: -0.40 },
  ];

  /**
   * Added mass & inertia (schatting/tuning formulas from the plan).
   * @param {CrewMember[]} crew
   */
  function massProperties(crew = DEFAULT_CREW) {
    let mCrew = 0, ixxCrew = 0, izzCrew = 0;
    for (const c of crew) {
      mCrew += c.mass;
      ixxCrew += c.mass * (c.y * c.y + c.z * c.z);
      izzCrew += c.mass * (c.x * c.x + c.y * c.y);
    }
    const m_total = MASS_HULL_RIGGED + mCrew;
    const m11 = 0.08 * m_total, m22 = 0.85 * m_total;
    const I_xx = 650 + ixxCrew, I_44 = 0.25 * I_xx;
    const I_zz = 3100 + izzCrew, I_66 = 0.50 * I_zz;
    return { m_total, mCrew, m11, m22, I_xx, I_44, I_zz, I_66 };
  }

  return {
    LOA, BEAM, DEPTH_HULL, MASS_HULL_RIGGED, DRAFT_BOARD_UP, DRAFT_BOARD_DOWN, AREA_MAIN, AREA_JIB, MAST_HEIGHT,
    BOOM_LENGTH, GAFF_LENGTH, TILLER_LENGTH, BOARD_LENGTH, BOARD_CHORD,
    RHO_AIR, RHO_WATER, G, L_WL, A_WP, V_HULL_MAX,
    MAIN, JIB, CENTERBOARD, RUDDER,
    I_BOOM, M_BOOM_GAFF, L_BOOM_CG, I_JIB_PIVOT, OVERLAP_FACTOR,
    DEFAULT_CREW, massProperties,
  };
})();

if (typeof module !== 'undefined') module.exports = { P4C };
