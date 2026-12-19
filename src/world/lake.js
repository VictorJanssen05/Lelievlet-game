// ===================== LAKE GEOMETRY (Kralingse Plas, traced from the map) =====================
async function loadPlas() {
  try {
    const r = await fetch('plas.json'); if (!r.ok) throw new Error(r.status); const d = await r.json();
    const dec = (b64) => Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
    return { n: d.n, size: d.size, sdf: new Int16Array(dec(d.sdf).buffer), lu: dec(d.lu), poi: d.poi };
  } catch (e) { console.warn('plas.json not loaded', e); return null; }
}
const PLAS = await loadPlas();
const SDF_N = PLAS ? PLAS.n : 384, SDF_SIZE = 2400, SDF_CELL = SDF_SIZE / SDF_N, SDF_MIN = -1200 + SDF_CELL / 2;
const sdfGrid = new Float32Array(SDF_N * SDF_N);
if (PLAS) for (let i = 0; i < sdfGrid.length; i++) sdfGrid[i] = PLAS.sdf[i] / 10;
else for (let j = 0; j < SDF_N; j++) for (let i = 0; i < SDF_N; i++) { const x = SDF_MIN + i * SDF_CELL, z = SDF_MIN + j * SDF_CELL; sdfGrid[j * SDF_N + i] = Math.hypot(x / 560, z / 620) * 600 - 600; }
// land use from the map: 0 water 1 forest 2 grass 3 houses/streets 4 path 5 sand 6 sport
const LU = PLAS ? PLAS.lu : null;
function luAt(x, z) { if (!LU) return 1; const i = clamp(Math.round((x - SDF_MIN) / SDF_CELL), 0, SDF_N - 1), j = clamp(Math.round((z - SDF_MIN) / SDF_CELL), 0, SDF_N - 1); return LU[j * SDF_N + i]; }
const POI = PLAS ? PLAS.poi : { scout: [-450, -100], marina: [-450, 0], pannenkoek: [500, -300], mills: [[300, 650], [380, 670]] };
let LAKE = [];
for (let j = 1; j < SDF_N - 1; j++) for (let i = 1; i < SDF_N - 1; i++) { const v = sdfGrid[j * SDF_N + i]; if (v < 0 && v > -SDF_CELL) LAKE.push([SDF_MIN + i * SDF_CELL, SDF_MIN + j * SDF_CELL]); }
function landSDF(x, z) {
  const fx = (x - SDF_MIN) / SDF_CELL, fz = (z - SDF_MIN) / SDF_CELL;
  if (fx < 0 || fz < 0 || fx >= SDF_N - 1 || fz >= SDF_N - 1) return 600;
  const i = Math.floor(fx), j = Math.floor(fz), u = fx - i, v = fz - j, k = j * SDF_N + i;
  return lerp(lerp(sdfGrid[k], sdfGrid[k + 1], u), lerp(sdfGrid[k + SDF_N], sdfGrid[k + SDF_N + 1], u), v);
}
function landGrad(x, z) { const e = 2; const gx = landSDF(x + e, z) - landSDF(x - e, z), gz = landSDF(x, z + e) - landSDF(x, z - e); const l = Math.hypot(gx, gz) || 1; return [gx / l, gz / l]; }
const AMP_N = 128, AMP_CELL = SDF_SIZE / AMP_N, AMP_MIN = -1200 + AMP_CELL / 2;
const ampGrid = new Float32Array(AMP_N * AMP_N * 2), ampHalf = new Uint16Array(AMP_N * AMP_N * 2);
const ampTex = new THREE.DataTexture(ampHalf, AMP_N, AMP_N, THREE.RGFormat, THREE.HalfFloatType);
ampTex.magFilter = ampTex.minFilter = THREE.LinearFilter; ampTex.wrapS = ampTex.wrapT = THREE.ClampToEdgeWrapping;
function rebuildFetch() { // how far the wind has blown over open water (fetch) -> waves grow, trees shelter the windward shore
  const fx = Math.sin(windBaseFrom), fz = -Math.cos(windBaseFrom);
  for (let j = 0; j < AMP_N; j++) for (let i = 0; i < AMP_N; i++) {
    const x = AMP_MIN + i * AMP_CELL, z = AMP_MIN + j * AMP_CELL; let f = 0;
    if (landSDF(x, z) < 5) { while (f < 480 && landSDF(x + fx * f, z + fz * f) < 0) f += 12; } else f = 0;
    const k = (j * AMP_N + i) * 2, a = 0.22 + 0.78 * smooth(0, 380, f), sh = 0.42 + 0.58 * smooth(10, 170, f);
    ampGrid[k] = a; ampGrid[k + 1] = sh; ampHalf[k] = THREE.DataUtils.toHalfFloat(a); ampHalf[k + 1] = THREE.DataUtils.toHalfFloat(sh);
  }
  ampTex.needsUpdate = true;
}
function ampAt(x, z, c) {
  const fx = clamp((x - AMP_MIN) / AMP_CELL, 0, AMP_N - 1.001), fz = clamp((z - AMP_MIN) / AMP_CELL, 0, AMP_N - 1.001);
  const i = Math.floor(fx), j = Math.floor(fz), u = fx - i, v = fz - j, k = (j * AMP_N + i) * 2 + c;
  return lerp(lerp(ampGrid[k], ampGrid[k + 2], u), lerp(ampGrid[k + AMP_N * 2], ampGrid[k + AMP_N * 2 + 2], u), v);
}
ENV.ampScale = (x, z) => clamp(-landSDF(x, z) / 14, 0.15, 1) * ampAt(x, z, 0);
ENV.shelter = (x, z) => ampAt(x, z, 1);
let windBaseFrom = ENV.windFrom;

const sdfHalf = new Uint16Array(SDF_N * SDF_N);
for (let i = 0; i < sdfHalf.length; i++) sdfHalf[i] = THREE.DataUtils.toHalfFloat(clamp(sdfGrid[i], -200, 200));
const sdfTex = new THREE.DataTexture(sdfHalf, SDF_N, SDF_N, THREE.RedFormat, THREE.HalfFloatType);
sdfTex.magFilter = sdfTex.minFilter = THREE.LinearFilter; sdfTex.wrapS = sdfTex.wrapT = THREE.ClampToEdgeWrapping; sdfTex.needsUpdate = true;
const SDF_XF = new THREE.Vector4(SDF_MIN - SDF_CELL * 0.5, SDF_MIN - SDF_CELL * 0.5, SDF_N * SDF_CELL, 0);

function fbm2(x, z) { return 0.6 * vnoise(x, z) + 0.3 * vnoise(x * 2.1 + 7, z * 2.1 + 3) + 0.1 * vnoise(x * 4.3, z * 4.3); }
function groundH(x, z, s) {
  if (s < 0) return Math.max(-2.6, 0.12 + s * 0.11);
  return 0.12 + Math.min(s, 14) * 0.045 + (s > 14 ? (fbm2(x / 90, z / 90) - 0.5) * 1.1 * smooth(14, 60, s) : 0);
}
// zones
const isBeach = (x, z, s) => s < 60 && luAt(x, z) === 5;
const isCity = (x, z, s) => luAt(x, z) === 3 && s > 15;
const isVilla = (x, z, s) => isCity(x, z, s) && s < 220;
const forestDens = (x, z) => { const l = luAt(x, z); return l === 1 ? 0.75 + 0.25 * vnoise(x / 40, z / 40) : l === 2 ? 0.05 : l === 4 ? 0 : 0.04; };
