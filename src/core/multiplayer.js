// ===================== MULTIPLAYER (everyone with the game open right now) =====================
const peers = new Map(); // peer id -> { s: latest state, boat, tag, color, lastT }
let room = null, myName = '';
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
    sf: Math.round(B.sailForce), fa: r(B.fa), fr: r(B.fr), h: r(B.heel), w: { l: windLevel, f: r(windBaseFrom, 1000), t: windChangedAt }, lk: lookToArr(sailor.look), m: me.mode, t: Date.now() };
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
  for (const [id, P] of peers) if (!seen.has(id)) { if (P.boat) scene.remove(P.boat.group); peers.delete(id); }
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
    // their sailor: at the helm, or not in the boat when they are walking (seeing them walk comes in step 4)
    P.side += clamp((st.cs || 1) - P.side, -dt * 2.2, dt * 2.2);
    P.sailor.group.visible = st.m !== 'foot';
    if (P.sailor.group.visible) { seat(P.sailor, -1.6, P.side, 'helm', simT, st.h || 0); holdTiller(P.sailor, P.boat, P.side); }
  }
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
