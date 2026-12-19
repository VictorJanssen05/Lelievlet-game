// ===================== HUD =====================
const BFT = [0.3, 1.6, 3.4, 5.5, 8.0, 10.8, 13.9, 17.2, 20.8, 24.5, 28.5, 32.7];
const bft = (v) => { const i = BFT.findIndex((t) => v < t); return i < 0 ? 12 : i; };
const flash = { text: '', until: 0 };
function flashTip(t) { flash.text = t; flash.until = performance.now() + 1800; }
function pointOfSail(twaDeg) {
  if (twaDeg < 32) return ['In de wind!', '#ff7b6b'];
  if (twaDeg < 70) return ['Aan de wind', '#fff'];
  if (twaDeg < 110) return ['Halve wind', '#fff'];
  if (twaDeg < 158) return ['Ruime wind', '#fff'];
  return ['Voor de wind', '#fff'];
}
let lastOut = { speed: 0, apparent: 0, gust: 1 };
// beginner tips: a short hint when something is clearly not right; each hint waits a while before it comes back
const tipSeen = {}; let tipNow = null;
function beginnerTip(twa) {
  if (!beginnerTips || me.mode !== 'boat') return '';
  const now = performance.now(), kn = lastOut.speed * 1.944;
  const rules = [
    ['nogo', twa < 32 && kn < 1.5, 'Je zit in de wind (de no-go zone, rood in het kompas). Stuur weg van de wind, of zet de fok even bak (F).'],
    ['heel', Math.abs(B.heel) > 0.45, 'Je helt veel. Vier de grootschoot een stukje (S) of stuur iets naar de wind toe.'],
    ['board', twa > 140 && input.board > 0.5 && kn > 1, 'Voor de wind kun je het zwaard ophalen (Z): minder weerstand, je gaat harder.'],
    ['boardup', twa < 80 && input.board < 0.5, 'Aan de wind moet het zwaard neer (Z), anders drijf je weg.'],
    ['luff', (B.aoa || 0) < 0.08 && twa > 40 && kn > 0.5, 'Het grootzeil killt (wappert). Trek de schoot aan (W) tot het stopt.'],
    ['slow', kn < 0.4 && twa > 45, 'Je ligt stil. Stuur halve wind (wind van opzij) en trek de schoten half aan.'],
  ];
  if (tipNow && now - tipNow.t < 5000) return tipNow.txt;
  for (const [id, cond, txt] of rules) if (cond && (!tipSeen[id] || now - tipSeen[id] > 45000)) { tipSeen[id] = now; tipNow = { t: now, txt }; return txt; }
  tipNow = null; return '';
}
function updateHUD() {
  const f = B.body.quaternion.vmult(new CANNON.Vec3(1, 0, 0));
  const hdg = (Math.atan2(f.x, -f.z) + Math.PI * 2) % (Math.PI * 2);
  const rel = Math.atan2(Math.sin(ENV.windFrom - hdg), Math.cos(ENV.windFrom - hdg)); const twa = Math.abs(rel) * 180 / Math.PI; // 0 = head to wind, 180 = dead downwind
  const fromPort = Math.sin(ENV.windFrom - hdg) < 0;
  const [pos, c] = pointOfSail(twa);
  $('spd').textContent = (lastOut.speed * 1.944).toFixed(1);
  $('pos').textContent = pos; $('pos').style.color = c;
  $('tack').textContent = `wind van ${fromPort ? 'bakboord' : 'stuurboord'}`;
  const ws = ENV.windSpeed * lastOut.gust;
  $('wind').textContent = `${bft(ws)} Bft · ${ws.toFixed(1)} m/s${lastOut.gust > 1.15 ? ' · vlaag!' : ''}`;
  const vxNow = lastOut.vx || 0;
  $('heel').textContent = `helling ${Math.abs(B.heel * 57.3).toFixed(0)}° · drift ${vxNow > 0.3 ? Math.abs((B.leeway || 0) * 57.3).toFixed(0) + '°' : '—'}`;
  $('board').textContent = (B.boardLoad || 0) > 1 && vxNow > 0.3 ? 'zwaard overtrokken: te weinig vaart, je drijft af' : '';
  let tip = '';
  if (B.capsized) tip = 'Omgeslagen! De boot wordt zo rechtgezet.';
  else if (B.onLand) tip = 'Aan de grond! Stuur van de kant af.' + (input.board > 0.5 ? ' Tip: haal het zwaard op (Z).' : '');
  else if (Math.abs(B.heel) > 0.6) tip = 'Je gaat bijna om!';
  else if (B.bumped) tip = 'Botsing! Stuur vrij.';
  else if ((polarOn || lesson.active) && B.trimHint && lastOut.speed > 0.3) tip = B.trimHint;
  if (!tip && !(flash.until > performance.now())) tip = beginnerTip(twa);
  if (!tip && flash.until > performance.now()) tip = flash.text;
  const foot = me.mode === 'foot';
  const flashing = flash.until > performance.now();
  if (me.mode === 'ride') tip = flashing ? flash.text : '';
  if (foot) tip = flashing ? flash.text : me.near ? 'Enter of ⛵-knop: instappen' : me.nearPeer ? `Enter of ⛵-knop: meevaren met ${peers.get(me.nearPeer)?.s?.n || 'deze zeiler'}` : me.swim ? 'Je zwemt. Zwem naar de kant, een steiger of je boot.' : me.nearBench >= 0 && me.bench < 0 ? (me.nearBench >= 1000 ? 'Enter: op de rand van de steiger zitten' : 'Enter: op het bankje zitten') : '';
  $('tip').textContent = tip; $('tip').style.opacity = tip ? 1 : 0;
  $('inBtn').textContent = foot ? '⛵ Instappen' : '🚶 Uitstappen';
  $('inBtn').classList.toggle('hidden', foot && !me.near && !me.nearPeer);
  if (foot && me.nearPeer && !me.near) $('inBtn').textContent = '⛵ Meevaren';
  $('spdUnit').textContent = foot ? 'km/u' : 'knopen';
  if (me.mode === 'ride') {
    const H = peers.get(me.ride); $('pos').textContent = `Meevaren met ${H?.s?.n || '…'}`; $('pos').style.color = '#fff';
    $('tack').textContent = 'Zij sturen, jij hangt uit'; $('heel').textContent = ''; $('board').textContent = '';
  }
  if (foot) {
    $('spd').textContent = (me.speed * 3.6).toFixed(1);
    $('pos').textContent = me.swim ? 'Zwemmen' : 'Aan wal'; $('pos').style.color = '#fff';
    $('tack').textContent = me.near ? 'Je boot ligt hier' : 'Loop naar je boot';
    $('heel').textContent = ''; $('board').textContent = '';
  }
  $('sheetKnob').style.top = `${input.sheet * 100}%`;
  $('jibKnob').style.top = `${input.jibSheet * 100}%`;
  $('rudderKnob').style.left = `${(B.rudder * 0.5 + 0.5) * 100}%`;
  const deg = Math.round((ENV.windFrom * 180 / Math.PI + 360) % 360);
  $('windDir').textContent = '🧭 ' + ['N', 'NO', 'O', 'ZO', 'Z', 'ZW', 'W', 'NW'][Math.round(deg / 45) % 8];
}
