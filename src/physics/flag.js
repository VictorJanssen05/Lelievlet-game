// @ts-check
// Feature flag for the 4-DOF boat physics (src/physics/). ON by default since 2026-12-19.
// The old cannon-es physics (src/core/physics.js) is still there as a fallback: ?phys=old in the URL.
// Pure: no DOM needed (in Node `location` does not exist and the flag stays on).

/** @type {boolean} */
const USE_NEW_PHYSICS = (() => {
  try { return new URLSearchParams(globalThis.location?.search ?? '').get('phys') !== 'old'; } catch (e) { return true; }
})();

if (typeof module !== 'undefined') module.exports = { USE_NEW_PHYSICS };
