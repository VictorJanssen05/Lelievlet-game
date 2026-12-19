// ===================== MULTIPLAYER (everyone with the game open right now) =====================
const peers = new Map(); // peer id -> { s: latest state, boat, tag, color, lastT }
let room = null, myName = '', myId = '';
try { myId = sessionStorage.getItem('lv_id') || ''; } catch (e) {}
if (!myId) { myId = Math.random().toString(36).slice(2, 10); try { sessionStorage.setItem('lv_id', myId); } catch (e) {} }
try { myName = localStorage.getItem('lv_name') || ''; } catch (e) {}
if (!myName) myName = 'Zeiler ' + Math.floor(10 + Math.random() * 89);
const hue = (str) => { let h = 0; for (const ch of str) h = (h * 31 + ch.charCodeAt(0)) >>> 0; return h % 360; };
function nameTag(text, col) {
  const c = document.createElement('canvas'); c.width = 256; c.height = 64; const g = c.getContext('2d');
  g.fillStyle = 'rgba(15,22,30,0.65)'; g.beginPath(); g.roundRect(4, 8, 248, 48, 22); g.fill();
  g.fillStyle = col; g.beginPath(); g.arc(30, 32, 10, 0, 6.29); g.fill();
  g.fillStyle = '#fff'; g.font = 'bold 28px system-ui'; g.textBaseline = 'middle'; g.fillText(String(text).slice(0, 14), 50, 33);
  const sp = new THREE.Sprite(new THREE.SpriteMaterial({ map: new THREE.CanvasTexture(c), depthTest: false, transparent: true }));
  sp.scale.set(3.2, 0.8, 1); sp.renderOrder = 10; return sp;
}
function myState() {
  const p = B.body.position, q = B.body.quaternion, r = (v, k = 100) => Math.round(v * k) / k;
  return { v: 1, n: myName, x: r(p.x), y: r(p.y), z: r(p.z), q: [r(q.x, 1e4), r(q.y, 1e4), r(q.z, 1e4), r(q.w, 1e4)], b: r(B.boom), j: r(B.jib), ru: r(B.rudder), bd: r(B.board), sd: B.side, cs: B.crewSide || 1,
    sf: Math.round(B.sailForce), fa: r(B.fa), fr: r(B.fr), h: r(B.heel), w: { l: windLevel, f: r(windBaseFrom, 1000), t: windChangedAt }, lk: lookToArr(sailor.look), m: me.mode, id: myId,
    f: me.mode === 'foot' ? [r(me.x), r(me.y), r(me.z), r(me.yaw), r(me.speed), me.swim ? 1 : 0, me.air ? 1 : 0, me.wave > 0 ? 1 : 0, me.bench >= 0 ? 1 : 0] : null, ride: me.mode === 'ride' ? (peers.get(me.ride)?.s?.id || '') : '', t: Date.now() };
}
function peerBoat(P, st) {
  if (!P.boat) {
    P.color = `hsl(${hue(P.id)},85%,60%)`;
    P.boat = buildLelievlet({ logo: false, crew: false, lowDetail: true }); scene.add(P.boat.group);
    P.sailor = makeSailor(arrToLook(st.lk)); P.boat.group.add(P.sailor.group); P.lk = JSON.stringify(st.lk || null); P.side = 1; // their own sailor at the helm
    shapeSail(P.boat.parts.main, 1, 0.18, 0, 0);
    P.st = { boom: 0, jib: 0, rudder: 0, sailForce: 160, side: 1, flap: 0, fa: -1, fr: 0, heel: 0, board: 1, crewSide: 1 };
    P.pos = new THREE.Vector3(st.x, st.y, st.z); P.quat = new THREE.Quaternion(...st.q);
  }
  const lk = JSON.stringify(st.lk || null); if (lk !== P.lk) { P.lk = lk; P.sailor.setLook(arrToLook(st.lk)); }
  if (P.tagName !== st.n) { if (P.tag) P.boat.group.remove(P.tag); P.tag = nameTag(st.n || 'Zeiler', P.color); P.tag.position.set(0, 6.4, 0); P.boat.group.add(P.tag); P.tagName = st.n; }
}
function applyPeers(list) {
  const seen = new Set();
  for (const p of list) {
    if (p.sameTab || p.kind !== 'viewer') continue;
    const st = p.presence && p.presence.v === 1 ? p.presence : null; if (!st || !Array.isArray(st.q)) continue;
    seen.add(p.peer);
    let P = peers.get(p.peer); if (!P) { P = { id: p.peer }; peers.set(p.peer, P); }
    P.s = st; peerBoat(P, st);
    // adopt the most recent wind setting anyone made
    if (st.w && st.w.t > windChangedAt && typeof st.w.f === 'number') { windChangedAt = st.w.t; windBaseFrom = st.w.f; setWind(st.w.l | 0); rebuildFetch(); }
  }
  for (const [id, P] of peers) if (!seen.has(id)) {
    if (me.mode === 'ride' && me.ride === id) toFoot(P.pos.x, P.pos.z, me.yaw); // the skipper left: you are in the water
    if (P.boat) scene.remove(P.boat.group); if (P.sailor) P.sailor.group.removeFromParent(); peers.delete(id);
  }
  $('players').textContent = peers.size ? `⛵ ${peers.size + 1} zeilers` : '';
}
function updatePeers(dt) {
  for (const P of peers.values()) {
    if (!P.boat || !P.s) continue; const st = P.s, k = Math.min(1, dt * 8);
    P.pos.lerp(new THREE.Vector3(st.x, st.y, st.z), k); P.quat.slerp(new THREE.Quaternion(...st.q), k);
    P.boat.group.position.copy(P.pos); P.boat.group.quaternion.copy(P.quat);
    Object.assign(P.st, { boom: lerp(P.st.boom, st.b, k), jib: lerp(P.st.jib, st.j, k), rudder: st.ru, board: st.bd, side: st.sd, fa: st.fa, fr: st.fr, heel: st.h, sailForce: st.sf, crewSide: st.cs });
    P.boat.parts.main.scale.z = st.sd;
    poseBoat(P.boat.parts, P.st, simT, false);
    // their sailor: at the helm, walking around, or sitting as crew in someone else's boat
    P.side += clamp((st.cs || 1) - P.side, -dt * 2.2, dt * 2.2);
    placePeerSailor(P, st, dt);
  }
}
function hostBoat(id) { // boat of the player with presence id `id` (me or a peer): { boat, side, heel }
  if (id === myId) return { boat: player, side: seatSide.me, heel: B.heel };
  for (const Q of peers.values()) if (Q.s && Q.s.id === id && Q.boat) return { boat: Q.boat, side: Q.side, heel: Q.s.h || 0 };
  return null;
}
function ridersOf(id) { return [...peers.values()].filter((Q) => Q.s && Q.s.m === 'ride' && Q.s.ride === id).sort((a, b) => (a.s.id < b.s.id ? -1 : 1)); }
const CREW_SEATS = [-0.35, 0.55];
function placePeerSailor(P, st, dt) {
  const S = P.sailor, tagTo = (g, y) => { if (P.tag && P.tag.parent !== g) { g.add(P.tag); P.tag.position.set(0, y, 0); } };
  if (st.m === 'foot' && Array.isArray(st.f)) {
    if (S.group.parent !== scene) scene.add(S.group);
    const [x, y, z, yaw, spd, swim, air, wave, seated] = st.f, k = Math.min(1, dt * 10);
    if (!P.walk) P.walk = { x, y, z, yaw, ph: 0 };
    const w = P.walk; w.x = lerp(w.x, x, k); w.y = lerp(w.y, y, k); w.z = lerp(w.z, z, k); w.yaw += Math.atan2(Math.sin(yaw - w.yaw), Math.cos(yaw - w.yaw)) * k;
    w.ph += dt * 2 * Math.PI * (0.9 + spd * 0.42) / 2 * Math.min(1, spd / 0.3 + 0.2);
    S.group.position.set(w.x, seated ? w.y + 0.02 - HIP_H : w.y, w.z); S.group.rotation.set(0, Math.PI / 2 - w.yaw, 0);
    S.pose({ mode: seated ? (wave ? 'wave' : 'sit') : air ? 'jump' : swim ? 'swim' : wave ? 'wave' : spd > 2.4 ? 'run' : spd > 0.15 ? 'walk' : 'stand', seated: !!seated, swing: !!seated, phase: w.ph, speed: spd, t: simT });
    tagTo(S.group, 2.15); S.group.visible = true; return;
  }
  P.walk = null;
  if (st.m === 'ride') {
    const h = hostBoat(st.ride); if (!h) { S.group.visible = false; return; }
    if (S.group.parent !== h.boat.group) h.boat.group.add(S.group);
    const i = Math.max(0, ridersOf(st.ride).indexOf(P)); seat(S, CREW_SEATS[Math.min(i, CREW_SEATS.length - 1)], h.side, 'hike', simT, h.heel);
    tagTo(S.group, 2.0); S.group.visible = true; return;
  }
  if (S.group.parent !== P.boat.group) P.boat.group.add(S.group);
  tagTo(P.boat.group, 6.4); S.group.visible = true;
  seat(S, -1.6, P.side, 'helm', simT, st.h || 0); holdTiller(S, P.boat, P.side);
}
(async () => {
  try {
    room = window.claude && window.claude.use ? await window.claude.use('room') : null;
    if (!room) return;
    room.onPeers((ch) => applyPeers(ch.peers), () => {});
    setInterval(() => { room.presence(myState()).catch(() => {}); }, 100);
  } catch (e) { room = null; }
})();
$('nameInput').value = myName;
$('nameInput').addEventListener('change', (e) => { myName = (e.target.value || '').trim().slice(0, 14) || myName; try { localStorage.setItem('lv_name', myName); } catch (er) {} });
