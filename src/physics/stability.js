// @ts-check
// 4-DOF physics, fase 3: transverse stability of the hard-chine hull (GZ(phi)), crew as point masses,
// roll damping and the lee-side freeboard (flooding). Pure: no THREE, CANNON or DOM.

const P4Stab = (() => {
  const { interp, bodyToLevel } = P4M;
  const { MASS_HULL_RIGGED, G, DRAFT_BOARD_UP, RHO_WATER, A_WP, DEPTH_HULL, BEAM } = P4C;
  const DEG = Math.PI / 180;

  /** |phi| (rad) -> GZ (m) */
  const GZ_TABLE = [[0, 0.000], [5, 0.075], [10, 0.155], [20, 0.295], [30, 0.365], [38, 0.340], [45, 0.250], [55, 0.090], [65, -0.080]]
    .map(([d, gz]) => [d * DEG, gz]);

  /**
   * Roll moments (Nm, + = heel to SB).
   * @param {number} phi  heel (rad)
   * @param {number} p    roll rate (rad/s)
   * @param {CrewMember[]} crew
   */
  function rollMoments(phi, p, crew) {
    const K_hull_gz = -MASS_HULL_RIGGED * G * (Math.sign(phi) * interp(GZ_TABLE, Math.abs(phi)));
    let K_crew = 0;
    for (const c of crew) K_crew += bodyToLevel(c, phi).y * (c.mass * G); // gravity points +z_0
    const K_damp = -220 * p - 180 * p * Math.abs(p);
    return { K_hull_gz, K_crew, K_damp, K: K_hull_gz + K_crew + K_damp };
  }

  /**
   * Freeboard on the lee side; <= 0 means water over the gunwale.
   * @param {number} phi  heel (rad)
   * @param {number} crewMass kg
   */
  function flooding(phi, crewMass) {
    const draft_static = DRAFT_BOARD_UP + crewMass / (RHO_WATER * A_WP);
    const freeboard_lee = DEPTH_HULL - draft_static - (BEAM / 2) * Math.sin(Math.abs(phi));
    return { draft_static, freeboard_lee, isFlooding: freeboard_lee <= 0 }; // ~39-41 deg with 3 scouts (225 kg)
  }

  return { GZ_TABLE, rollMoments, flooding };
})();

if (typeof module !== 'undefined') module.exports = { P4Stab };
