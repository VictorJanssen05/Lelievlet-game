// ===================== QUALITY =====================
const isMobile = matchMedia('(pointer:coarse)').matches || Math.min(innerWidth, innerHeight) < 600;
if (matchMedia('(pointer:coarse)').matches) document.body.classList.add('touch');
let Q = isMobile
  ? { dpr: Math.min(devicePixelRatio, 1.5), refl: 0.3, trees: 2600, reeds: 1800, ground: 250, shadows: false, waterSeg: 170, aa: false }
  : { dpr: Math.min(devicePixelRatio, 2), refl: 0.5, trees: 6500, reeds: 4200, ground: 400, shadows: true, waterSeg: 300, aa: true };

const $ = (id) => document.getElementById(id);
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const lerp = (a, b, t) => a + (b - a) * t;
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
let seed = 1337; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const srgb = (r, g, b) => new THREE.Color().setRGB(r, g, b, THREE.SRGBColorSpace);
