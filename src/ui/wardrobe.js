// ===================== "JOUW ZEILER": choose how your sailor looks =====================
// Panel with tabs; every choice is applied to the figure on the jetty at once and saved (localStorage lv_look).
// The camera zooms in on the sailor (no extra 3D view). Opens by itself the first time, later via 👕 or P.
let wardrobeOpen = false;
const wr = { tab: 'gezicht', undo: [], cam: null };
const WR_TABS = [['gezicht', 'Gezicht'], ['haar', 'Haar'], ['hoofd', 'Hoofd'], ['kleding', 'Kleding'], ['scouting', 'Scouting'], ['naam', 'Naam']];
const WR_NAMES = { kort: 'Kort', lang: 'Lang', staart: 'Staart', krullen: 'Krullen', knot: 'Knot', kaal: 'Kaal', geen: 'Geen', pet: 'Pet', muts: 'Muts', zonnehoed: 'Zonnehoed', pony: 'Pony', stekels: 'Stekeltjes', scoutshoed: 'Scoutshoed' };
function hasSavedLook() { try { return localStorage.getItem('lv_look') !== null; } catch (e) { return true; } }
function saveLook() { try { localStorage.setItem('lv_look', JSON.stringify(sailor.look)); } catch (e) {} }

function wrSwatches(key, list, cur, label) {
  return `<div class="wr-label">${label}</div><div class="wr-row">` + list.map((c, i) =>
    `<button class="sw${i === cur ? ' on' : ''}" style="background:${c}" data-k="${key}" data-v="${i}" aria-label="${label} ${i + 1}"></button>`).join('') + '</div>';
}
function wrChoices(key, list, cur, label) {
  return `<div class="wr-label">${label}</div><div class="wr-row">` + list.map((n, i) =>
    `<button class="glass wr-pick${i === cur ? ' on' : ''}" data-k="${key}" data-v="${i}">${WR_NAMES[n] || n}</button>`).join('') + '</div>';
}
function renderWardrobe() {
  const l = sailor.look;
  $('wrTabs').innerHTML = WR_TABS.map(([k, n]) => `<button class="glass wr-tab${k === wr.tab ? ' on' : ''}" data-tab="${k}">${n}</button>`).join('');
  let h = '';
  if (wr.tab === 'gezicht') h = wrSwatches('skin', LOOK_SKIN, l.skin, 'Huidskleur');
  if (wr.tab === 'haar') h = wrChoices('hair', LOOK_HAIR, l.hair, 'Kapsel') + wrSwatches('hairCol', LOOK_HAIRCOL, l.hairCol, 'Haarkleur');
  if (wr.tab === 'hoofd') h = wrChoices('hat', LOOK_HAT, l.hat, 'Op je hoofd') + (LOOK_HAT[l.hat] === 'geen' ? '' : wrSwatches('hatCol', LOOK_COL, l.hatCol, 'Kleur'));
  if (wr.tab === 'kleding') h = wrSwatches('jacket', LOOK_COL, l.jacket, 'Jas') + wrChoices('shorts', ['Lang', 'Kort'], l.shorts ? 1 : 0, 'Broek') + wrSwatches('pants', LOOK_COL, l.pants, 'Kleur broek');
  if (wr.tab === 'scouting') h = wrChoices('vest', ['Zonder', 'Met'], l.vest ? 1 : 0, 'Zwemvest') + wrSwatches('das0', LOOK_COL, l.das[0], 'Das') + wrSwatches('das1', LOOK_COL, l.das[1], 'Rand van de das');
  $('wrBody').innerHTML = h;
  $('wrName').classList.toggle('hidden', wr.tab !== 'naam');
  $('wrUndo').disabled = !wr.undo.length;
}
function wrApply(next) {
  wr.undo.push(JSON.stringify(sailor.look)); if (wr.undo.length > 40) wr.undo.shift();
  sailor.setLook(next); saveLook(); renderWardrobe();
}
function openWardrobe() {
  if (wardrobeOpen) return;
  if (me.mode !== 'foot' || me.swim || me.air) { flashTip(me.mode === 'boat' ? 'Stap eerst uit om je zeiler aan te passen.' : 'Ga eerst op de kant of een steiger staan.'); return; }
  wardrobeOpen = true; wr.undo = [];
  wr.cam = { mode: cam.mode, dist: cam.dist, pitch: cam.pitch, offY: cam.offY };
  const narrow = innerWidth < 700;
  cam.mode = 1; cam.idle = 0; cam.pitch = 0.08;
  cam.dist = narrow ? 3.3 : 2.5; cam.offY = narrow ? -0.95 : -0.3; cam.offSide = narrow ? 0 : 0.75 * innerWidth / innerHeight * 0.62;
  cam.yaw = Math.atan2(Math.cos(me.yaw), Math.sin(me.yaw)) + 0.35; // in front of the sailor, a little from the side
  document.body.classList.add('wardrobe'); $('wardrobe').classList.remove('hidden');
  renderWardrobe();
}
function closeWardrobe() {
  if (!wardrobeOpen) return;
  wardrobeOpen = false; saveLook();
  document.body.classList.remove('wardrobe'); $('wardrobe').classList.add('hidden');
  if (wr.cam) Object.assign(cam, wr.cam); cam.offSide = 0; cam.idle = 0;
  me.wave = 1.8; // say hello
}
$('wrTabs').addEventListener('click', (e) => { const b = e.target.closest('[data-tab]'); if (b) { wr.tab = b.dataset.tab; renderWardrobe(); } });
$('wrBody').addEventListener('click', (e) => {
  const b = e.target.closest('[data-k]'); if (!b) return;
  const k = b.dataset.k, v = +b.dataset.v, next = { ...sailor.look, das: [...sailor.look.das] };
  if (k === 'vest') next.vest = v === 1; else if (k === 'shorts') next.shorts = v === 1; else if (k === 'das0') next.das[0] = v; else if (k === 'das1') next.das[1] = v; else next[k] = v;
  wrApply(next);
});
$('wrRandom').onclick = () => wrApply(randomLook());
$('wrUndo').onclick = () => { const p = wr.undo.pop(); if (p) { sailor.setLook(JSON.parse(p)); saveLook(); renderWardrobe(); } };
$('wrDone').onclick = closeWardrobe;
$('wrBtn').onclick = () => (wardrobeOpen ? closeWardrobe() : openWardrobe());
$('startBtn').addEventListener('click', () => { if (!hasSavedLook()) setTimeout(openWardrobe, 50); }); // first time: make your sailor
