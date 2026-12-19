// ===================== LESSONS: learn to sail step by step (button 🎓 or key L) =====================
// Every lesson has steps that tick off by themselves (checked every frame from the boat's state) and tips.
// Buoys are placed relative to the boat and the wind, always in open water. Results are kept in localStorage lv_lessen.
const lesson = { active: null, step: 0, t: 0, hold: 0, tacks: 0, jibes: 0, side: 0, buoys: [], done: {} };
try { lesson.done = JSON.parse(localStorage.getItem('lv_lessen') || '{}') || {}; } catch (e) { lesson.done = {}; }
// logbook: kept always while you sail (shown in the lessons menu), saved every 10 s
const logbook = { m: 0, max: 0, tacks: 0, jibes: 0, caps: 0, side: 0, wasCap: false, save: 0 };
try { Object.assign(logbook, JSON.parse(localStorage.getItem('lv_log') || '{}')); } catch (e) {}

// ---- badges (insignes): earned once, kept in localStorage lv_insignes
let badges = {}; try { badges = JSON.parse(localStorage.getItem('lv_insignes') || '{}') || {}; } catch (e) { badges = {}; }
const BADGES = [
  ['overstag', '⛵', 'Eerste overstag', () => logbook.tacks >= 1],
  ['gijp', '↪️', 'Eerste gijp', () => logbook.jibes >= 1],
  ['km1', '🧭', '1 km gezeild', () => logbook.m >= 1000],
  ['km10', '🗺️', '10 km gezeild', () => logbook.m >= 10000],
  ['snel', '💨', 'Harder dan 4 knopen', () => logbook.max >= 4],
  ['om', '💦', 'Omgeslagen (en weer rechtop)', () => logbook.caps >= 1],
  ['lessen3', '🎓', '3 lessen gehaald', () => Object.keys(lesson.done).filter((k) => k !== 'wedstrijd').length >= 3],
  ['lessen', '🏅', 'Alle lessen gehaald', () => LESSONS.filter((L) => !L.race).every((L) => lesson.done[L.id] !== undefined)],
  ['redder', '🛟', 'Man over boord gered', () => lesson.done.mob !== undefined],
  ['wedstrijd', '🏁', 'Wedstrijd binnen 5 minuten', () => lesson.done.wedstrijd !== undefined && lesson.done.wedstrijd < 300],
  ['avond', '🌇', 'Zeilen bij zonsondergang', () => timeOfDay === 'avond' && me.mode === 'boat' && lastOut.speed > 1],
  ['regen', '🌧️', 'Zeilen in de regen', () => weather === 'regen' && me.mode === 'boat' && lastOut.speed > 1],
];
let badgeCheck = 0;
function checkBadges(dt) {
  if ((badgeCheck += dt) < 1) return; badgeCheck = 0;
  for (const [id, icon, name, ok] of BADGES) if (!badges[id] && ok()) {
    badges[id] = Date.now(); try { localStorage.setItem('lv_insignes', JSON.stringify(badges)); } catch (e) {}
    flashTip(`${icon} Insigne verdiend: ${name}!`); sfx('wood', 1.2);
  }
}
// ---- buoys
const buoyMat = new THREE.MeshStandardMaterial({ color: 0xff7a1a, roughness: 0.45 }), buoyFlag = new THREE.MeshLambertMaterial({ color: 0xffe14d, side: THREE.DoubleSide });
const BUOY_FLAGS = [0xffe14d, 0x4dd2ff, 0xffffff];
function makeBuoy(x, z, n = 0) {
  const g = new THREE.Group();
  const ball = new THREE.Mesh(new THREE.SphereGeometry(0.55, 18, 12), buoyMat); ball.castShadow = true; g.add(ball);
  g.add(new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.03, 1.6).translate(0, 1.2, 0), new THREE.MeshLambertMaterial({ color: 0x333333 })));
  const flag = new THREE.Mesh(new THREE.PlaneGeometry(0.6, 0.38).translate(0.3, 1.8, 0), n ? new THREE.MeshLambertMaterial({ color: BUOY_FLAGS[n % 3], side: THREE.DoubleSide }) : buoyFlag); g.add(flag);
  g.position.set(x, 0, z); scene.add(g);
  return { g, x, z };
}
function clearBuoys() { for (const b of lesson.buoys) scene.remove(b.g); lesson.buoys = []; }
function updateBuoys() { for (const b of lesson.buoys) { b.g.position.y = waterHeight(b.x, b.z, ENV.time) - 0.15; b.g.rotation.y = -ENV.windFrom; } }
function openWaterPoint(x0, z0, brg, dist) { // a point at compass bearing brg, shortened/turned until it is well clear of the shore
  for (let k = 0; k < 24; k++) {
    const d = dist * (1 - Math.floor(k / 6) * 0.2), b = brg + (k % 6 === 0 ? 0 : (k % 2 ? 1 : -1) * Math.ceil((k % 6) / 2) * 0.25);
    const x = x0 + Math.sin(b) * d, z = z0 - Math.cos(b) * d;
    let ok = landSDF(x, z) < -30; for (let s = 0.2; s < 1 && ok; s += 0.2) ok = landSDF(x0 + (x - x0) * s, z0 + (z - z0) * s) < -6;
    if (ok) return [x, z];
  }
  return null;
}

// ---- what the checks need
function boatState() {
  const f = B.body.quaternion.vmult(new CANNON.Vec3(1, 0, 0)), hdg = Math.atan2(f.x, -f.z);
  const rel = Math.atan2(Math.sin(ENV.windFrom - hdg), Math.cos(ENV.windFrom - hdg)); // + = wind from starboard
  return { hdg, twa: Math.abs(rel) * 57.3, side: Math.sign(rel), kn: lastOut.speed * 1.944, p: B.body.position };
}
const nearBuoy = (s, r = 10) => lesson.buoys.some((b) => Math.hypot(b.x - s.p.x, b.z - s.p.z) < r);
const nearBuoyN = (s, i, r = 12) => !!lesson.buoys[i] && Math.hypot(lesson.buoys[i].x - s.p.x, lesson.buoys[i].z - s.p.z) < r;
function nearestJetty(x, z) { let best = null, bd = 1e9; for (const s of PIERS) { const d = Math.hypot(s[2] - x, s[3] - z); if (d < bd) { bd = d; best = s; } } return best; }
function distToJetties(x, z) {
  let bd = 1e9;
  for (const s of PIERS) { const dx = s[2] - s[0], dz = s[3] - s[1], l2 = dx * dx + dz * dz, t = clamp(((x - s[0]) * dx + (z - s[1]) * dz) / l2, 0, 1); bd = Math.min(bd, Math.hypot(x - s[0] - dx * t, z - s[1] - dz * t) - s[4]); }
  return bd;
}
const trimOk = () => { const best = polarAt(currentTWA(), ENV.windSpeed), d = B.aoa * 57.3 - best.aoa; return Math.abs(d) <= (best.aoa > 40 ? 18 : best.aoa > 24 ? 8 : 5) || (best.aoa > 40 && input.sheet > 0.92); };
// "hold": the condition must be true for `sec` seconds in a row
function held(cond, sec, dt) { lesson.hold = cond ? lesson.hold + dt : 0; return lesson.hold >= sec; }

// ---- the lessons: setup() places buoys; steps[i].ok(state, dt) ticks the step off
const LESSONS = [
  { id: 'halvewind', title: 'Halve wind varen', intro: 'De wind komt van opzij. Dit is de makkelijkste en vaak de snelste koers.',
    tip: 'Halve wind: schoot ongeveer half gevierd. Groen in het kompas = goed. Verklikkers moeten allebei netjes naar achteren wapperen.',
    setup(s) { const b = [s.hdg, ENV.windFrom + Math.PI / 2, ENV.windFrom - Math.PI / 2].slice(1).sort((a, c) => Math.abs(Math.sin((a - s.hdg) / 2)) - Math.abs(Math.sin((c - s.hdg) / 2)))[0]; return [openWaterPoint(s.p.x, s.p.z, b, 140)]; },
    steps: [
      { txt: 'Stuur dwars op de wind (halve wind, 70–110°)', ok: (s, dt) => held(s.twa > 70 && s.twa < 110, 2, dt) },
      { txt: 'Zet het grootzeil goed: groen in het kompas, 3 seconden', ok: (s, dt) => held(s.twa > 60 && s.twa < 120 && trimOk(), 3, dt) },
      { txt: 'Vaar naar de oranje boei', ok: (s) => nearBuoy(s) },
    ] },
  { id: 'overstag', title: 'Overstag gaan', intro: 'Bij overstag draai je met de boeg (de voorkant) door de wind naar de andere kant.',
    tip: 'Stuur rustig maar door. Blijf je in de wind hangen? Zet de fok even bak (F) en zet hem daarna weer los (F).',
    steps: [
      { txt: 'Vaar aan de wind (40–60°), 3 seconden', ok: (s, dt) => held(s.twa > 38 && s.twa < 62 && s.kn > 1.2, 3, dt) },
      { txt: 'Ga overstag: stuur met de boeg door de wind', ok: () => lesson.tacks > 0 },
      { txt: 'Vaar weer aan de wind, nu op de andere boeg', ok: (s, dt) => held(s.twa > 38 && s.twa < 65 && s.kn > 0.8, 3, dt) },
    ] },
  { id: 'gijpen', title: 'Gijpen', intro: 'Bij gijpen draai je met de achterkant door de wind. De giek slaat dan naar de andere kant: let op je hoofd!',
    tip: 'Trek de schoot eerst wat aan (W), stuur dan rustig door. Daarna weer vieren (S).',
    steps: [
      { txt: 'Vaar ruime wind (120–165°), 3 seconden', ok: (s, dt) => held(s.twa > 120 && s.twa < 168, 3, dt) },
      { txt: 'Gijp: stuur met de achterkant door de wind', ok: () => lesson.jibes > 0 },
      { txt: 'Vaar weer ruim, op de andere boeg', ok: (s, dt) => held(s.twa > 115 && s.twa < 168, 3, dt) },
    ] },
  { id: 'kruisen', title: 'Kruisen naar een boei', intro: 'De boei ligt tegen de wind in. Recht ernaartoe kan niet: je zigzagt aan de wind (kruisen).',
    tip: 'Vaar zo hoog als goed gaat (kijk naar "beste hoogte" in het polardiagram, O) en ga overstag als de boei recht opzij ligt.',
    setup(s) { return [openWaterPoint(s.p.x, s.p.z, ENV.windFrom, 150)]; },
    steps: [
      { txt: 'Ga minstens twee keer overstag', ok: () => lesson.tacks >= 2 },
      { txt: 'Vaar naar de oranje boei', ok: (s) => nearBuoy(s, 12) },
    ] },
  { id: 'bijliggen', title: 'Bijliggen', intro: 'Bijliggen is stil blijven liggen zonder te ankeren: handig om even te pauzeren of iemand op te pikken.',
    tip: 'De fok bak duwt de boeg van de wind af, het roer naar de wind toe en het gevierde grootzeil trekken hem terug. Samen lig je bijna stil. Houd A of D ingedrukt (of de roerschuif opzij).',
    steps: [
      { txt: 'Zet de fok bak (F)', ok: () => input.jibMode === 'bak' },
      { txt: 'Vier het grootzeil helemaal (S)', ok: () => input.jibMode === 'bak' && input.sheet > 0.85 },
      { txt: 'Stuur naar de wind toe en houd het roer daar vast', ok: (s, dt) => held(input.jibMode === 'bak' && input.rudder * s.side > 0.5, 1, dt) },
      { txt: 'Lig 8 seconden bijna stil (minder dan 1,2 knoop)', ok: (s, dt) => held(input.jibMode === 'bak' && s.kn < 1.2, 8, dt) },
    ] },
  { id: 'mob', title: 'Man over boord', intro: 'Er is iemand overboord gevallen! Draai zo snel mogelijk terug en lig stil naast de drenkeling.',
    tip: 'Hou de drenkeling in het oog. Draai terug (overstag of gijpen), vaar het laatste stuk aan de wind en vier de schoten om af te remmen.',
    start(s) { // a swimmer 25 m behind the boat
      const b = s.hdg + Math.PI, p = openWaterPoint(s.p.x, s.p.z, b, 25) || [s.p.x - Math.sin(s.hdg) * 25, s.p.z + Math.cos(s.hdg) * 25];
      const S = makeSailor(randomLook()); S.group.position.set(p[0], 0, p[1]); scene.add(S.group); lesson.swimmer = { S, x: p[0], z: p[1] };
      lesson.buoys.push(makeBuoy(p[0] + 1.5, p[1] + 1.5)); // the life ring that was thrown
    },
    steps: [
      { txt: 'Draai terug naar de drenkeling', ok: (s) => lesson.swimmer && Math.hypot(lesson.swimmer.x - s.p.x, lesson.swimmer.z - s.p.z) < 15 },
      { txt: 'Lig stil naast de drenkeling: binnen 3 m en minder dan 1 knoop', ok: (s, dt) => held(lesson.swimmer && Math.hypot(lesson.swimmer.x - s.p.x, lesson.swimmer.z - s.p.z) < 3.5 && s.kn < 1, 1, dt) },
    ] },
  { id: 'wedstrijd', title: 'Wedstrijd: rondje om de boeien', race: true, intro: 'Een rondje langs drie boeien, zo snel als je kunt: eerst tegen de wind in, dan halve wind, dan terug naar de start.',
    tip: 'Kruis naar boei 1 (beste hoogte in het polardiagram), zet de schoten goed op elke koers en kies de vlagen (donkere plekken op het water).',
    setup(s) {
      const p1 = openWaterPoint(s.p.x, s.p.z, ENV.windFrom, 200); if (!p1) return [null];
      const p2 = openWaterPoint(p1[0], p1[1], ENV.windFrom + 2.3 * (Math.sin(ENV.windFrom - s.hdg) > 0 ? -1 : 1), 160) || openWaterPoint(p1[0], p1[1], ENV.windFrom - 2.3, 160);
      return [p1, p2, [s.p.x, s.p.z]];
    },
    steps: [
      { txt: 'Boei 1, gele vlag (tegen de wind in)', ok: (s) => nearBuoyN(s, 0) },
      { txt: 'Boei 2, blauwe vlag', ok: (s) => nearBuoyN(s, 1) },
      { txt: 'Finish bij boei 3, witte vlag (de start)', ok: (s) => nearBuoyN(s, 2) },
    ] },
  { id: 'aanleggen', title: 'Aanleggen', intro: 'Terug naar de steiger, en zo langzaam aankomen dat je zonder klap stilligt.',
    tip: 'Vaar het laatste stuk aan de wind (of schiet op in de wind) en vier de schoten: dan rem je af. Te hard? Draai nog een rondje.',
    setup(s) { const j = nearestJetty(s.p.x, s.p.z); return j ? [[j[2] + (j[2] - j[0]) / Math.hypot(j[2] - j[0], j[3] - j[1]) * 6, j[3] + (j[3] - j[1]) / Math.hypot(j[2] - j[0], j[3] - j[1]) * 6]] : []; },
    steps: [
      { txt: 'Vaar naar de steigers (de boei ligt bij de kop)', ok: (s) => distToJetties(s.p.x, s.p.z) < 30 },
      { txt: 'Kom langzaam aan: binnen 3 m van een steiger en minder dan 1 knoop', ok: (s, dt) => held(distToJetties(s.p.x, s.p.z) < 3 && s.kn < 1 && !B.bumped, 1.5, dt) },
      { txt: 'Stap uit op de steiger (Enter)', ok: () => me.mode === 'foot' && onPier(me.x, me.z) },
    ] },
];

function startLesson(i) {
  const L = LESSONS[i]; closeLessonMenu();
  if (me.mode !== 'boat') { flashTip('Stap eerst in je boot (Enter bij je boot), dan kan de les beginnen.'); return; }
  clearBuoys();
  const s = boatState();
  if (L.start) L.start(s);
  if (L.setup) for (const p of L.setup(s)) { if (p) lesson.buoys.push(makeBuoy(p[0], p[1], lesson.buoys.length)); else { flashTip('Hier is te weinig ruimte. Vaar eerst wat verder het meer op.'); return; } }
  Object.assign(lesson, { active: L, step: 0, t: 0, hold: 0, tacks: 0, jibes: 0, side: s.side, finished: false });
  document.body.classList.add('lesson'); renderLesson();
}
function stopLesson() { lesson.active = null; clearBuoys(); if (lesson.swimmer) { scene.remove(lesson.swimmer.S.group); lesson.swimmer = null; } document.body.classList.remove('lesson'); $('lessonCard').classList.add('hidden'); }
function updateLesson(dt) {
  // logbook (always, while you are at the helm)
  if (me.mode === 'boat') {
    const s0 = boatState(); logbook.m += lastOut.speed * dt; logbook.max = Math.max(logbook.max, s0.kn);
    if (s0.twa > 15 && s0.twa < 165) { if (logbook.side && s0.side !== logbook.side) { if (s0.twa < 90) logbook.tacks++; else logbook.jibes++; } logbook.side = s0.side; }
    if (B.capsized && !logbook.wasCap) logbook.caps++; logbook.wasCap = !!B.capsized;
    if ((logbook.save += dt) > 10) { logbook.save = 0; try { const { side, wasCap, save, ...keep } = logbook; void side; void wasCap; void save; localStorage.setItem('lv_log', JSON.stringify(keep)); } catch (e) {} }
  }
  checkBadges(dt);
  if (lesson.swimmer) { const W = lesson.swimmer; W.S.group.position.y = waterHeight(W.x, W.z, ENV.time) - 0.3; W.S.group.rotation.y = simT * 0.3; W.S.pose({ mode: 'swim', phase: simT * 3, t: simT }); }
  if (!lesson.active) return;
  updateBuoys();
  const L = lesson.active, s = boatState(); lesson.t += dt;
  // count tacks and jibes: the wind changes side (only when clearly on one side, to ignore wobbling)
  if (s.twa > 15 && s.twa < 165) { if (lesson.side && s.side !== lesson.side) { if (s.twa < 90) lesson.tacks++; else lesson.jibes++; } lesson.side = s.side; }
  if (L.race && Math.floor(lesson.t) !== Math.floor(lesson.t - dt)) renderLesson(); // stopwatch
  const st = L.steps[lesson.step];
  if (st && st.ok(s, dt)) { lesson.step++; lesson.hold = 0; sfx('wood', 0.8); renderLesson(); }
  if (lesson.step >= L.steps.length && !lesson.finished) {
    lesson.finished = true;
    const sec = Math.round(lesson.t), prev = lesson.done[L.id];
    lesson.done[L.id] = prev ? Math.min(prev, sec) : sec; try { localStorage.setItem('lv_lessen', JSON.stringify(lesson.done)); } catch (e) {}
    flashTip(`Gelukt: ${L.title}! (${sec} s)`); renderLesson(true);
    setTimeout(() => { lesson.finished = false; stopLesson(); }, 4500);
  }
}
function renderLesson(win) {
  const L = lesson.active; if (!L) return;
  $('lessonCard').classList.remove('hidden');
  $('lessonCard').innerHTML = `<div class="ls-head">🎓 ${L.title}<button class="glass ls-x" id="lsStop">✕</button></div>
    <div class="ls-intro">${L.intro}</div>${L.race ? `<div class="ls-clock">⏱ ${Math.floor(lesson.t / 60)}:${String(Math.floor(lesson.t % 60)).padStart(2, '0')}${lesson.done[L.id] ? ` · beste ${Math.floor(lesson.done[L.id] / 60)}:${String(lesson.done[L.id] % 60).padStart(2, '0')}` : ''}</div>` : ''}
    <ol>${L.steps.map((st, i) => `<li class="${i < lesson.step ? 'ok' : i === lesson.step ? 'now' : ''}">${i < lesson.step ? '✔ ' : ''}${st.txt}</li>`).join('')}</ol>
    <div class="ls-tip">${win ? '🎉 Gelukt! Goed gedaan.' : '💡 ' + L.tip}</div>`;
  $('lsStop').onclick = stopLesson;
}
function openLessonMenu() {
  $('lessonList').innerHTML = LESSONS.map((L, i) => `<button class="glass ls-pick" data-i="${i}"><b>${i + 1}. ${L.title}</b>${lesson.done[L.id] ? ` <span class="ls-done">✔ ${lesson.done[L.id]} s</span>` : ''}<br><small>${L.intro}</small></button>`).join('');
  const lg = logbook;
  $('lessonList').insertAdjacentHTML('beforeend', `<div class="ls-log">📒 <b>Logboek</b>: ${(lg.m / 1000).toFixed(1).replace('.', ',')} km gezeild · hoogste snelheid ${lg.max.toFixed(1).replace('.', ',')} kn · ${lg.tacks}× overstag · ${lg.jibes}× gijp · ${lg.caps}× omgeslagen</div>`);
  $('lessonList').insertAdjacentHTML('beforeend', `<div class="ls-log">🎖️ <b>Insignes</b> (${Object.keys(badges).length}/${BADGES.length}):<div class="ls-badges">${BADGES.map(([id, icon, name]) => `<span class="ls-badge${badges[id] ? ' on' : ''}" title="${name}">${icon}<small>${name}</small></span>`).join('')}</div></div>`);
  $('lessons').classList.remove('hidden');
}
function closeLessonMenu() { $('lessons').classList.add('hidden'); }
$('lessonList').addEventListener('click', (e) => { const b = e.target.closest('[data-i]'); if (b) startLesson(+b.dataset.i); });
$('lessonClose').onclick = closeLessonMenu;
$('lessonBtn').onclick = () => ($('lessons').classList.contains('hidden') ? openLessonMenu() : closeLessonMenu());
