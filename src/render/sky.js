// ===================== SKY =====================
const NOISE_GLSL = `
float hsh(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vns(vec2 p){ vec2 i = floor(p), f = fract(p); vec2 u = f*f*(3.0-2.0*f);
  float a = hsh(i), b = hsh(i+vec2(1.0,0.0)), c = hsh(i+vec2(0.0,1.0)), d = hsh(i+vec2(1.0,1.0));
  return a + (b-a)*u.x + (c-a)*u.y + (a-b-c+d)*u.x*u.y; }
`;
const skyMat = new THREE.ShaderMaterial({
  side: THREE.BackSide, depthWrite: false, fog: false,
  uniforms: { uSun: { value: sunDir }, uTime: { value: 0 }, uWind: { value: new THREE.Vector2(1, 0) }, uFog: { value: FOG },
    uZen: { value: new THREE.Vector3(0.11, 0.27, 0.62) }, uHor: { value: new THREE.Vector3(0.62, 0.74, 0.86) }, uGlow: { value: new THREE.Vector3(1.0, 0.82, 0.55) },
    uCloudD: { value: new THREE.Vector3(0.50, 0.55, 0.64) }, uCloudL: { value: new THREE.Vector3(1.05, 1.0, 0.95) }, uCov: { value: 0 } },
  vertexShader: `varying vec3 vDir; void main(){ vDir = position; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }`,
  fragmentShader: `
  uniform vec3 uSun; uniform float uTime; uniform vec2 uWind; uniform vec3 uFog; uniform vec3 uZen, uHor, uGlow, uCloudD, uCloudL; uniform float uCov; varying vec3 vDir;
  ${NOISE_GLSL}
  float fbm(vec2 p){ float a = 0.5, s = 0.0; for (int i = 0; i < 5; i++){ s += a * vns(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; } return s; }
  void main(){
    vec3 d = normalize(vDir); float y = d.y;
    vec3 zen = uZen, hor = uHor;
    vec3 col = mix(zen, hor, pow(1.0 - max(y, 0.0), 3.5));
    float sd = max(dot(d, uSun), 0.0);
    col += uGlow * (pow(sd, 6.0) * 0.28 + pow(sd, 90.0) * 0.8) * (1.0 - uCov * 0.8);
    if (y > 0.0) {
      vec2 uv = d.xz / (y + 0.10) * 1.1 + uWind * uTime * 0.0025;
      float c = fbm(uv), c2 = fbm(uv * 0.37 + 3.1);
      float cov = smoothstep(0.52 - uCov * 0.5, 0.82 - uCov * 0.35, c * 0.72 + c2 * 0.5);
      float lit = clamp(0.55 + (c - fbm(uv + uSun.xz * 0.22)) * 3.5, 0.0, 1.0);
      vec3 cc = mix(uCloudD, uCloudL, lit) + uGlow * pow(sd, 10.0) * 0.5;
      col = mix(col, cc, cov * smoothstep(0.0, 0.2, y));
    } else col = mix(hor, vec3(0.30, 0.36, 0.33), clamp(-y * 5.0, 0.0, 1.0));
    col += vec3(1.0, 0.94, 0.82) * smoothstep(0.99955, 0.99975, sd) * 14.0 * (1.0 - uCov);
    gl_FragColor = vec4(col, 1.0);
    #include <tonemapping_fragment>
    #include <colorspace_fragment>
    gl_FragColor.rgb = mix(gl_FragColor.rgb, uFog, pow(1.0 - abs(y), 14.0) * 0.75);
  }`,
});
const sky = new THREE.Mesh(new THREE.SphereGeometry(7000, 40, 20), skyMat);
sky.frustumCulled = false; sky.renderOrder = -10;
scene.add(sky);
// time of day: sun position and colour, sky, clouds, light and haze (key T, or in the help). Saved: localStorage lv_tijd.
const TIMES = {
  ochtend: { az: 115, el: 12, sun: [1, 0.85, 0.66], light: 0xffe2c0, li: 2.2, hs: 0xbcd2f0, hg: 0x4a5638, hi: 1.0, fog: [0.80, 0.81, 0.84], zen: [0.17, 0.34, 0.62], hor: [0.82, 0.80, 0.80], glow: [1, 0.78, 0.5], cd: [0.56, 0.57, 0.64], cl: [1.06, 0.96, 0.88], exp: 1.05 },
  middag: { az: 212, el: 27, sun: [1, 0.9, 0.75], light: 0xfff0dc, li: 2.7, hs: 0xc4dcff, hg: 0x4c5a38, hi: 1.15, fog: [0.70, 0.77, 0.83], zen: [0.11, 0.27, 0.62], hor: [0.62, 0.74, 0.86], glow: [1, 0.82, 0.55], cd: [0.50, 0.55, 0.64], cl: [1.05, 1.0, 0.95], exp: 1.05 },
  avond: { az: 252, el: 5, sun: [1, 0.55, 0.3], light: 0xff9c5a, li: 1.9, hs: 0x9ca8cc, hg: 0x3c3a30, hi: 0.8, fog: [0.86, 0.67, 0.54], zen: [0.15, 0.21, 0.43], hor: [0.98, 0.63, 0.40], glow: [1, 0.52, 0.24], cd: [0.46, 0.39, 0.44], cl: [1.12, 0.76, 0.56], exp: 1.0 },
};
let timeOfDay = 'middag', weather = 'zonnig';
// weather on top of the time of day: more and greyer clouds, softer light, more haze; rain adds falling drops (loop.js)
const WEATHER = { zonnig: { cov: 0, sun: 1, hemi: 1, fog: 1, grey: 0 }, bewolkt: { cov: 0.7, sun: 0.35, hemi: 1.15, fog: 1.8, grey: 0.45 }, regen: { cov: 1, sun: 0.15, hemi: 1.0, fog: 3.2, grey: 0.7 } };
function setTimeOfDay(name) {
  const T = TIMES[name]; if (!T) return; timeOfDay = name;
  const az = THREE.MathUtils.degToRad(T.az), el = THREE.MathUtils.degToRad(T.el);
  sunDir.set(Math.sin(az) * Math.cos(el), Math.sin(el), -Math.cos(az) * Math.cos(el));
  SUN_COL.setRGB(...T.sun); sun.color.set(T.light); sun.intensity = T.li;
  hemi.color.set(T.hs); hemi.groundColor.set(T.hg); hemi.intensity = T.hi;
  FOG.setRGB(...T.fog, THREE.SRGBColorSpace); scene.fog.color.copy(FOG);
  const u = skyMat.uniforms; u.uZen.value.set(...T.zen); u.uHor.value.set(...T.hor); u.uGlow.value.set(...T.glow); u.uCloudD.value.set(...T.cd); u.uCloudL.value.set(...T.cl);
  renderer.toneMappingExposure = T.exp;
  const W = WEATHER[weather], gr = (v) => v.map((c) => c + (0.55 - c) * W.grey);
  sun.intensity = T.li * W.sun; hemi.intensity = T.hi * W.hemi; u.uCov.value = W.cov;
  u.uCloudD.value.set(...gr(T.cd).map((c) => c * (1 - W.grey * 0.35))); u.uCloudL.value.set(...gr(T.cl)); u.uZen.value.set(...gr(T.zen)); u.uHor.value.set(...gr(T.hor));
  FOG.setRGB(...gr(T.fog), THREE.SRGBColorSpace); scene.fog.color.copy(FOG); scene.fog.density = 0.0003 * W.fog;
  applyGlow();
  try { localStorage.setItem('lv_tijd', name); } catch (e) {}
}
function applyGlow() { // evening: windows and lamps light up
  const f = timeOfDay === 'avond' ? 1 : 0;
  for (const m of GLOW_MATS) { if (m.isSpriteMaterial || m.userData.halo) m.opacity = 0.85 * f; else if (m.userData.sign) m.emissive.setRGB(0.45 * f, 0.42 * f, 0.36 * f); else m.emissive.setRGB(1.0 * f, 0.74 * f, 0.42 * f); }
}
function setWeather(name) { if (!WEATHER[name]) return; weather = name; try { localStorage.setItem('lv_weer', name); } catch (e) {} setTimeOfDay(timeOfDay); }
function cycleWeather() { const k = Object.keys(WEATHER); setWeather(k[(k.indexOf(weather) + 1) % k.length]); }
function cycleTimeOfDay() { const k = Object.keys(TIMES); setTimeOfDay(k[(k.indexOf(timeOfDay) + 1) % k.length]); }
try { const w = localStorage.getItem('lv_weer'); if (w && WEATHER[w]) weather = w; const saved = localStorage.getItem('lv_tijd'); setTimeOfDay(saved && TIMES[saved] ? saved : 'middag'); } catch (e) {}
