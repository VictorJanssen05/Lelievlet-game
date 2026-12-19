// @ts-check
// Feature flag for the new 4-DOF boat physics (src/physics/). Off by default: the game uses src/core/physics.js.
// Turn it on for testing with ?phys=4dof in the URL, or set USE_NEW_PHYSICS = true here.
// Pure: no DOM needed (in Node `location` does not exist and the flag stays off).

/** @type {boolean} */
const USE_NEW_PHYSICS = (() => {
  try { return new URLSearchParams(globalThis.location?.search ?? '').get('phys') === '4dof'; } catch (e) { return false; }
})();

if (typeof module !== 'undefined') module.exports = { USE_NEW_PHYSICS };
