// ===================== SPRAY =====================
const SPRAY_N = 160;
const sprayGeo = new THREE.BufferGeometry(); sprayGeo.setAttribute('position', new THREE.BufferAttribute(new Float32Array(SPRAY_N * 3).fill(-999), 3));
const sprayTex = (() => { const c = document.createElement('canvas'); c.width = c.height = 32; const g = c.getContext('2d'); const gr = g.createRadialGradient(16, 16, 0, 16, 16, 16); gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 32, 32); return new THREE.CanvasTexture(c); })();
const spray = new THREE.Points(sprayGeo, new THREE.PointsMaterial({ size: 0.16, map: sprayTex, transparent: true, opacity: 0.8, depthWrite: false, color: 0xf4f8fa }));
spray.frustumCulled = false; scene.add(spray);
const sprayP = Array.from({ length: SPRAY_N }, () => ({ x: 0, y: -999, z: 0, vx: 0, vy: 0, vz: 0, life: 0 }));
let sprayIdx = 0, bobS = 0, lastVy = 0;
function emitSpray(n, bx, bz, fx, fz, spd, side) {
  for (let i = 0; i < n; i++) {
    const p = sprayP[sprayIdx = (sprayIdx + 1) % SPRAY_N];
    const s = side * (rnd() < 0.5 ? 1 : -1), lat = 0.6 + rnd() * 0.4;
    p.x = bx + fx * (1.6 + rnd() * 0.6) - fz * s * lat; p.z = bz + fz * (1.6 + rnd() * 0.6) + fx * s * lat; p.y = 0.15;
    p.vx = fx * spd * 0.5 - fz * s * (0.8 + rnd() * 1.4); p.vz = fz * spd * 0.5 + fx * s * (0.8 + rnd() * 1.4); p.vy = 1.2 + rnd() * 1.8 * spd / 2.5; p.life = 0.8 + rnd() * 0.5;
  }
}
// ===================== RAIN (weather 'regen'): streaks falling around the camera =====================
const RAIN_N = isMobile ? 700 : 1600;
const rainGeo = new THREE.BufferGeometry(); rainGeo.setAttribute('position', new THREE.BufferAttribute(new Float32Array(RAIN_N * 6), 3));
const rain = new THREE.LineSegments(rainGeo, new THREE.LineBasicMaterial({ color: 0xc8d4e0, transparent: true, opacity: 0.6 }));
rain.frustumCulled = false; rain.visible = false; rain.layers.set(2); scene.add(rain);
const rainP = Array.from({ length: RAIN_N }, () => ({ x: (Math.random() - 0.5) * 30, y: Math.random() * 16, z: (Math.random() - 0.5) * 30 }));
function updateRain(dt) {
  rain.visible = weather === 'regen'; if (!rain.visible) return;
  const a = rainGeo.attributes.position.array, c = camera.position, wv = windVec(), drift = ENV.windSpeed * 0.35;
  for (let i = 0; i < RAIN_N; i++) {
    const p = rainP[i]; p.y -= 9 * dt; p.x += wv.x * drift * dt; p.z += wv.z * drift * dt;
    if (p.y < -1) { p.y += 16; p.x = (Math.random() - 0.5) * 30; p.z = (Math.random() - 0.5) * 30; }
    const x = c.x + p.x, y = c.y - 6 + p.y, z = c.z + p.z;
    a.set([x, y, z, x - wv.x * drift * 0.04, y + 0.45, z - wv.z * drift * 0.04], i * 6);
  }
  rainGeo.attributes.position.needsUpdate = true;
}
