// ===================== MINIMAP (lake, gusts, boats) =====================
const mm = $('minimap'), mg = mm.getContext('2d');
mm.onclick = () => mm.classList.toggle('big');
const MAP_R = 760; // metres from centre to edge
const mapBase = (() => { // pre-rendered land use + water
  const c = document.createElement('canvas'); c.width = c.height = 512; const g = c.getContext('2d'), img = g.createImageData(512, 512);
  const pal = [[46, 92, 128], [38, 70, 36], [72, 112, 52], [112, 110, 104], [150, 146, 130], [196, 180, 132], [170, 90, 60]];
  for (let j = 0; j < 512; j++) for (let i = 0; i < 512; i++) {
    const x = (i / 512 * 2 - 1) * MAP_R, z = (j / 512 * 2 - 1) * MAP_R, s = landSDF(x, z), l = s < 0 ? 0 : luAt(x, z), c0 = pal[l], k = (j * 512 + i) * 4;
    const edge = s < 0 ? clamp(1 + s / 25, 0, 1) * 0.25 : 0;
    img.data[k] = c0[0] + edge * 120; img.data[k + 1] = c0[1] + edge * 120; img.data[k + 2] = c0[2] + edge * 90; img.data[k + 3] = 255;
  }
  g.putImageData(img, 0, 0); return c;
})();
const GN = 96, gustCanvas = document.createElement('canvas'); gustCanvas.width = gustCanvas.height = GN;
const gctx = gustCanvas.getContext('2d'), gimg = gctx.createImageData(GN, GN);
function updateGustMap() {
  for (let j = 0; j < GN; j++) for (let i = 0; i < GN; i++) {
    const x = ((i + 0.5) / GN * 2 - 1) * MAP_R, z = ((j + 0.5) / GN * 2 - 1) * MAP_R, k = (j * GN + i) * 4;
    if (landSDF(x, z) > 0) { gimg.data[k + 3] = 0; continue; }
    const g = gustAt(x, z, ENV.time), d = clamp((g - 1) / 0.45, -1, 1);
    if (d > 0) { gimg.data[k] = 8; gimg.data[k + 1] = 18; gimg.data[k + 2] = 48; gimg.data[k + 3] = 200 * d; }
    else { gimg.data[k] = 215; gimg.data[k + 1] = 235; gimg.data[k + 2] = 245; gimg.data[k + 3] = -170 * d; }
  }
  gctx.putImageData(gimg, 0, 0);
  gctx.strokeStyle = 'rgba(255,255,255,0.55)'; gctx.lineWidth = 0.8;
  for (let j = 6; j < GN; j += 12) for (let i = 6; i < GN; i += 12) {
    const x = (i / GN * 2 - 1) * MAP_R, z = (j / GN * 2 - 1) * MAP_R; if (landSDF(x, z) > -15) continue;
    const w = windVecAt(x, z, ENV.time); gctx.beginPath(); gctx.moveTo(i - w.x * 3, j - w.z * 3); gctx.lineTo(i + w.x * 3, j + w.z * 3); gctx.lineTo(i + w.x * 3 - w.x * 1.6 - w.z * 1.2, j + w.z * 3 - w.z * 1.6 + w.x * 1.2); gctx.stroke();
  }
}
function drawMinimap() {
  const W = mm.width, s = W / (2 * MAP_R), o = W / 2, P = (x, z) => [o + x * s, o + z * s];
  mg.save(); mg.clearRect(0, 0, W, W);
  mg.beginPath(); mg.roundRect(0, 0, W, W, 28); mg.clip();
  mg.drawImage(mapBase, 0, 0, W, W);
  // smooth wind field over the water: darker = more wind, lighter = less; small arrows = local wind direction
  mg.drawImage(gustCanvas, 0, 0, W, W);
  // lesson buoys
  for (const b of lesson.buoys) { const [px, pz] = P(b.x, b.z); mg.fillStyle = '#ff7a1a'; mg.strokeStyle = '#fff'; mg.lineWidth = 2; mg.beginPath(); mg.arc(px, pz, 7, 0, 6.29); mg.fill(); mg.stroke(); }
  // other players
  for (const p of peers.values()) { if (!p.s) continue; const [px, pz] = P(p.s.x, p.s.z); mg.fillStyle = p.color || '#ffd23c'; mg.beginPath(); mg.arc(px, pz, 6, 0, 6.29); mg.fill(); }
  // me
  const bp = B.body.position, f = B.body.quaternion.vmult(new CANNON.Vec3(1, 0, 0));
  const [bx, bz] = P(bp.x, bp.z); mg.translate(bx, bz); mg.rotate(Math.atan2(f.z, f.x));
  mg.fillStyle = '#ff4a2e'; mg.strokeStyle = '#fff'; mg.lineWidth = 2.5; mg.beginPath(); mg.moveTo(14, 0); mg.lineTo(-10, -8); mg.lineTo(-10, 8); mg.closePath(); mg.fill(); mg.stroke();
  mg.setTransform(1, 0, 0, 1, 0, 0);
  if (me.mode === 'foot') { const [cx, cz] = P(me.x, me.z); mg.fillStyle = '#fff'; mg.strokeStyle = '#1d2b3a'; mg.lineWidth = 3; mg.beginPath(); mg.arc(cx, cz, 7, 0, 6.29); mg.fill(); mg.stroke(); }
  // wind arrow + north
  const wv = windVec(); mg.translate(W - 44, 44); mg.rotate(Math.atan2(wv.z, wv.x));
  mg.strokeStyle = '#fff'; mg.lineWidth = 5; mg.beginPath(); mg.moveTo(-22, 0); mg.lineTo(20, 0); mg.moveTo(8, -11); mg.lineTo(20, 0); mg.lineTo(8, 11); mg.stroke();
  mg.setTransform(1, 0, 0, 1, 0, 0);
  mg.fillStyle = '#fff'; mg.font = 'bold 26px system-ui'; mg.fillText('N', 18, 38);
  mg.restore();
}
