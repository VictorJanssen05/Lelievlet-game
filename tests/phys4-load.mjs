// Loads src/physics/ (in manifest order) in Node WITHOUT THREE, CANNON or the DOM: proves the module is pure.
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

/** @param {(code: string) => string} [patch] optional source edit, for tuning experiments */
export function loadPhys4(patch = (c) => c) {
  const manifest = JSON.parse(readFileSync(new URL('../src/manifest.json', import.meta.url), 'utf8'));
  const code = manifest.filter((f) => f.startsWith('src/physics/'))
    .map((f) => readFileSync(new URL(`../${f}`, import.meta.url), 'utf8').replace(/^if \(typeof module !== 'undefined'\) module\.exports.*$/m, ''))
    .join('\n');
  return vm.runInNewContext(`${patch(code)}\n({ USE_NEW_PHYSICS, P4M, P4C, P4Foil, P4Hull, P4Stab, P4Sails, P4Fleet, P4Solver, P4Ctl });`, { Math, console });
}
