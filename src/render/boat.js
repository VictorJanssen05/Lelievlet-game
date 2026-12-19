// ===================== THE LELIEVLET =====================
const COL = { brown: srgb(0.42, 0.26, 0.14), hull: srgb(0.40, 0.11, 0.14), stripe: srgb(0.88, 0.66, 0.10), beige: srgb(0.80, 0.63, 0.40), rail: srgb(0.74, 0.52, 0.29), wood: srgb(0.74, 0.54, 0.31), dark: srgb(0.32, 0.10, 0.10), sail: '#7a2826' };
const MM = MODEL ? MODEL.meta : null;
const HL = MM ? 5.65 : 4.9, XS = MM ? -2.8 : -2.45;
function stAt(x, k) {
  const a = MM.stations; if (x <= a[0][0]) return a[0][k]; const L = a.length - 1; if (x >= a[L][0]) return a[L][k];
  let i = 0; while (i < L - 1 && a[i + 1][0] < x) i++;
  return lerp(a[i][k], a[i + 1][k], (x - a[i][0]) / (a[i + 1][0] - a[i][0]));
}
const hullHB = (t) => MM ? stAt(XS + t * HL, 1) : 0.86 * Math.pow(Math.sin(Math.PI * (0.14 + 0.86 * t)), 0.75);
const hullYS = (t) => MM ? stAt(XS + t * HL, 2) : 0.40 + 0.22 * Math.pow(Math.max(0, t - 0.55) / 0.45, 1.8) + 0.08 * Math.pow(Math.max(0, 0.3 - t) / 0.3, 2);
const hullYB = (t) => MM ? stAt(XS + t * HL, 3) : -0.24 + 0.36 * Math.pow(Math.max(0, t - 0.62) / 0.38, 2) + 0.05 * Math.pow(Math.max(0, 0.2 - t) / 0.2, 2);
function hullProfile(t) {
  const hb = hullHB(t), ys = hullYS(t), yb = hullYB(t), hbb = hb * 0.6, H = ys - yb;
  return [[0, yb], [hbb * 0.5, yb], [hbb, yb + 0.02], [hbb + (hb - hbb) * 0.55, yb + H * 0.3], [hbb + (hb - hbb) * 0.86, yb + H * 0.6], [hb * 0.985, yb + H * 0.85], [hb, ys]];
}
function hullPoint(t, f, side, inset) {
  const P = hullProfile(t), j = clamp(f * 6, 0, 5.9999), j0 = Math.floor(j), u = j - j0;
  const zz = lerp(P[j0][0], P[j0 + 1][0], u), yy = lerp(P[j0][1], P[j0 + 1][1], u);
  return [XS + t * HL + (t < 0.01 ? inset : 0), yy + inset * 0.9, side * Math.max(0, zz - inset)];
}
function strip(fn, nt, nf, color) {
  const pos = [], idx = [];
  for (let i = 0; i <= nt; i++) for (let j = 0; j <= nf; j++) pos.push(...fn(i / nt, j / nf));
  for (let i = 0; i < nt; i++) for (let j = 0; j < nf; j++) { const a = i * (nf + 1) + j, b = a + nf + 1; idx.push(a, b, a + 1, a + 1, b, b + 1); }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setIndex(idx);
  g.computeVertexNormals();
  return new THREE.Mesh(g, new THREE.MeshStandardMaterial({ color, roughness: 0.42, metalness: 0, side: THREE.DoubleSide }));
}
// ---- model geometry (from your STL parts) ----
const MODEL_MATS = {};
function modelGeo(name) {
  const p = MM && MM.parts.find((q) => q.name === name); if (!p) return null;
  if (p.geo) return p.geo;
  const buf = MODEL.buf, base = MODEL.base, n = p.n;
  const q = new Uint16Array(buf, base + p.off[0], n * 3), nn = new Int16Array(buf, base + p.off[1], n * 3), cc = new Uint8Array(buf, base + p.off[2], n);
  const idx = p.big ? new Uint32Array(buf, base + p.off[3], p.f * 3) : new Uint16Array(buf, base + p.off[3], p.f * 3);
  const pos = new Float32Array(n * 3), col = new Float32Array(n * 3);
  const PAL = [COL.hull, COL.stripe, COL.beige, COL.wood, COL.dark, COL.brown];
  for (let i = 0; i < n; i++) {
    for (let a = 0; a < 3; a++) pos[i * 3 + a] = p.lo[a] + (q[i * 3 + a] / 65535) * (p.hi[a] - p.lo[a]);
    const c = PAL[cc[i]] || COL.beige; col[i * 3] = c.r; col[i * 3 + 1] = c.g; col[i * 3 + 2] = c.b;
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  g.setAttribute('normal', new THREE.BufferAttribute(new Int16Array(nn), 3, true));
  g.setAttribute('color', new THREE.BufferAttribute(col, 3));
  g.setIndex(new THREE.BufferAttribute(p.big ? new Uint32Array(idx) : new Uint16Array(idx), 1));
  g.computeBoundingSphere();
  return (p.geo = g);
}
function hullMaterial() {
  if (MODEL_MATS.hull) return MODEL_MATS.hull;
  const st = MM.stations, sheer = new Float32Array(64), rail = new Float32Array(64);
  for (let i = 0; i < 64; i++) { const q = st[Math.min(i, st.length - 1)]; sheer[i] = q[2]; rail[i] = q[5] ?? q[2] - 0.25; }
  const m = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.5, metalness: 0, side: THREE.DoubleSide });
  m.onBeforeCompile = (sh) => {
    sh.uniforms.uSheer = { value: sheer }; sh.uniforms.uRail = { value: rail }; sh.uniforms.uSx = { value: new THREE.Vector2(st[0][0], st[1][0] - st[0][0]) };
    sh.uniforms.uRed = { value: COL.hull }; sh.uniforms.uYel = { value: COL.stripe }; sh.uniforms.uBei = { value: COL.rail };
    sh.vertexShader = 'varying vec3 vLoc; varying vec3 vNrm;\n' + sh.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\n vLoc = position; vNrm = normal;');
    sh.fragmentShader = 'varying vec3 vLoc; varying vec3 vNrm; uniform float uSheer[64]; uniform float uRail[64]; uniform vec2 uSx; uniform vec3 uRed, uYel, uBei;\n' + sh.fragmentShader.replace('#include <color_fragment>', `#include <color_fragment>
      { float f = clamp((vLoc.x - uSx.x) / uSx.y, 0.0, 62.99); int i = int(f); float u = f - float(i);
        float ys = mix(uSheer[i], uSheer[i + 1], u), yr = mix(uRail[i], uRail[i + 1], u);
        if (vColor.r > 0.1 && vColor.g < 0.03) { // outer skin (wine red only)
          vec3 c = uRed;                                             // wine-red planking
          float e = fwidth(vLoc.y) * 0.8;
          float transom = step(vLoc.x, uSx.x + 0.3) * step(vNrm.x, -0.55);  // the flat stern: no strake there
          c = mix(c, uYel, (1.0 - smoothstep(0.024 - e, 0.024 + e, abs(vLoc.y - yr))) * (1.0 - transom));  // yellow lower rubbing strake
          c = mix(c, uBei, smoothstep(ys - 0.052 - e, ys - 0.052 + e, vLoc.y));  // varnished gunwale on top
          c = mix(vec3(0.012, 0.012, 0.014), c, smoothstep(-0.062 - e, -0.062 + e, vLoc.y)); // black underwater body (antifouling)
          diffuseColor.rgb = c;
        } }`);
  };
  return (MODEL_MATS.hull = m);
}
function antifoulMaterial(key, yOff) { // like the hull: black antifouling below the waterline (boat-local y < -0.062)
  if (MODEL_MATS[key]) return MODEL_MATS[key];
  const m = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.42, metalness: 0, side: THREE.DoubleSide });
  m.onBeforeCompile = (sh) => {
    sh.uniforms.uOff = { value: yOff };
    sh.vertexShader = 'varying float vY; uniform float uOff;\n' + sh.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\n vY = position.y + uOff;');
    sh.fragmentShader = 'varying float vY;\n' + sh.fragmentShader.replace('#include <color_fragment>', `#include <color_fragment>
      { float e = fwidth(vY) * 0.8; diffuseColor.rgb = mix(vec3(0.012, 0.012, 0.014), diffuseColor.rgb, smoothstep(-0.062 - e, -0.062 + e, vY)); }`);
  };
  return (MODEL_MATS[key] = m);
}
function modelMesh(name, rough = 0.42) {
  const g = modelGeo(name); if (!g) return null;
  if (name.startsWith('hull')) { const m = new THREE.Mesh(g, hullMaterial()); m.castShadow = m.receiveShadow = true; return m; }
  const k = 'm' + rough; MODEL_MATS[k] = MODEL_MATS[k] || new THREE.MeshStandardMaterial({ vertexColors: true, roughness: rough, metalness: 0, side: THREE.DoubleSide });
  const m = new THREE.Mesh(g, MODEL_MATS[k]); m.castShadow = m.receiveShadow = true; return m;
}

// ---- sails: woven cloth, panels, patches, bolt rope; number reads right on both sides ----
function lilyPath(g) { // heraldic fleur-de-lis, ~ 100 units tall, centred at 0,0, y up
  g.beginPath();
  g.moveTo(0, 62); g.bezierCurveTo(14, 46, 19, 24, 9, 4); g.lineTo(9, -6); g.lineTo(-9, -6); g.lineTo(-9, 4); g.bezierCurveTo(-19, 24, -14, 46, 0, 62); g.closePath();
  for (const s of [1, -1]) {
    g.moveTo(8 * s, 2); g.bezierCurveTo(24 * s, 14, 46 * s, 22, 44 * s, 2); g.bezierCurveTo(43 * s, -10, 32 * s, -12, 28 * s, -4);
    g.bezierCurveTo(34 * s, -2, 36 * s, 6, 30 * s, 8); g.bezierCurveTo(22 * s, 8, 14 * s, -2, 8 * s, -6); g.closePath();
    g.moveTo(5 * s, -14); g.bezierCurveTo(10 * s, -24, 22 * s, -34, 16 * s, -44); g.bezierCurveTo(12 * s, -36, 6 * s, -32, 2 * s, -24); g.closePath();
  }
  g.rect(-22, -14, 44, 8);
}
function sailCanvas(opt) { // opt.poly: sail outline in uv (0..1), used for patches & bolt rope
  const S = 1024, c = document.createElement('canvas'); c.width = c.height = S; const g = c.getContext('2d');
  g.fillStyle = opt.col; g.fillRect(0, 0, S, S);
  // weave
  for (let y = 0; y < S; y += 2) { g.fillStyle = `rgba(0,0,0,${0.025 + Math.random() * 0.03})`; g.fillRect(0, y, S, 1); }
  for (let x = 0; x < S; x += 2) { g.fillStyle = `rgba(255,230,210,${0.015 + Math.random() * 0.02})`; g.fillRect(x, 0, 1, S); }
  for (let i = 0; i < 9000; i++) { g.fillStyle = `rgba(${Math.random() < 0.5 ? '0,0,0' : '255,220,200'},${Math.random() * 0.05})`; g.fillRect(Math.random() * S, Math.random() * S, 2 + Math.random() * 6, 1); }
  // horizontal panels (cross cut) with double stitched seams
  for (let y = 70; y < S; y += 92) { g.fillStyle = 'rgba(30,6,4,0.28)'; g.fillRect(0, y, S, 5); g.fillStyle = 'rgba(255,220,200,0.10)'; g.fillRect(0, y + 6, S, 2); g.fillRect(0, y - 3, S, 1); }
  const P = (opt.poly || [[0, 0], [1, 0], [1, 1], [0, 1]]).map(([u, v]) => [(opt.mirror ? 1 - u : u) * S, (1 - v) * S]);
  // corner reinforcement patches (layered) and bolt rope along the edges
  for (let i = 0; i < P.length; i++) {
    const c = P[i], a = P[(i + P.length - 1) % P.length], b = P[(i + 1) % P.length];
    for (const [f, al] of [[0.16, 0.2], [0.1, 0.18], [0.05, 0.16]]) {
      g.fillStyle = `rgba(40,8,6,${al})`; g.beginPath(); g.moveTo(...c);
      g.lineTo(c[0] + (a[0] - c[0]) * f, c[1] + (a[1] - c[1]) * f); g.lineTo(c[0] + (b[0] - c[0]) * f, c[1] + (b[1] - c[1]) * f); g.closePath(); g.fill();
    }
  }
  g.strokeStyle = 'rgba(30,6,4,0.5)'; g.lineWidth = 16; g.beginPath(); P.forEach((p, i) => (i ? g.lineTo(...p) : g.moveTo(...p))); g.closePath(); g.stroke();
  g.strokeStyle = 'rgba(255,225,205,0.14)'; g.lineWidth = 2; g.setLineDash([6, 5]); g.beginPath(); P.forEach((p, i) => (i ? g.lineTo(...p) : g.moveTo(...p))); g.closePath(); g.stroke(); g.setLineDash([]);
  // reef points parallel to the boom
  if (opt.reef) { const [t0, t1] = [P[0], P[1]]; for (let k = 0.08; k < 0.92; k += 0.07) { const x = lerp(t0[0], t1[0], k), y = lerp(t0[1], t1[1], k) - 0.12 * S; g.fillStyle = 'rgba(240,230,220,0.75)'; g.fillRect(x - 1.5, y - 12, 3, 24); g.beginPath(); g.arc(x, y - 14, 3, 0, 6.3); g.fill(); } }
  if (opt.logo) {
    const lx = (opt.mirror ? 1 - opt.lx : opt.lx) * S, nx = (opt.mirror ? 1 - opt.nx : opt.nx) * S;
    g.save(); g.translate(lx, (1 - opt.ly) * S); g.scale(opt.mirror ? -1.75 : 1.75, -1.75);
    g.shadowColor = 'rgba(0,0,0,0.25)'; g.shadowBlur = 2; lilyPath(g); g.fillStyle = '#f6f2ea'; g.fill('nonzero'); g.restore();
    // sail number: drawn unmirrored so it reads correctly from this side of the sail
    g.save(); g.translate(nx, (1 - opt.ny) * S); if (opt.mirror) g.scale(-1, 1); g.fillStyle = '#f6f2ea'; g.font = 'bold 112px "Arial Black", Arial, sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillText('95', 0, 0); g.restore();
  }
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; return t;
}
function bumpCanvas() {
  const S = 512, c = document.createElement('canvas'); c.width = c.height = S; const g = c.getContext('2d');
  g.fillStyle = '#808080'; g.fillRect(0, 0, S, S);
  for (let y = 0; y < S; y += 2) { g.fillStyle = `rgba(0,0,0,${0.08 + Math.random() * 0.08})`; g.fillRect(0, y, S, 1); }
  for (let x = 0; x < S; x += 2) { g.fillStyle = `rgba(255,255,255,${0.05 + Math.random() * 0.06})`; g.fillRect(x, 0, 1, S); }
  for (let y = 35; y < S; y += 46) { g.fillStyle = '#c0c0c0'; g.fillRect(0, y, S, 3); }
  return new THREE.CanvasTexture(c);
}
const SAIL_BUMP = bumpCanvas();
const SUN_VIEW = { value: new THREE.Vector3() };
function sailUVFrame(c) { const xs = c.map((p) => p[0]), ys = c.map((p) => p[1]); const x0 = Math.min(...xs), y0 = Math.min(...ys); return { x0, y0, s: Math.max(Math.max(...xs) - x0, Math.max(...ys) - y0) * 1.02 }; }
const toUV = (L, p) => [(p[0] - L.x0) / L.s, (p[1] - L.y0) / L.s];
const SAIL_NU = 14, SAIL_NV = 12;
function sailMesh(corners, texFront, texBack, triangle) {
  const g = new THREE.BufferGeometry(), n = (SAIL_NU + 1) * (SAIL_NV + 1);
  const pos = new Float32Array(n * 3), uv = new Float32Array(n * 2), idx = [];
  for (let j = 0; j <= SAIL_NV; j++) for (let i = 0; i <= SAIL_NU; i++) { const k = j * (SAIL_NU + 1) + i; uv[k * 2] = i / SAIL_NU; uv[k * 2 + 1] = j / SAIL_NV; }
  for (let j = 0; j < SAIL_NV; j++) for (let i = 0; i < SAIL_NU; i++) { const a = j * (SAIL_NU + 1) + i, b = a + SAIL_NU + 1; idx.push(a, a + 1, b, a + 1, b + 1, b); }
  if (corners && !triangle) { // flat, undistorted mapping in the sail plane
    const [A, B, C, D] = corners, L = sailUVFrame(corners);
    for (let j = 0; j <= SAIL_NV; j++) for (let i = 0; i <= SAIL_NU; i++) {
      const u = i / SAIL_NU, v = j / SAIL_NV, k = j * (SAIL_NU + 1) + i;
      const x = lerp(lerp(A[0], B[0], u), lerp(D[0], C[0], u), v), y = lerp(lerp(A[1], B[1], u), lerp(D[1], C[1], u), v);
      uv[k * 2] = (x - L.x0) / L.s; uv[k * 2 + 1] = (y - L.y0) / L.s;
    }
  }
  g.setAttribute('position', new THREE.BufferAttribute(pos, 3)); g.setAttribute('uv', new THREE.BufferAttribute(uv, 2)); g.setIndex(idx);
  const mk = (map, side) => { const m = new THREE.MeshStandardMaterial({ map, side, roughness: 0.82, bumpMap: SAIL_BUMP, bumpScale: 0.5 });
    m.onBeforeCompile = (sh) => { sh.uniforms.uSunV = SUN_VIEW; sh.fragmentShader = 'uniform vec3 uSunV;\n' + sh.fragmentShader.replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\n totalEmissiveRadiance += diffuseColor.rgb * vec3(1.0, 0.85, 0.7) * 1.1 * max(0.0, -dot(normal, uSunV));'); };
    return m; };
  const mesh = new THREE.Mesh(g, mk(texFront, THREE.FrontSide));
  const back = new THREE.Mesh(g, mk(texBack || texFront, THREE.BackSide));
  mesh.add(back);
  mesh.userData = { corners, triangle, back };
  for (const m of [mesh, back]) { m.castShadow = true; m.receiveShadow = true; m.frustumCulled = false; }
  return mesh;
}
function shapeSail(mesh, side, camber, flap, t) {
  const { corners: [A, B, C, D], triangle } = mesh.userData;
  const pos = mesh.geometry.attributes.position.array;
  for (let j = 0; j <= SAIL_NV; j++) for (let i = 0; i <= SAIL_NU; i++) {
    const u = i / SAIL_NU, v = j / SAIL_NV, k = (j * (SAIL_NU + 1) + i) * 3;
    const bx = lerp(A[0], B[0], u), by = lerp(A[1], B[1], u);
    const tx = triangle ? C[0] : lerp(D[0], C[0], u), ty = triangle ? C[1] : lerp(D[1], C[1], u);
    const x = lerp(bx, tx, v), y = lerp(by, ty, v);
    const prof = Math.sin(Math.PI * Math.pow(u, 0.8)) * (0.35 + 0.65 * Math.sin(Math.PI * Math.min(1, v * 0.85 + 0.15)));
    let z = side * camber * prof;
    if (flap > 0) z += flap * 0.16 * Math.sin(t * 15 + u * 9 - v * 4) * u * (1 - v * 0.5);
    pos[k] = x; pos[k + 1] = y; pos[k + 2] = z;
  }
  mesh.geometry.attributes.position.needsUpdate = true;
  mesh.geometry.computeVertexNormals(); fixNormals(mesh.geometry);
}
function fixNormals(g) { const n = g.attributes.normal.array; for (let i = 0; i < n.length; i += 3) { const l = Math.hypot(n[i], n[i + 1], n[i + 2]); if (!(l > 1e-6)) { n[i] = 0; n[i + 1] = 0; n[i + 2] = 1; } } }
const _ja = new THREE.Vector3(), _jv = new THREE.Vector3(), _jc = new THREE.Vector3(), _jn = new THREE.Vector3(), _je1 = new THREE.Vector3(), _je2 = new THREE.Vector3();
function shapeJib(mesh, angle, side, camber, flap, t) {
  const { T, H, C0 } = mesh.userData.jib;
  _ja.subVectors(H, T).normalize(); _jv.subVectors(C0, T);
  const cs = Math.cos(angle), sn = Math.sin(angle);
  _jc.copy(_jv).multiplyScalar(cs).add(_je1.crossVectors(_ja, _jv).multiplyScalar(sn)).add(_je2.copy(_ja).multiplyScalar(_ja.dot(_jv) * (1 - cs))).add(T);
  _jn.crossVectors(_je1.subVectors(_jc, T), _je2.subVectors(H, T)).normalize();
  const sg = side * (_jn.z < 0 ? -1 : 1);
  const pos = mesh.geometry.attributes.position.array;
  for (let j = 0; j <= SAIL_NV; j++) for (let i = 0; i <= SAIL_NU; i++) {
    const u = i / SAIL_NU, v = j / SAIL_NV, k = (j * (SAIL_NU + 1) + i) * 3;
    const prof = Math.sin(Math.PI * Math.pow(u, 0.8)) * (1 - v * 0.85);
    let off = sg * camber * prof;
    if (flap > 0) off += flap * 0.14 * Math.sin(t * 16 + u * 9 - v * 4) * u;
    const vv = Math.min(v, 0.985); // keep the head row from collapsing into one point (degenerate triangles -> NaN normals)
    for (let a = 0; a < 3; a++) { const bx = lerp(T.getComponent(a), _jc.getComponent(a), u); pos[k + a] = lerp(bx, H.getComponent(a), vv) + _jn.getComponent(a) * off; }
  }
  mesh.geometry.attributes.position.needsUpdate = true; mesh.geometry.computeVertexNormals(); fixNormals(mesh.geometry);
}
function person(jacket) {
  const g = new THREE.Group(), skin = new THREE.MeshStandardMaterial({ color: srgb(0.93, 0.74, 0.6), roughness: 0.7 });
  const jm = new THREE.MeshStandardMaterial({ color: jacket, roughness: 0.6 }), legs = new THREE.MeshStandardMaterial({ color: srgb(0.15, 0.2, 0.35), roughness: 0.8 });
  const torso = new THREE.Mesh(new THREE.CapsuleGeometry(0.16, 0.32, 4, 8).translate(0, 0.38, 0), jm);
  const head = new THREE.Mesh(new THREE.SphereGeometry(0.115, 12, 10).translate(0, 0.78, 0), skin);
  const cap = new THREE.Mesh(new THREE.SphereGeometry(0.12, 12, 6, 0, 6.3, 0, 1.4).translate(0, 0.8, 0), new THREE.MeshStandardMaterial({ color: srgb(0.15, 0.3, 0.6) }));
  const leg = new THREE.Mesh(new THREE.CapsuleGeometry(0.09, 0.5, 4, 6).rotateZ(Math.PI / 2).translate(0.3, 0.06, 0), legs);
  for (const o of [torso, head, cap, leg]) { o.castShadow = true; g.add(o); }
  return g;
}
// windvaantje: a long wire leg through two holes in the masthead, a pivoting arm with a red flag
function windVane() {
  const wire = new THREE.MeshStandardMaterial({ color: 0xb8bcc0, metalness: 0.8, roughness: 0.35 });
  const red = new THREE.MeshStandardMaterial({ color: srgb(0.95, 0.18, 0.1), roughness: 0.6, side: THREE.DoubleSide });
  const g = new THREE.Group();
  g.add(new THREE.Mesh(new THREE.CylinderGeometry(0.004, 0.004, 0.62).translate(0, 0.06, 0), wire)); // leg: lower part sits in the mast top
  const vane = new THREE.Group(); vane.position.y = 0.37; g.add(vane);
  vane.add(new THREE.Mesh(new THREE.CylinderGeometry(0.0035, 0.0035, 0.2).rotateZ(Math.PI / 2).translate(0.1, 0, 0), wire));            // arm
  const br = new THREE.Mesh(new THREE.CylinderGeometry(0.003, 0.003, 0.19), wire); br.position.set(0.1, 0.06, 0); br.rotation.z = -1.0; vane.add(br); // brace
  vane.add(new THREE.Mesh(new THREE.CylinderGeometry(0.012, 0.012, 0.012, 12).translate(0, 0.012, 0), red));                           // bead
  const flag = new THREE.Mesh(new THREE.PlaneGeometry(0.14, 0.2, 4, 1).translate(0.12, -0.105, 0), red); vane.add(flag);
  g.userData = { vane, flag }; return g;
}
function buildLelievlet({ logo = true, crew = true, lowDetail = false, white = false } = {}) {
  const group = new THREE.Group(), NT = 40;
  const parts = { hullParts: [], crew: [] };
  const add = (o, cast = true) => { o.castShadow = cast; o.receiveShadow = true; group.add(o); return o; };
  const woodM = new THREE.MeshStandardMaterial({ color: COL.wood, roughness: 0.45 });
  let mastX, mastTop, boomY, boomLen, gaffLen, stem;
  if (MM) {
    group.add(modelMesh(lowDetail ? 'hull_lo' : 'hull'));
    mastX = MM.mastX; mastTop = MM.mastFoot + MM.mastLen; boomY = 0.95; boomLen = MM.boomLen; gaffLen = MM.gaffLen; stem = MM.stem;
    const mast = modelMesh('mast', 0.4), mc = MM.mastFoot + MM.mastLen / 2; // the STL is upside down (heel tenon at the top)
    mast.geometry = mast.geometry.clone().translate(0, -mc, 0).rotateX(Math.PI).translate(0, mc, 0); group.add(mast);
    const brownM = new THREE.MeshStandardMaterial({ color: COL.brown, roughness: 0.55 });
    for (const tx of [-0.575, 0.375]) { const t = (tx - XS) / HL, w = 2 * (hullHB(t) - 0.075); const d = new THREE.Mesh(new THREE.BoxGeometry(0.26, 0.035, w), brownM); d.position.set(tx, 0.392, 0); d.castShadow = d.receiveShadow = true; group.add(d); }
    if (!lowDetail) for (const [nm, x, y, z, rz] of [['oar', -0.8, 0.44, 0.5, 0.0], ['oar', -0.8, 0.44, -0.5, 0.0], ['soar', 1.3, 0.5, -0.27, 0.075]]) { const o = modelMesh(nm, 0.45); o.position.set(x, y, z); o.rotation.z = rz; group.add(o); }
  } else {
    for (const side of [1, -1]) {
      parts.hullParts.push(add(strip((t, f) => hullPoint(t, f * 0.84, side, 0), NT, 6, COL.hull)), add(strip((t, f) => hullPoint(t, 0.84 + f * 0.09, side, 0), NT, 1, COL.stripe)),
        add(strip((t, f) => hullPoint(t, 0.93 + f * 0.07, side, 0), NT, 1, COL.hull)), add(strip((t, f) => hullPoint(t, f, side, 0.03), NT, 6, COL.beige)));
    }
    mastX = BOAT.mastX; mastTop = 5.6; boomY = 0.78; boomLen = 2.75; gaffLen = 1.66; stem = [2.42, 0.6, 0];
    add(new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.055, 5.75, 10).translate(0, 2.875, 0), woodM)).position.set(mastX, -0.15, 0);
  }
  // water mask (keeps the lake out of the open boat)
  {
    const mg = new THREE.BufferGeometry(), pos = [], idx = [];
    for (let i = 0; i <= NT; i++) { const t = i / NT, hb = Math.max(0, hullHB(t) - 0.05), ys = hullYS(t) - 0.01; pos.push(XS + t * HL, ys, -hb, XS + t * HL, ys, hb); }
    for (let i = 0; i < NT; i++) { const a = i * 2; idx.push(a, a + 2, a + 1, a + 1, a + 2, a + 3); }
    mg.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); mg.setIndex(idx);
    const mask = new THREE.Mesh(mg, new THREE.MeshBasicMaterial({ colorWrite: false, side: THREE.DoubleSide }));
    mask.renderOrder = 1; group.add(mask);
  }
  // windvane on the masthead
  const vane = windVane(); vane.position.set(mastX, mastTop - 0.02, 0); group.add(vane); parts.vane = vane;
  // rigging
  const rig = new THREE.LineBasicMaterial({ color: 0x3a3a3a, transparent: true, opacity: 0.75 });
  const hounds = mastTop - 0.12, tS = (mastX - 0.15 - XS) / HL;
  const lines = [[[mastX, hounds, 0], stem], [[mastX, hounds, 0], [mastX - 0.15, hullYS(tS), hullHB(tS) - 0.02]], [[mastX, hounds, 0], [mastX - 0.15, hullYS(tS), -(hullHB(tS) - 0.02)]]];
  for (const [a, b] of lines) group.add(new THREE.Line(new THREE.BufferGeometry().setFromPoints([new THREE.Vector3(...a), new THREE.Vector3(...b)]), rig));
  // boom, gaff, mainsail
  const sc = white ? '#eeeae2' : COL.sail;
  const boom = new THREE.Group(); boom.position.set(mastX, boomY, 0); group.add(boom);
  if (MM) { const bm = modelMesh('boom', 0.4); boom.add(bm); } else boom.add(new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.035, boomLen, 8).rotateZ(Math.PI / 2).translate(-boomLen / 2, 0, 0), woodM));
  const throatY = MM ? (MM.mastFoot + MM.mastLen * 0.71) - boomY : 2.6, gAng = MM ? 54 * Math.PI / 180 : 0.95;
  const throat = [0.06, throatY], peak = [0.06 - Math.cos(gAng) * (gaffLen - 0.1), throatY + Math.sin(gAng) * (gaffLen - 0.1)];
  const gaff = MM ? modelMesh('gaff', 0.4) : new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.03, gaffLen, 8).translate(0, gaffLen / 2, 0), woodM);
  if (MM) gaff.geometry = gaff.geometry.clone().rotateY(Math.PI); // the jaws must embrace the mast (they pointed aft)
  gaff.position.set(0, throatY, 0); gaff.rotation.z = Math.PI / 2 - gAng; gaff.castShadow = true; boom.add(gaff);
  const mc = [[0.07, 0.05], [-(boomLen - 0.12), 0.06], peak, throat], L = sailUVFrame(mc);
  const poly = mc.map((p) => toUV(L, p)), at = (x, y) => toUV(L, [x, y]);
  const lily = at(-1.15, throatY * 1.22), numHi = at(-1.05, throatY * 0.78), numLo = at(-1.05, throatY * 0.5);
  // the front face is seen from port, the back face from starboard; starboard number sits higher
  const portT = sailCanvas({ col: sc, logo: logo && !white, reef: true, poly, lx: lily[0], ly: lily[1], nx: numLo[0], ny: numLo[1], mirror: true });
  const stbdT = sailCanvas({ col: sc, logo: logo && !white, reef: true, poly, lx: lily[0], ly: lily[1], nx: numHi[0], ny: numHi[1], mirror: false });
  const main = sailMesh(mc, portT, stbdT, false); boom.add(main);
  // jib on the forestay
  const jibT = new THREE.Vector3(stem[0] - 0.04, stem[1] + 0.02, 0), jibH = new THREE.Vector3().lerpVectors(jibT, new THREE.Vector3(mastX + 0.04, mastTop - 0.1, 0), 0.97);
  const jt = sailCanvas({ col: sc, logo: false, reef: false });
  const jib = sailMesh(null, jt, jt, true); jib.userData.jib = { T: jibT, H: jibH, C0: new THREE.Vector3(MM ? 1.25 : 0.8, MM ? 0.95 : 0.92, 0) }; group.add(jib);
  // rudder on its raked hinge + centreboard on its pivot
  if (MM) {
    const ha = new THREE.Vector3(...MM.hinge[0]), hb = new THREE.Vector3(...MM.hinge[1]), hp = ha.clone().lerp(hb, 0.5);
    const rud = new THREE.Group(); rud.position.copy(hp); const rm = modelMesh('rudder', 0.42); rm.geometry = rm.geometry.clone().translate(-hp.x, -hp.y, -hp.z); rm.material = antifoulMaterial('rudder', hp.y); rud.add(rm); group.add(rud);
    parts.rud = rud; parts.rudAxis = hb.clone().sub(ha).normalize();
    { const p = rm.geometry.attributes.position; let k = 0; for (let i = 1; i < p.count; i++) if (p.getX(i) > p.getX(k)) k = i; parts.tillerTip = new THREE.Vector3(p.getX(k) - 0.06, p.getY(k), 0); } // hand grip, rudder-local
    const pv = new THREE.Vector3(...MM.pivot), brd = new THREE.Group(); brd.position.copy(pv);
    const bm = modelMesh('board', 0.5); bm.geometry = bm.geometry.clone().translate(-pv.x, -pv.y, -pv.z); bm.material = antifoulMaterial('board', pv.y); brd.add(bm); group.add(brd); parts.board = brd;
  } else {
    const rud = new THREE.Group(); rud.position.set(XS - 0.04, 0.32, 0); group.add(rud);
    const rb = new THREE.Shape([new THREE.Vector2(0, 0.15), new THREE.Vector2(-0.12, 0.15), new THREE.Vector2(-0.42, -0.25), new THREE.Vector2(-0.38, -0.75), new THREE.Vector2(0, -0.75)]);
    rud.add(add(new THREE.Mesh(new THREE.ExtrudeGeometry(rb, { depth: 0.03, bevelEnabled: false }).translate(0, 0, -0.015), new THREE.MeshStandardMaterial({ color: COL.hull, roughness: 0.42 }))));
    rud.add(add(new THREE.Mesh(new THREE.CylinderGeometry(0.02, 0.028, 1.2, 8).rotateZ(Math.PI / 2 + 0.12).translate(0.58, 0.2, 0), woodM)));
    parts.rud = rud; parts.rudAxis = new THREE.Vector3(0, 1, 0); parts.tillerTip = new THREE.Vector3(1.1, 0.3, 0);
  }
  if (crew) {
    const helm = person(srgb(0.95, 0.45, 0.08)); group.add(helm); helm.userData = { x: -1.6, s: 1 };
    const mate = person(srgb(0.95, 0.75, 0.1)); group.add(mate); mate.userData = { x: -0.25, s: 1 };
    parts.crew.push(helm, mate);
  }
  Object.assign(parts, { boom, main, jib, gaff });
  // telltales (verklikkers) on main and jib, both sides; only on your own boat (they teach trimming)
  if (logo) {
    const rg = new THREE.PlaneGeometry(0.28, 0.032, 6, 1).translate(0.14, 0, 0);
    parts.tells = [];
    for (const [sail, i, j] of [[main, 2, 4], [main, 2, 8], [jib, 3, 3], [jib, 3, 7]]) for (const s of [-1, 1]) {
      const m = new THREE.Mesh(rg, new THREE.MeshBasicMaterial({ color: s > 0 ? 0x2ecc40 : 0xff3b30, side: THREE.DoubleSide }));
      (sail === main ? boom : group).add(m); parts.tells.push({ m, sail, i, j, s, ph: Math.random() * 9 });
    }
  }
  return { group, parts };
}
// telltales: streaming aft when the sail is trimmed well; the windward one lifts and spins when the sail luffs
// (angle of attack too small), the leeward one when the sail is stalled (too big).
const _tp = new THREE.Vector3(), _tq = new THREE.Vector3(), _tu = new THREE.Vector3(), _tn = new THREE.Vector3(), _tm = new THREE.Vector3(), _tM = new THREE.Matrix4(), _tQ = new THREE.Quaternion(), _tE = new THREE.Euler();
function updateTelltales(P, st, t) {
  if (!P.tells) return;
  const vtx = (g, i, j, out) => out.fromBufferAttribute(g.attributes.position, j * (SAIL_NU + 1) + i);
  for (const T of P.tells) {
    const g = T.sail.geometry, isMain = T.sail === P.main;
    vtx(g, T.i, T.j, _tp); vtx(g, T.i + 1, T.j, _tq); vtx(g, T.i, T.j + 1, _tu); vtx(g, Math.round(SAIL_NU / 2), T.j, _tm);
    const chord = _tq.sub(_tp).normalize(), up = _tu.sub(_tp), n = _tn.crossVectors(chord, up).normalize();
    up.crossVectors(n, chord);
    const leeward = Math.sign(_tm.sub(_tp).dot(n)) || 1;            // the sail bulges to leeward
    const aoa = isMain ? st.aoa : st.jaoa, mode = isMain ? 'normal' : (st.jibMode || 'normal');
    // the 4-DOF physics says how the telltales stand ('luffing' | 'ok' | 'stalled'); otherwise from the angle of attack
    const tt = st.tt ? (isMain ? st.tt.mainLow : st.tt.jib) : null;
    const luff = mode === 'los' || (tt ? tt === 'luffing' : (aoa ?? 0.3) < 0.09), stall = tt ? tt === 'stalled' : (aoa ?? 0.3) > 0.45;
    const bad = (luff && T.s !== leeward) || (stall && T.s === leeward), k = t * 1.0 + T.ph;
    const lift = bad ? 0.5 + 0.6 * Math.sin(k * 11) : 0.04 * Math.sin(k * 23);
    const flap = bad ? T.s * (0.6 + 0.7 * Math.sin(k * 7)) : T.s * (0.15 + 0.08 * Math.sin(k * 19));
    _tM.makeBasis(chord, up, n); _tQ.setFromRotationMatrix(_tM).multiply(new THREE.Quaternion().setFromEuler(_tE.set(0, -flap, lift)));
    T.m.quaternion.copy(_tQ); T.m.position.copy(_tp).addScaledVector(n, T.s * 0.014);
  }
}
function poseBoat(P, st, t, animSails = true) {
  P.boom.rotation.y = st.boom;
  P.rud.setRotationFromAxisAngle(P.rudAxis, st.rudder * 0.6);
  if (P.board) P.board.rotation.z = -0.52 * (1 - (st.board ?? 1));
  const load = clamp(st.sailForce / 260, 0.15, 1);
  if (animSails) shapeSail(P.main, st.side, 0.06 + 0.2 * load * (1 - st.flap), st.flap, t);
  const jl = clamp((st.jibF ?? st.sailForce * 0.3) / 80, 0.15, 1), jf = st.jflap ?? st.flap;
  shapeJib(P.jib, st.jib, st.jside ?? st.side, animSails ? 0.04 + 0.17 * jl * (1 - jf) : 0.15, animSails ? jf * 1.3 : 0, t + 0.7);
  const vu = P.vane.userData; vu.vane.rotation.y = Math.atan2(-st.fr, st.fa) + Math.sin(t * 7) * 0.05; vu.flag.rotation.x = Math.sin(t * 11) * 0.12;
  const fm = Math.hypot(st.fa, st.fr) || 1;
  if (st.crewSide === undefined) st.crewSide = -(Math.sign(st.fr) || 1);
  if (Math.abs(st.fr) / fm > 0.35 && -Math.sign(st.fr) !== st.crewSide) st.crewSide = -Math.sign(st.fr);
  const windward = st.crewSide;
  for (const c of P.crew) {
    const d = windward - c.userData.s; c.userData.s += Math.sign(d) * Math.min(Math.abs(d), 0.045);
    const t2 = (c.userData.x - XS) / HL, w = hullHB(t2) - 0.16;
    c.position.set(c.userData.x, hullYS(t2) - 0.2, c.userData.s * w);
    c.rotation.set(c.userData.s * clamp(0.15 + Math.abs(st.heel) * 1.2, 0, 0.6), c.userData.s > 0 ? Math.PI / 2 : -Math.PI / 2, 0);
  }
}
