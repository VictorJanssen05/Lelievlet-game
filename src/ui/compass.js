// ===================== COMPASS (top view: heading, wind, sails) =====================
const cv = $('compass'), cg = cv.getContext('2d');
const deg = (r) => ((r * 180 / Math.PI) % 360 + 360) % 360;
let aoaShown = 0, jaoaShown = 0, ceShown = 0.3, clrShown = 0.2, smoothLee = 0;
function drawCompass() {
  const W = cv.width, o = W / 2, R = W / 2 - 6;
  const f = B.body.quaternion.vmult(new CANNON.Vec3(1, 0, 0)), hdg = Math.atan2(f.x, -f.z);
  cg.clearRect(0, 0, W, W);
  cg.save(); cg.translate(o, o);
  cg.fillStyle = 'rgba(18,28,38,0.55)'; cg.beginPath(); cg.arc(0, 0, R, 0, 6.29); cg.fill();
  cg.strokeStyle = 'rgba(255,255,255,0.25)'; cg.lineWidth = 2; cg.stroke();
  // rotating card: boat always points up
  cg.save(); cg.rotate(-hdg);
  // no-go zone around the true wind
  const wf = ENV.windFrom, nz = 0.62;
  cg.fillStyle = 'rgba(255,70,60,0.22)'; cg.beginPath(); cg.moveTo(0, 0); cg.arc(0, 0, R - 4, wf - Math.PI / 2 - nz, wf - Math.PI / 2 + nz); cg.closePath(); cg.fill();
  for (let d = 0; d < 360; d += 10) {
    const a = d * Math.PI / 180, l = d % 30 ? 8 : 15;
    cg.strokeStyle = 'rgba(255,255,255,0.7)'; cg.lineWidth = d % 90 ? 2 : 3.5;
    cg.beginPath(); cg.moveTo(Math.sin(a) * (R - 4), -Math.cos(a) * (R - 4)); cg.lineTo(Math.sin(a) * (R - 4 - l), -Math.cos(a) * (R - 4 - l)); cg.stroke();
  }
  cg.fillStyle = '#fff'; cg.font = 'bold 26px system-ui'; cg.textAlign = 'center'; cg.textBaseline = 'middle';
  for (const [t, d] of [['N', 0], ['O', 90], ['Z', 180], ['W', 270]]) { const a = d * Math.PI / 180; cg.save(); cg.translate(Math.sin(a) * (R - 34), -Math.cos(a) * (R - 34)); cg.rotate(a); cg.fillStyle = d ? '#fff' : '#ff6b5a'; cg.fillText(t, 0, 0); cg.restore(); }
  // true wind arrow (blue): sits on the side the wind comes from and points at the boat
  cg.save(); cg.rotate(wf); cg.fillStyle = '#4fb3ff'; cg.strokeStyle = '#0b2540'; cg.lineWidth = 2;
  cg.beginPath(); cg.moveTo(0, -R + 66); cg.lineTo(-14, -R + 40); cg.lineTo(-5, -R + 40); cg.lineTo(-5, -R + 8); cg.lineTo(5, -R + 8); cg.lineTo(5, -R + 40); cg.lineTo(14, -R + 40); cg.closePath(); cg.fill(); cg.stroke();
  cg.restore();
  cg.restore();
  // boat top view (from the hull stations), bow up
  const sc = (R * 0.92) / HL;
  cg.save(); cg.scale(sc, sc);
  cg.beginPath();
  for (let i = 0; i <= 30; i++) { const t = i / 30; cg.lineTo(hullHB(t), -(XS + t * HL - 0.1)); }
  for (let i = 30; i >= 0; i--) { const t = i / 30; cg.lineTo(-hullHB(t), -(XS + t * HL - 0.1)); }
  cg.closePath(); cg.fillStyle = '#e6d2a6'; cg.fill(); cg.lineWidth = 0.09; cg.strokeStyle = '#7a1e26'; cg.stroke();
  const my = -(BOAT.mastX - 0.1);
  // boom (main) as a curved sail on the leeward side
  const bl = MM ? MM.boomLen - 0.1 : 2.7, bx = Math.sin(B.boom) * bl, by = my + Math.cos(B.boom) * bl;
  const cmb = (0.12 + 0.25 * clamp(B.sailForce / 260, 0, 1)) * B.side;
  cg.strokeStyle = '#c0392b'; cg.lineWidth = 0.16; cg.lineCap = 'round';
  cg.beginPath(); cg.moveTo(0, my); cg.quadraticCurveTo(bx / 2 + Math.cos(B.boom) * cmb, (my + by) / 2 - Math.sin(B.boom) * cmb, bx, by); cg.stroke();
  cg.strokeStyle = '#8a5a2e'; cg.lineWidth = 0.07; cg.beginPath(); cg.moveTo(0, my); cg.lineTo(bx, by); cg.stroke();
  // jib from the stem
  const sy = -((MM ? MM.stem[0] : 2.42) - 0.1), jl = 1.8, jx = Math.sin(B.jib) * jl, jy = sy + Math.cos(B.jib) * jl;
  cg.strokeStyle = '#e0533f'; cg.lineWidth = 0.12; cg.beginPath(); cg.moveTo(0, sy); cg.quadraticCurveTo(jx / 2 + Math.cos(B.jib) * cmb * 0.8, (sy + jy) / 2 - Math.sin(B.jib) * cmb * 0.8, jx, jy); cg.stroke();
  cg.fillStyle = '#3a2a1a'; cg.beginPath(); cg.arc(0, my, 0.1, 0, 6.29); cg.fill();
  // drukkingspunt (D, sails) and lateraalpunt (L, under water) along the boat
  ceShown = lerp(ceShown, clamp(B.ce ?? 0.3, -1.6, 2.4), 0.05); clrShown = lerp(clrShown, clamp(B.clr ?? 0.2, -1.6, 2.4), 0.05);
  const mark = (x, col, txt) => { const yy = -(x - 0.1); cg.fillStyle = col; cg.beginPath(); cg.arc(0, yy, 0.3, 0, 6.29); cg.fill(); cg.fillStyle = '#fff'; cg.font = 'bold 0.4px system-ui'; cg.textAlign = 'center'; cg.textBaseline = 'middle'; cg.fillText(txt, 0, yy + 0.01); };
  mark(clrShown, (B.boardLoad || 0) > 1 && (lastOut.vx || 0) > 0.3 ? '#ff4a3a' : '#2f7de1', 'L'); mark(ceShown, '#e07b1f', 'D');
  // track over ground vs heading: the leeway
  const lw = smoothLee = lerp(smoothLee, (lastOut.vx || 0) > 0.3 ? B.leeway || 0 : 0, 0.05);
  cg.strokeStyle = 'rgba(255,255,255,0.8)'; cg.lineWidth = 0.06; cg.setLineDash([0.18, 0.12]); cg.beginPath(); cg.moveTo(0, 0); cg.lineTo(Math.sin(lw) * 3.6, -Math.cos(lw) * 3.6); cg.stroke(); cg.setLineDash([]);
  cg.restore();
  // apparent wind (yellow), relative to the boat
  const am = Math.hypot(B.fa, B.fr) || 1, aa = Math.atan2(-B.fr, -B.fa); // direction it comes from, boat frame (0 = bow)
  cg.save(); cg.rotate(aa); cg.strokeStyle = '#ffd23c'; cg.lineWidth = 4; cg.beginPath(); cg.moveTo(0, -R + 40); cg.lineTo(0, -R + 82); cg.moveTo(-8, -R + 70); cg.lineTo(0, -R + 82); cg.lineTo(8, -R + 70); cg.stroke(); cg.restore();
  // heading + angle of attack
  cg.fillStyle = '#fff'; cg.font = 'bold 24px system-ui'; cg.textAlign = 'center';
  cg.fillText(Math.round(deg(hdg)).toString().padStart(3, '0') + '°', 0, -R + 22 + 0);
  aoaShown = lerp(aoaShown, B.aoa, 0.04); jaoaShown = lerp(jaoaShown, B.jaoa || 0, 0.04); const aoa = Math.round(aoaShown * 57.3), jaoa = Math.round(jaoaShown * 57.3);
  // the best angle of attack depends on the course: ~15-20 deg close-hauled, ~20-25 reaching, stalled (large) downwind
  const best = polarAt(currentTWA(), ENV.windSpeed), tol = best.aoa > 40 ? 18 : best.aoa > 24 ? 8 : 5, d = aoa - best.aoa;
  const downwindOk = best.aoa > 40 && input.sheet > 0.92; // fully eased downwind is right even if the angle cannot get bigger
  cg.font = '600 19px system-ui'; cg.fillStyle = Math.abs(d) <= tol || downwindOk ? '#7dff9a' : d < 0 ? '#ffb347' : '#ffd23c';
  cg.fillText(`groot ${aoa}° (best ${Math.round(best.aoa)}°) · fok ${input.jibMode === 'normal' ? jaoa + '°' : input.jibMode}`, 0, R - 18);
  B.trimHint = Math.abs(d) <= tol || downwindOk ? '' : d < 0 ? 'Grootzeil killt: trek de schoot iets aan.' : 'Grootzeil overtrokken: vier de schoot iets.';
  cg.font = '600 15px system-ui'; cg.textAlign = 'left';
  cg.fillStyle = '#4fb3ff'; cg.fillText('■ wind', -R + 8, -R + 14);
  cg.fillStyle = '#ffd23c'; cg.textAlign = 'right'; cg.fillText('schijnbaar ■', R - 8, -R + 14);
  cg.restore();
}
