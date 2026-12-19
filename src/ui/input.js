// ===================== INPUT =====================
const input = { jibAuto: true, bakSide: 0, rudder: 0, player: 0, sheet: 0.45, jibSheet: 0.45, jibMode: 'normal', board: 1, keyL: false, keyR: false, touchRudder: null };
const assist = { on: true, hold: null, idle: 0, luff: 0 };
let beginnerTips = true; try { beginnerTips = localStorage.getItem('lv_tips') !== 'uit'; } catch (e) {} // used by hud.js
const keys = {};
addEventListener('keydown', (e) => {
  if (e.target && e.target.closest && e.target.closest('input, textarea, select')) return; // typing a name: not steering
  if (wardrobeOpen) { if (e.code === 'Escape' || e.code === 'KeyP') closeWardrobe(); return; } // panel open: no game keys
  if (e.code === 'Space' || e.code === 'Enter' || e.code === 'NumpadEnter') e.preventDefault(); // not 'clicking' the last button again
  keys[e.code] = true;
  if (e.repeat) return;
  if (e.code === 'KeyR') resetGame();
  if (e.code === 'Enter' || e.code === 'NumpadEnter') toggleAboard();
  if (e.code === 'Space') me.jump = true;
  if (e.code === 'KeyP') openWardrobe();
  if ((e.code === 'KeyQ' || e.code === 'KeyE') && input.jibAuto && me.mode === 'boat') { input.jibAuto = false; setJibUI(); }
  if (e.code === 'KeyF') toggleBak();
  if (e.code === 'KeyJ') { input.jibAuto = !input.jibAuto; if (input.jibMode !== 'normal') input.jibMode = 'normal'; setJibUI(); flashTip(input.jibAuto ? 'Fok automatisch: de bemanning trimt de fok.' : 'Fok zelf trimmen: Q/E of de linker schuif.'); }
  if (e.code === 'KeyO') togglePolar();
  if (e.code === 'KeyY' && me.mode === 'foot') me.wave = 2; // wave hello (other players see it too)
  if (e.code === 'KeyX') togglePhoto();
  if (e.code === 'KeyG') { cycleWeather(); flashTip({ zonnig: 'Zonnig', bewolkt: 'Bewolkt', regen: 'Regen' }[weather]); renderTimeButtons(); }
  if (e.code === 'KeyT') { cycleTimeOfDay(); flashTip({ ochtend: 'Ochtend', middag: 'Middag', avond: 'Avond' }[timeOfDay]); renderTimeButtons(); }
  if (e.code === 'KeyL') { if ($('lessons').classList.contains('hidden')) openLessonMenu(); else closeLessonMenu(); }
  if (e.code === 'KeyC') cycleCam();
  if (e.code === 'Equal' || e.code === 'NumpadAdd') setWind(windLevel + 1, true);
  if (e.code === 'Minus' || e.code === 'NumpadSubtract') setWind(windLevel - 1, true);
  if (e.code === 'KeyH') toggleHelp();
  if (e.code === 'KeyV') rotateWind();
  if (e.code === 'KeyZ') toggleBoard();
  if (e.code === 'KeyK') { assist.on = !assist.on; flashTip(assist.on ? 'Koers houden: aan' : 'Koers houden: uit'); }
});
addEventListener('keyup', (e) => { keys[e.code] = false; });

function sliderSetup(el, knob, vertical, onVal, onEnd) {
  let id = null;
  const val = (e) => { const r = el.getBoundingClientRect(); return vertical ? clamp((e.clientY - r.top) / r.height, 0, 1) : clamp(((e.clientX - r.left) / r.width) * 2 - 1, -1, 1); };
  el.addEventListener('pointerdown', (e) => { id = e.pointerId; el.setPointerCapture(id); onVal(val(e)); e.preventDefault(); e.stopPropagation(); });
  el.addEventListener('pointermove', (e) => { if (e.pointerId === id) onVal(val(e)); });
  const end = (e) => { if (e.pointerId === id) { id = null; onEnd && onEnd(); } };
  el.addEventListener('pointerup', end); el.addEventListener('pointercancel', end);
}
sliderSetup($('rudderTrack'), $('rudderKnob'), false, (v) => { input.touchRudder = v; }, () => { input.touchRudder = null; });
sliderSetup($('sheetTrack'), $('sheetKnob'), true, (v) => { input.sheet = v; });
sliderSetup($('jibTrack'), $('jibKnob'), true, (v) => { input.jibSheet = v; if (input.jibAuto) { input.jibAuto = false; setJibUI(); } });

// camera orbit
const cam = { yaw: 0, pitch: 0.22, dist: 12, distBoat: 12, distFoot: 5.5, idle: 0, mode: 0, tgt: new THREE.Vector3(), offY: 0, offSide: 0 };
const CAM_MODES = ['Volgen', 'Vrij', 'Aan boord'];
function cycleCam() { cam.mode = (cam.mode + 1) % 3; $('camBtn').textContent = '🎥 ' + CAM_MODES[cam.mode]; if (cam.mode === 2) { cam.yaw = 0; cam.pitch = 0.05; } }
const ptrs = new Map(); let pinch0 = 0, dist0 = 0;
renderer.domElement.addEventListener('pointerdown', (e) => { ptrs.set(e.pointerId, { x: e.clientX, y: e.clientY }); renderer.domElement.setPointerCapture(e.pointerId); if (ptrs.size === 2) { const [a, b] = [...ptrs.values()]; pinch0 = Math.hypot(a.x - b.x, a.y - b.y); dist0 = cam.dist; } });
renderer.domElement.addEventListener('pointermove', (e) => {
  const p = ptrs.get(e.pointerId); if (!p) return;
  if (ptrs.size === 1) { cam.yaw -= (e.clientX - p.x) * 0.006; cam.pitch = clamp(cam.pitch + (e.clientY - p.y) * 0.004, -0.35, 1.3); cam.idle = 0; }
  p.x = e.clientX; p.y = e.clientY;
  if (ptrs.size === 2) { const [a, b] = [...ptrs.values()]; cam.dist = clamp(dist0 * pinch0 / Math.max(10, Math.hypot(a.x - b.x, a.y - b.y)), 5, 60); }
});
const ptrEnd = (e) => ptrs.delete(e.pointerId);
renderer.domElement.addEventListener('pointerup', ptrEnd); renderer.domElement.addEventListener('pointercancel', ptrEnd);
renderer.domElement.addEventListener('wheel', (e) => { cam.dist = clamp(cam.dist * Math.exp(e.deltaY * 0.001), 5, 60); e.preventDefault(); }, { passive: false });

// wind settings
const WIND_LEVELS = [2.5, 4.5, 6.2, 8.6, 11.2];
let windLevel = 2;
function setWind(l, user) { if (user) windChangedAt = Date.now(); windLevel = clamp(l, 0, WIND_LEVELS.length - 1); ENV.windSpeed = WIND_LEVELS[windLevel]; rebuildWaves(); syncWaveUniforms(); }
rebuildFetch();
function rotateWind() { windBaseFrom = (windBaseFrom + Math.PI / 4) % (Math.PI * 2); ENV.windFrom = windBaseFrom; rebuildWaves(); syncWaveUniforms(); rebuildFetch(); windChangedAt = Date.now(); }
let windChangedAt = 0;
setWind(2);
$('windMinus').onclick = () => setWind(windLevel - 1, true);
$('windPlus').onclick = () => setWind(windLevel + 1, true);
$('windDir').onclick = rotateWind;
$('resetBtn').onclick = () => resetGame();
$('inBtn').onclick = () => toggleAboard();
$('jumpBtn').addEventListener('pointerdown', (e) => { me.jump = true; e.preventDefault(); });
// joystick for walking on touch screens
const joy = { x: 0, y: 0, id: null };
{
  const el = $('joy'), knob = $('joyKnob');
  const upd = (e) => { const r = el.getBoundingClientRect(), R = r.width / 2; let x = (e.clientX - r.left - R) / R, y = (e.clientY - r.top - R) / R; const l = Math.hypot(x, y); if (l > 1) { x /= l; y /= l; } joy.x = x; joy.y = y; knob.style.transform = `translate(${x * R * 0.6}px, ${y * R * 0.6}px)`; };
  el.addEventListener('pointerdown', (e) => { joy.id = e.pointerId; el.setPointerCapture(e.pointerId); upd(e); e.preventDefault(); e.stopPropagation(); });
  el.addEventListener('pointermove', (e) => { if (e.pointerId === joy.id) upd(e); });
  const end = (e) => { if (e.pointerId !== joy.id) return; joy.id = null; joy.x = joy.y = 0; knob.style.transform = ''; };
  el.addEventListener('pointerup', end); el.addEventListener('pointercancel', end);
}
const JIB_MODES = { auto: '⛵ Fok auto', normal: '⛵ Fok zelf', bak: '↩ Fok bak', los: '〰 Fok los' };
function setJibUI() { $('jibBtn').textContent = JIB_MODES[input.jibMode === 'normal' && input.jibAuto ? 'auto' : input.jibMode]; }
function setBak(on) { // back the jib to the current windward side ('te loevert'), or let it work normally again
  if (on) { input.bakSide = -(Math.sign(B.fr || 0) || 1); input.jibMode = 'bak'; } else { input.jibMode = 'normal'; }
  setJibUI();
}
function toggleBak() { setBak(input.jibMode !== 'bak'); }
// button: auto -> zelf -> bak -> los -> auto
function cycleJib() {
  if (input.jibMode === 'normal' && input.jibAuto) input.jibAuto = false;
  else if (input.jibMode === 'normal') setBak(true);
  else if (input.jibMode === 'bak') input.jibMode = 'los';
  else { input.jibMode = 'normal'; input.jibAuto = true; }
  setJibUI();
}
$('jibBtn').onclick = cycleJib;
$('polarBtn').onclick = () => togglePolar();
function renderTipsBtn() { $('tipsBtn').textContent = beginnerTips ? 'aan' : 'uit'; $('tipsBtn').classList.toggle('on', beginnerTips); }
$('tipsBtn').onclick = () => { beginnerTips = !beginnerTips; try { localStorage.setItem('lv_tips', beginnerTips ? 'aan' : 'uit'); } catch (e) {} renderTipsBtn(); };
renderTipsBtn();
$('startLessonBtn').onclick = () => { $('startBtn').click(); setTimeout(() => { if (me.mode === 'foot') boardBoat(); openLessonMenu(); }, 80); }; // straight into the boat
function renderTimeButtons() { document.querySelectorAll('[data-tod]').forEach((b) => b.classList.toggle('on', b.dataset.tod === timeOfDay)); document.querySelectorAll('[data-wx]').forEach((b) => b.classList.toggle('on', b.dataset.wx === weather)); }
document.querySelectorAll('[data-tod]').forEach((b) => { b.onclick = () => { setTimeOfDay(b.dataset.tod); renderTimeButtons(); }; });
document.querySelectorAll('[data-wx]').forEach((b) => { b.onclick = () => { setWeather(b.dataset.wx); renderTimeButtons(); }; });
renderTimeButtons();
// photo mode: hide all buttons, free camera; the snapshot is taken right after the next frame is drawn
let photoOn = false, photoReq = false, photoCam = null;
function togglePhoto() {
  photoOn = !photoOn; document.body.classList.toggle('photo', photoOn); $('photoBar').classList.toggle('hidden', !photoOn);
  if (photoOn) { photoCam = cam.mode; cam.mode = 1; flashTip(''); } else if (photoCam !== null) cam.mode = photoCam;
}
$('photoBtn').onclick = togglePhoto; $('photoExit').onclick = togglePhoto; $('photoSnap').onclick = () => { photoReq = true; };
function takePhoto() { // called by the loop right after rendering (the picture is still in the canvas)
  photoReq = false;
  try { const a = document.createElement('a'); a.href = renderer.domElement.toDataURL('image/png'); a.download = `lelievlet-${new Date().toISOString().slice(0, 16).replace(/[:T]/g, '-')}.png`; a.click(); flashTip('Foto opgeslagen.'); } catch (e) { flashTip('Foto lukte niet in deze browser.'); }
}
function toggleBoard() { input.board = input.board > 0.5 ? 0 : 1; $('boardBtn').textContent = input.board ? '⬇ Zwaard neer' : '⬆ Zwaard op'; }
$('boardBtn').onclick = toggleBoard;
$('camBtn').onclick = cycleCam;
function toggleHelp() { $('help').classList.toggle('hidden'); }
$('helpBtn').onclick = toggleHelp; $('helpClose').onclick = toggleHelp;
