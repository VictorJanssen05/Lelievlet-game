// @ts-check
// 4-DOF lelievlet physics: surge, sway, yaw and roll from the sum of real forces and moments.
// Heave and pitch follow the water. Pure JavaScript: no THREE, no CANNON, no DOM; the world comes in through `env`.
// All names live inside Phys4, because every game file shares one scope after the build.
// Phase 0: skeleton only. stepBoat4() still hands over to the old stepBoat() until the model is built.

/**
 * @typedef {Object} Phys4Input
 * @property {number} rudder    -1..1, + = turn to starboard
 * @property {number} sheet     0 = mainsheet tight .. 1 = fully eased
 * @property {number} jibSheet  0 = jib sheet tight .. 1 = fully eased
 * @property {'normal'|'bak'|'los'} jibMode
 * @property {number} board     0 = centreboard up .. 1 = down
 */

/**
 * @typedef {Object} Phys4Env
 * @property {(x: number, z: number, t: number) => {x: number, z: number}} windVecAt  unit vector the air moves towards
 * @property {(x: number, z: number, t: number) => number} windSpeedAt  m/s, gusts included
 * @property {(x: number, z: number, t: number) => number} waterHeight  m
 * @property {((x: number, z: number) => number)=} landSDF  m, positive on land
 */

/**
 * @typedef {Object} Phys4State  world: x = east, z = south, y = up; angles in rad
 * @property {number} x
 * @property {number} z
 * @property {number} psi   heading (yaw)
 * @property {number} phi   heel (roll), + = to starboard
 * @property {number} u     surge speed, boat-local +x (m/s)
 * @property {number} v     sway speed, boat-local +z (m/s)
 * @property {number} r     yaw rate (rad/s)
 * @property {number} p     roll rate (rad/s)
 */

/**
 * @typedef {Object} StepOut  same shape as stepBoat() in src/core/physics.js
 * @property {number} apparent
 * @property {number} awa
 * @property {number} gust
 * @property {number} speed
 * @property {number} vx
 */

const Phys4 = (() => {
  /** @returns {Phys4State} */
  function createState() {
    return { x: 0, z: 0, psi: 0, phi: 0, u: 0, v: 0, r: 0, p: 0 };
  }

  return { createState };
})();

/**
 * Adapter for the game loop: same arguments and return value as stepBoat().
 * Phase 0: not built yet, so it uses the old physics (and says so once).
 * @param {any} B  boat object from createBoatBody()
 * @param {Phys4Input} input
 * @param {any} env
 * @param {number} dt  s
 * @returns {StepOut}
 */
function stepBoat4(B, input, env, dt) {
  if (!stepBoat4.warned) { stepBoat4.warned = true; console.warn('USE_NEW_PHYSICS: 4-DOF model not built yet, using the old physics'); }
  return stepBoat(B, input, env, dt);
}
stepBoat4.warned = false;

if (typeof module !== 'undefined') module.exports = { Phys4, stepBoat4 };
