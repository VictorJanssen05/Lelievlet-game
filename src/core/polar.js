// ===================== POLAR LOOKUP =====================
// polarAt(twaDeg, windMs) -> best { v (m/s), aoa, jaoa (deg), sheet, jibSheet } for that course and wind, interpolated
// from POLAR (src/core/polar-data.js, made by tools/polar.mjs). Inside the no-go zone the speed drops to 0.
function polarAt(twaDeg, wind) {
  const T = POLAR.twa, W = POLAR.winds, twa = clamp(Math.abs(twaDeg), 0, 180), w = clamp(wind, W[0], W[W.length - 1]);
  let i = 0; while (i < T.length - 2 && T[i + 1] < twa) i++;
  let j = 0; while (j < W.length - 2 && W[j + 1] < w) j++;
  const u = clamp((twa - T[i]) / (T[i + 1] - T[i]), 0, 1), s = clamp((w - W[j]) / (W[j + 1] - W[j]), 0, 1);
  const get = (k) => lerp(lerp(POLAR[k][j][i], POLAR[k][j][i + 1], u), lerp(POLAR[k][j + 1][i], POLAR[k][j + 1][i + 1], u), s);
  const nogo = clamp((twa - 25) / (T[0] - 25), 0, 1);          // 25 deg: no speed at all; first table angle: full speed
  return { v: get('v') * nogo, aoa: get('aoa'), jaoa: get('jaoa'), sheet: get('sheet'), jibSheet: get('jibSheet') };
}
// best angles for upwind and downwind progress (velocity made good)
function polarBestVMG(wind) {
  let up = [0, 0], down = [0, 0];
  for (let a = 30; a <= 180; a += 1) { const v = polarAt(a, wind).v, vmg = v * Math.cos(a * Math.PI / 180); if (vmg > up[1]) up = [a, vmg]; if (-vmg > down[1]) down = [a, -vmg]; }
  return { up: up[0], down: down[0] };
}
function currentTWA() { // true wind angle of the player's boat, degrees 0..180
  const f = B.body.quaternion.vmult(new CANNON.Vec3(1, 0, 0)), hdg = Math.atan2(f.x, -f.z);
  return Math.abs(Math.atan2(Math.sin(ENV.windFrom - hdg), Math.cos(ENV.windFrom - hdg))) * 180 / Math.PI;
}
