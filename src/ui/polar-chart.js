// ===================== POLAR DIAGRAM (button 📈 or key O) =====================
// Half polar for the current wind strength: how fast the boat can go on every course with good trim, where you are
// now, the target speed for your course and the best main sail angle of attack (which differs per course).
const pc = $('polar'), pg2 = pc.getContext('2d');
let polarOn = false;
// your own best speed per course (10 degree bins) and wind level, kept in localStorage lv_polar
let polarRec = {}; try { polarRec = JSON.parse(localStorage.getItem('lv_polar') || '{}') || {}; } catch (e) { polarRec = {}; }
let polarRecSave = 0;
function recordPolar(dt) {
  if (me.mode !== 'boat' || lastOut.speed < 0.3) return;
  const bin = Math.min(17, Math.floor(currentTWA() / 10)), key = windLevel, row = polarRec[key] || (polarRec[key] = []);
  if (!(row[bin] >= lastOut.speed)) row[bin] = +lastOut.speed.toFixed(2);
  if ((polarRecSave += dt) > 15) { polarRecSave = 0; try { localStorage.setItem('lv_polar', JSON.stringify(polarRec)); } catch (e) {} }
}
function togglePolar() { polarOn = !polarOn; pc.classList.toggle('hidden', !polarOn); if (polarOn) drawPolar(); }
function drawPolar() {
  if (!polarOn) return;
  const W = pc.width, H = pc.height, cx = 34, cy = H / 2, R = H / 2 - 26;
  const wind = ENV.windSpeed, vmax = Math.max(...POLAR.twa.map((a) => polarAt(a, wind).v)) * 1.944, scale = R / Math.ceil(vmax + 0.5);
  const P = (a, kn) => [cx + Math.sin(a * Math.PI / 180) * kn * scale, cy - Math.cos(a * Math.PI / 180) * kn * scale];
  pg2.clearRect(0, 0, W, H);
  pg2.fillStyle = 'rgba(18,28,38,0.6)'; pg2.beginPath(); pg2.roundRect(0, 0, W, H, 18); pg2.fill();
  // rings (knots) and angle lines
  pg2.strokeStyle = 'rgba(255,255,255,0.18)'; pg2.fillStyle = 'rgba(255,255,255,0.6)'; pg2.font = '15px system-ui'; pg2.lineWidth = 1.5;
  for (let k = 1; k <= Math.ceil(vmax + 0.5); k++) { pg2.beginPath(); pg2.arc(cx, cy, k * scale, -Math.PI / 2, Math.PI / 2); pg2.stroke(); pg2.fillText(k + '', cx + 4, cy - k * scale + 14); }
  for (let a = 0; a <= 180; a += 30) { const [x, y] = P(a, Math.ceil(vmax + 0.5)); pg2.beginPath(); pg2.moveTo(cx, cy); pg2.lineTo(x, y); pg2.stroke(); pg2.fillText(a + '°', x + (a === 0 || a === 180 ? -12 : 4), y + (a === 0 ? -6 : a === 180 ? 16 : 5)); }
  // no-go zone
  pg2.fillStyle = 'rgba(255,70,60,0.22)'; pg2.beginPath(); pg2.moveTo(cx, cy); pg2.arc(cx, cy, R, -Math.PI / 2, -Math.PI / 2 + 35 * Math.PI / 180); pg2.closePath(); pg2.fill();
  // the polar curve
  pg2.strokeStyle = '#7dff9a'; pg2.lineWidth = 3.5; pg2.beginPath();
  for (let a = 25; a <= 180; a += 2) { const [x, y] = P(a, polarAt(a, wind).v * 1.944); a === 25 ? pg2.moveTo(x, y) : pg2.lineTo(x, y); }
  pg2.stroke();
  // best upwind / downwind angles
  const best = polarBestVMG(wind);
  for (const [a, txt] of [[best.up, 'beste hoogte'], [best.down, 'beste voor de wind']]) { const [x, y] = P(a, polarAt(a, wind).v * 1.944); pg2.fillStyle = '#4fb3ff'; pg2.beginPath(); pg2.arc(x, y, 6, 0, 6.29); pg2.fill(); pg2.font = '600 14px system-ui'; pg2.fillText(`${txt} ${a}°`, x + 9, y + 5); }
  // your records on this wind level (orange dots)
  (polarRec[windLevel] || []).forEach((v, b) => { if (!v) return; const [x, y] = P(b * 10 + 5, v * 1.944); pg2.fillStyle = 'rgba(255,138,60,0.75)'; pg2.beginPath(); pg2.arc(x, y, 3.5, 0, 6.29); pg2.fill(); });
  // you, and the target for your course
  const twa = currentTWA(), tgt = polarAt(twa, wind), me = (lastOut.speed || 0) * 1.944;
  const [tx, ty] = P(twa, tgt.v * 1.944), [mx, my] = P(twa, me);
  pg2.strokeStyle = '#fff'; pg2.lineWidth = 2.5; pg2.beginPath(); pg2.arc(tx, ty, 8, 0, 6.29); pg2.stroke();
  pg2.fillStyle = '#ff8a3c'; pg2.beginPath(); pg2.arc(mx, my, 7, 0, 6.29); pg2.fill();
  // text
  const pct = tgt.v > 0.05 ? Math.round(me / (tgt.v * 1.944) * 100) : 0;
  pg2.fillStyle = '#fff'; pg2.font = '700 17px system-ui'; pg2.textAlign = 'right';
  pg2.fillText(`Polar · ${bft(wind)} Bft`, W - 14, 26);
  pg2.font = '600 15px system-ui';
  pg2.fillText(`koers ${Math.round(twa)}°`, W - 14, 52);
  pg2.fillText(`doel ${(tgt.v * 1.944).toFixed(1)} kn`, W - 14, 74);
  pg2.fillText(`jij ${me.toFixed(1)} kn${tgt.v > 0.05 ? ` (${pct}%)` : ''}`, W - 14, 96);
  pg2.fillStyle = '#7dff9a'; pg2.fillText(`beste invalshoek`, W - 14, 124); pg2.fillText(`groot ${Math.round(tgt.aoa)}°`, W - 14, 146);
  pg2.textAlign = 'left';
}
