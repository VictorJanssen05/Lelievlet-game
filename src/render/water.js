// ===================== WATER =====================
const reflRT = new THREE.WebGLRenderTarget(16, 16, { type: THREE.HalfFloatType });
const WAKE_N = 20;
const waterUniforms = THREE.UniformsUtils.merge([THREE.UniformsLib.fog, {
  uTime: { value: 0 }, uWaves: { value: Array.from({ length: 8 }, () => new THREE.Vector4()) }, uWaves2: { value: Array.from({ length: 8 }, () => new THREE.Vector3()) },
  uInner: { value: new THREE.Vector3(0, 0, 150) }, uOuter: { value: 0 },
  uSdf: { value: sdfTex }, uSdfXf: { value: SDF_XF }, uRefl: { value: reflRT.texture }, uRes: { value: new THREE.Vector2(1, 1) },
  uSun: { value: sunDir }, uSunCol: { value: SUN_COL }, uWind: { value: new THREE.Vector2(1, 0) }, uWindSpd: { value: 5 },
  uWake: { value: Array.from({ length: WAKE_N }, () => new THREE.Vector4()) }, uBoat: { value: new THREE.Vector4() }, uBoatDir: { value: new THREE.Vector2(1, 0) }, uBoatBob: { value: 0 }, uAmp: { value: null },
}]);
const waterVS = `
uniform float uTime; uniform vec4 uWaves[8]; uniform vec3 uWaves2[8]; uniform vec3 uInner; uniform float uOuter;
uniform sampler2D uSdf; uniform vec4 uSdfXf; uniform sampler2D uAmp;
uniform vec4 uBoat; uniform vec2 uBoatDir; uniform float uBoatBob;
varying vec3 vWorld; varying vec3 vNormal; varying float vCrest; varying float vSdf; varying float vBoatH; varying vec2 vAmp;
#include <fog_pars_vertex>
// water pushed aside by the hull: bow wave, side trough, stern wave, Kelvin wake, transverse waves, rings
float boatH(vec2 p){
  vec2 rel = p - uBoat.xy; float r2 = dot(rel, rel);
  if (r2 > 2500.0) return 0.0;
  float lx = dot(rel, uBoatDir), lz = dot(rel, vec2(-uBoatDir.y, uBoatDir.x)), alz = abs(lz);
  float v = uBoat.w, sp = clamp(v / 2.6, 0.0, 1.3), s2 = sp * sp;
  float bow = exp(-pow((lx - 2.0) / 0.8, 2.0) - pow((alz - 0.72) / 0.5, 2.0));
  float mid = exp(-pow(lx / 1.4, 2.0) - pow((alz - 1.05) / 0.75, 2.0));
  float stern = exp(-pow((lx + 2.9) / 1.0, 2.0) - pow(alz / 0.9, 2.0));
  float h = s2 * (0.15 * bow - 0.08 * mid + 0.07 * stern);
  float xb = -lx - 2.4;
  if (xb > 0.0) {
    float arm = alz - xb * 0.36;
    h += s2 * 0.07 * exp(-arm * arm / (0.25 + xb * 0.05)) * cos(arm * 5.0) * exp(-xb / 16.0);
    float lam = max(0.5, 0.64 * v * v);
    h += s2 * 0.045 * sin(xb * 6.2831853 / lam) * (1.0 - smoothstep(xb * 0.2, xb * 0.36 + 0.3, alz)) * exp(-xb / 11.0);
  }
  float r = sqrt(r2);
  h += uBoatBob * 0.06 * sin(r * 3.2 - uTime * 6.5) * exp(-r / 6.0) * smoothstep(1.3, 2.6, r);
  return h;
}
void main(){
  vec3 p = (modelMatrix * vec4(position, 1.0)).xyz;
  float edge = max(abs(p.x - uInner.x), abs(p.z - uInner.y));
  float fade = uOuter > 0.5 ? 0.0 : 1.0 - smoothstep(0.62 * uInner.z, 0.94 * uInner.z, edge);
  float sdf = texture2D(uSdf, (p.xz - uSdfXf.xy) / uSdfXf.z).r;
  vec2 amp = texture2D(uAmp, (p.xz - uSdfXf.xy) / uSdfXf.z).rg;
  float shore = clamp(-sdf / 14.0, 0.15, 1.0) * amp.r;
  float dist = length(p.xz - cameraPosition.xz);
  vec3 disp = vec3(0.0), n = vec3(0.0, 1.0, 0.0); float crest = 0.0;
  if (fade > 0.0) {
    for (int i = 0; i < 8; i++) {
      vec4 W = uWaves[i]; float L = 6.2831853 / W.z;
      float a = W.w * shore * fade * (1.0 - smoothstep(L * 10.0, L * 26.0, dist));
      float q = min(uWaves2[i].y, 1.0);
      float ph = W.z * (W.x * p.x + W.y * p.z) - uWaves2[i].x * uTime + uWaves2[i].z;
      float c = cos(ph), s = sin(ph);
      disp += vec3(q * a * W.x * c, a * s, q * a * W.y * c);
      n -= vec3(W.x * W.z * a * c, q * W.z * a * s, W.y * W.z * a * c);
      crest += a * s * W.z;
    }
  }
  p += disp;
  float bh = 0.0;
  if (uOuter < 0.5) {
    bh = boatH(p.xz);
    if (bh != 0.0) { float e = 0.25; n.x -= (boatH(p.xz + vec2(e, 0.0)) - bh) / e; n.z -= (boatH(p.xz + vec2(0.0, e)) - bh) / e; }
    p.y += bh;
  }
  vWorld = p; vNormal = n; vCrest = crest + max(bh, 0.0) * 6.0; vSdf = sdf; vBoatH = bh; vAmp = amp;
  vec4 mvPosition = viewMatrix * vec4(p, 1.0);
  gl_Position = projectionMatrix * mvPosition;
  #include <fog_vertex>
}`;
const waterFS = `
uniform float uTime; uniform vec3 uInner; uniform float uOuter; uniform sampler2D uRefl; uniform vec2 uRes;
uniform vec3 uSun; uniform vec3 uSunCol; uniform vec2 uWind; uniform float uWindSpd;
uniform vec4 uWake[${WAKE_N}]; uniform vec4 uBoat; uniform vec2 uBoatDir;
varying vec3 vWorld; varying vec3 vNormal; varying float vCrest; varying float vSdf; varying float vBoatH; varying vec2 vAmp;
#include <fog_pars_fragment>
${NOISE_GLSL}
float gust(vec2 p){ // identical to gustRaw() in physics.js
  vec2 q = (p - uWind * uWindSpd * 0.85 * uTime) / 120.0 + vec2(uTime * 0.004, -uTime * 0.003);
  vec2 wq = vec2(vns(q * 0.6 + vec2(3.1, 1.7)), vns(q * 0.6 + vec2(7.7, 4.2))) - 0.5;
  q += wq * 1.4;
  float v = 0.55 * vns(q) + 0.3 * vns(q * 2.07 + vec2(5.3, 2.9)) + 0.15 * vns(q * 4.3 + vec2(9.1, 6.4));
  float g = 1.0 + (v - 0.5) * 1.25 * min(1.0, uWindSpd / 3.0);
  return clamp(g * vAmp.g, 0.3, 1.8);
}
vec2 windAt(vec2 p){ // local wind direction (where the air goes), identical to windVecAt()
  vec2 q = (p - uWind * uWindSpd * 0.6 * uTime) / 420.0 + vec2(11.3, 5.1);
  float off = (vns(q) - 0.5) * 0.42, a = atan(uWind.y, uWind.x) + off;
  return vec2(cos(a), sin(a));
}
vec2 ripple(vec2 p, float t, float ang){
  vec2 d = vec2(0.0);
  for (int i = 0; i < 6; i++) {
    float fi = float(i);
    float a = ang + (fi - 2.5) * 0.16 + sin(fi * 12.9) * 0.1;   // crests across the wind: they show where it comes from
    vec2 dir = vec2(cos(a), sin(a));
    float L = 0.32 + fi * 0.21, k = 6.2831853 / L;
    d += dir * cos(k * dot(dir, p) - sqrt(9.81 * k) * t + fi * 1.7) * 0.05;
  }
  return d;
}
void main(){
  if (uOuter > 0.5 && max(abs(vWorld.x - uInner.x), abs(vWorld.z - uInner.y)) < uInner.z * 0.96) discard;
  vec3 V = normalize(cameraPosition - vWorld);
  float dist = length(cameraPosition - vWorld);
  float g = gust(vWorld.xz);
  float windF = clamp(uWindSpd / 7.0, 0.15, 1.6);
  // wind streaks: long bands parallel to the wind
  vec2 wl = windAt(vWorld.xz); float wa = atan(wl.y, wl.x);
  vec2 wd = wl, wp2 = vec2(dot(vWorld.xz, wd), dot(vWorld.xz, vec2(-wd.y, wd.x)));
  float streak = 0.75 + 0.5 * vns(vec2(wp2.x / 90.0 - uTime * 0.05, wp2.y / 7.0));
  float detail = (1.0 - smoothstep(25.0, 420.0, dist)) * windF * smoothstep(0.35, 1.05, g) * (0.6 + 0.9 * smoothstep(0.95, 1.35, g)) * streak;
  vec2 rp = ripple(vWorld.xz, uTime, wa) + ripple(vWorld.xz * 0.47 + 13.0, uTime * 0.7, wa + 0.12) * 0.8 + ripple(vWorld.xz * 1.9 + 7.0, uTime * 1.35, wa - 0.1) * 0.45;

  // ---- wake, Kelvin arms & bow wave
  float foamW = 0.0, wakeN = 0.0;
  vec2 wp = vWorld.xz;
  float spd = uBoat.w;
  if (length(wp - uBoat.xy) < 80.0) {
    for (int i = 0; i < ${WAKE_N - 1}; i++) {
      vec4 a = uWake[i], b = uWake[i + 1];
      if (a.w <= 0.0 || b.w <= 0.0) continue;
      vec2 ab = b.xy - a.xy; float l2 = dot(ab, ab) + 1e-4;
      float tt = clamp(dot(wp - a.xy, ab) / l2, 0.0, 1.0);
      float age = mix(a.z, b.z, tt);
      float w = 0.55 + age * 0.3;
      float dd = length(wp - (a.xy + ab * tt));
      float st = mix(a.w, b.w, tt) * exp(-age * 0.22);
      wakeN = max(wakeN, st * exp(-dd * dd / (w * w)));
    }
    vec2 rel = wp - uBoat.xy;
    float lx = dot(rel, uBoatDir), lz = dot(rel, vec2(-uBoatDir.y, uBoatDir.x));
    float xb = -lx - 2.0;
    float sp = clamp(spd / 2.5, 0.0, 1.0);
    float kel = exp(-pow((abs(lz) - max(xb, 0.0) * 0.36) / (0.35 + max(xb, 0.0) * 0.06), 2.0)) * smoothstep(0.0, 2.0, xb) * (1.0 - smoothstep(8.0, 32.0, xb)) * sp;
    float e = sqrt(pow(lx / 2.55, 2.0) + pow(lz / 0.92, 2.0));
    float bow = exp(-pow((e - 1.0) * 7.0, 2.0)) * sp * (0.4 + 0.6 * smoothstep(-1.0, 2.0, lx));
    wakeN = max(wakeN, kel * 0.7);
    foamW = max(max(wakeN * 0.55, bow * 0.8), smoothstep(0.06, 0.16, vBoatH) * 0.7);
    rp += ripple(wp * 2.2, uTime * 1.5, wa) * (wakeN + bow) * 1.4;
  }

  vec3 N = normalize(vNormal + vec3(-rp.x, 0.0, -rp.y) * (detail + foamW * 0.6));
  float NdV = max(dot(N, V), 0.0);
  float fres = 0.02 + 0.98 * pow(1.0 - NdV, 5.0);
  vec2 suv = gl_FragCoord.xy / uRes;
  vec2 ruv = vec2(1.0 - suv.x, suv.y) + vec2(-N.x, N.z) * 0.045 * (1.0 - smoothstep(40.0, 700.0, dist));
  vec3 refl = texture2D(uRefl, clamp(ruv, 0.001, 0.999)).rgb * 0.9;

  float shallowF = smoothstep(-12.0, -0.5, vSdf);
  vec3 body = mix(vec3(0.014, 0.040, 0.038), vec3(0.085, 0.11, 0.065), shallowF * 0.85);
  float sunUp = max(uSun.y, 0.1);
  body *= 0.6 + 1.7 * sunUp;
  body += vec3(0.025, 0.07, 0.05) * clamp(vCrest * 2.5, 0.0, 1.0) * (0.4 + 0.6 * max(dot(-V.xz, uSun.xz), 0.0));
  vec3 col = mix(body, refl, fres);
  vec3 R = reflect(-V, N);
  float sd = max(dot(R, uSun), 0.0);
  col += uSunCol * (pow(sd, 1100.0) * 9.0 + pow(sd, 90.0) * 0.22);
  float farF = 1.0 - smoothstep(250.0, 1400.0, dist);
  col *= mix(1.0, 0.62, smoothstep(1.04, 1.38, g) * farF);          // gusts: darker, rougher water
  col = mix(col, col * 1.12 + vec3(0.02, 0.025, 0.03), (1.0 - smoothstep(0.6, 0.92, g)) * farF); // lulls: lighter, glassy
  float fn = vns(wp * 1.3 + vec2(uTime * 0.3, 0.0)) * vns(wp * 3.1 - uTime * 0.2);
  float shoreFoam = smoothstep(-3.8, -0.3, vSdf) * smoothstep(0.12, 0.42, fn + 0.22 * sin(uTime * 1.3 + vSdf * 2.0));
  float foam = clamp(max(shoreFoam * 0.55, foamW * smoothstep(0.12, 0.5, fn + 0.18)), 0.0, 0.85);
  col = mix(col, vec3(0.86, 0.9, 0.88) * (0.55 + 0.7 * sunUp), foam);
  gl_FragColor = vec4(col, 1.0);
  #include <tonemapping_fragment>
  #include <colorspace_fragment>
  #include <fog_fragment>
}`;
waterUniforms.uRefl.value = reflRT.texture; waterUniforms.uSdf.value = sdfTex; waterUniforms.uAmp.value = ampTex;
const waterMat = new THREE.ShaderMaterial({ uniforms: waterUniforms, vertexShader: waterVS, fragmentShader: waterFS, fog: true });
const waterMatOuter = waterMat.clone();
for (const k in waterUniforms) waterMatOuter.uniforms[k] = waterUniforms[k];
waterMatOuter.uniforms.uOuter = { value: 1 };

function makeInnerWaterGeo(seg, half) {
  const g = new THREE.PlaneGeometry(2, 2, seg, seg); g.rotateX(-Math.PI / 2);
  const p = g.attributes.position;
  for (let i = 0; i < p.count; i++) {
    const f = (u) => Math.sign(u) * Math.pow(Math.abs(u), 1.35) * half;
    p.setXYZ(i, f(p.getX(i)), 0, f(p.getZ(i)));
  }
  return g;
}
const WATER_HALF = 150;
const waterInner = new THREE.Mesh(makeInnerWaterGeo(Q.waterSeg, WATER_HALF), waterMat);
const waterOuter = new THREE.Mesh(new THREE.PlaneGeometry(9000, 9000, 8, 8).rotateX(-Math.PI / 2), waterMatOuter);
for (const w of [waterInner, waterOuter]) { w.frustumCulled = false; w.layers.set(1); w.renderOrder = 2; scene.add(w); }
waterUniforms.uInner.value.z = WATER_HALF;

function syncWaveUniforms() {
  ENV.waves.forEach((W, i) => { waterUniforms.uWaves.value[i].set(W.dx, W.dz, W.k, W.a); waterUniforms.uWaves2.value[i].set(W.w, W.q, W.ph); });
}
syncWaveUniforms();
