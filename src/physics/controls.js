// @ts-check
// 4-DOF physics: the game's controls -> solver controls. One place, used by the game (src/core/boat4.js),
// the polar generator (tools/polar.mjs) and the tests, so they all sail the same boat.
//   rudder -1..1 (+ = turn to SB)  -> tiller = -rudder * 0.6 rad (full rudder ~34 deg)
//   sheet 0..1                     -> main may go out to 0.08 + 1.4 * sheet rad (max 1.45)
//   jibSheet 0..1                  -> jib may go out to 0.10 + 1.1 * jibSheet rad
//   jibMode 'normal' = free on its sheet, 'los' = let fly, 'bak' = held to windward (side fixed when it starts)
//   crew: moves to windward by itself as the boat heels (0.6 m/s, at most 0.6 m off the centreline)
// Pure: no THREE, CANNON or DOM.

const P4Ctl = (() => {
  const { clamp } = P4M;
  const { DEFAULT_CREW } = P4C;

  /** @returns {{crewY: number, bak: string|null}} */
  const createMemory = () => ({ crewY: 0, bak: null });

  /**
   * @param {{rudder: number, sheet: number, jibSheet?: number, jibMode?: string, board?: number}} input  rudder and board already smoothed by the caller
   * @param {{phi: number}} S  solver state
   * @param {{apparentAngle: number}|null|undefined} last  last diagnostics (wind side)
   * @param {number} dt
   * @param {{crewY: number, bak: string|null}} mem
   */
  function gameControls(input, S, last, dt, mem) {
    const mode = input.jibMode || 'normal';
    let jibMode = 'auto', jibSheetMax = 0.1 + (input.jibSheet ?? 0.4) * 1.1;
    if (mode === 'los') jibSheetMax = P4Sails.MAIN_MAX;
    if (mode === 'bak') { if (!mem.bak) mem.bak = last && last.apparentAngle < 0 ? 'backed_bb' : 'backed_sb'; jibMode = mem.bak; }
    else mem.bak = null;
    const windSide = last ? Math.sign(last.apparentAngle) || 1 : 1;     // + = wind from SB
    const lean = Math.max(0, -S.phi * windSide);
    const crewTarget = windSide * 0.6 * clamp(lean / 0.21, 0, 1);
    mem.crewY += clamp(crewTarget - mem.crewY, -0.6 * dt, 0.6 * dt);
    return {
      tillerAngle: -input.rudder * 0.6,
      mainSheetMax: Math.min(P4Sails.MAIN_MAX, 0.08 + input.sheet * 1.4),
      jibSheetMax, jibMode, boardDepth: input.board ?? 1,
      crew: DEFAULT_CREW.map((c) => ({ ...c, y: mem.crewY })),
    };
  }

  return { createMemory, gameControls };
})();

if (typeof module !== 'undefined') module.exports = { P4Ctl };
