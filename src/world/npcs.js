// ===================== SCOUTS ON THE SHORE: walking around the jetties and sitting on the edge =====================
// Walkers go from jetty to jetty over the shore (root of each jetty, a few metres inland), wait a bit, look around and
// wave when you come close. Sitters sit on the edge of a jetty with their legs over the water.
const npcs = [];
{
  const J = PIERS.map((s) => { const L = Math.hypot(s[2] - s[0], s[3] - s[1]) || 1, ux = (s[2] - s[0]) / L, uz = (s[3] - s[1]) / L; return { sx: s[0] + ux * 4, sz: s[1] + uz * 4, ux, uz, vx: -uz, vz: ux }; });
  const at = (k, along, lat = 0) => { const p = J[k]; return [p.sx + p.ux * along + p.vx * lat, p.sz + p.uz * along + p.vz * lat]; };
  if (J.length) {
    for (let i = 0; i < 4; i++) {
      const S = makeSailor(randomLook(rnd)), k = Math.floor(rnd() * J.length), a = 6 + rnd() * 20, [x, z] = at(k, a);
      scene.add(S.group); npcs.push({ S, walk: true, k, x, z, yaw: 0, path: [], wait: rnd() * 4, phase: rnd() * 6, speed: 0, wave: 0, t0: rnd() * 10 });
    }
    for (let i = 0; i < 3; i++) {
      const S = makeSailor(randomLook(rnd)), k = Math.floor(rnd() * J.length), side = rnd() < 0.5 ? -1 : 1, [x, z] = at(k, 9 + rnd() * 18, side * 0.72);
      S.group.position.set(x, PIER_DECK + 0.04 - HIP_H, z);
      S.group.rotation.y = Math.PI / 2 - Math.atan2(J[k].vx * side, -J[k].vz * side); // facing the water
      scene.add(S.group); npcs.push({ S, walk: false, t0: rnd() * 10 });
    }
  }
  // two scouts busy in moored boats
  for (let i = 0; i < Math.min(2, moored.length); i++) { const m = moored[Math.floor(rnd() * moored.length)], S = makeSailor(randomLook(rnd)); m.add(S.group); npcs.push({ S, walk: false, boat: true, side: rnd() < 0.5 ? -1 : 1, x: -0.6 - rnd() * 1.2, t0: rnd() * 10 }); }
  // somebody fishing at the head of a jetty (rod in both hands, line down to the water)
  if (J.length > 1) {
    const k = J.length - 1, side = 1, [x, z] = at(k, 28.6, side * 0.72), S = makeSailor(randomLook(rnd));
    S.group.position.set(x, PIER_DECK + 0.04 - HIP_H, z); S.group.rotation.y = Math.PI / 2 - Math.atan2(J[k].vx * side, -J[k].vz * side);
    scene.add(S.group);
    const rod = new THREE.Mesh(new THREE.CylinderGeometry(0.008, 0.018, 2.4).translate(0, 1.2, 0), new THREE.MeshLambertMaterial({ color: 0x3a2a1a })); scene.add(rod);
    const lg = new THREE.BufferGeometry(); lg.setAttribute('position', new THREE.BufferAttribute(new Float32Array(6), 3));
    const line = new THREE.Line(lg, new THREE.LineBasicMaterial({ color: 0xdddddd, transparent: true, opacity: 0.7 })); line.frustumCulled = false; scene.add(line);
    npcs.push({ S, walk: false, fish: { rod, line, x, z, dirx: J[k].vx * side, dirz: J[k].vz * side }, t0: rnd() * 10 });
  }
  // somebody enjoying the view on a bench
  if (BENCHES.length) { const [x, z, yaw, sy] = BENCHES[0], S = makeSailor(randomLook(rnd)); S.group.position.set(x, sy - HIP_H, z); S.group.rotation.y = Math.PI / 2 - yaw; scene.add(S.group); npcs.push({ S, walk: false, t0: rnd() * 10 }); }
  // new route for a walker: to the root of its jetty, along the shore to another jetty, out to a spot on it
  npcs.plan = (n) => {
    const k2 = Math.floor(rnd() * J.length), a2 = 3 + rnd() * 24;
    n.path = [at(n.k, -5), at(k2, -5), at(k2, a2)]; n.k = k2;
  };
}
const _fishV = new THREE.Vector3();
function updateNPCs(dt) {
  const cx = camera.position.x, cz = camera.position.z;
  for (const n of npcs) {
    const far = (n.S.group.position.x - cx) ** 2 + (n.S.group.position.z - cz) ** 2 > 140 * 140;
    if (n.fish) {
      if (far) continue;
      const F = n.fish, T = simT + n.t0, tug = Math.max(0, Math.sin(T * 0.6)) ** 8; // now and then a fish bites
      n.S.pose({ mode: 'sit', swing: true, t: T });
      const hx = F.x + F.dirx * 0.45, hz = F.z + F.dirz * 0.45, hy = PIER_DECK + 0.55;
      _fishV.set(hx, hy, hz); n.S.group.updateMatrixWorld(true); n.S.reach(0, _fishV); n.S.reach(1, _fishV);
      F.rod.position.set(hx, hy, hz); F.rod.rotation.set(0, 0, 0);
      const tipX = hx + F.dirx * 2.0, tipZ = hz + F.dirz * 2.0, tipY = hy + 1.3 - tug * 0.5;
      F.rod.lookAt(tipX, tipY, tipZ); F.rod.rotateX(Math.PI / 2);
      const p = F.line.geometry.attributes.position; p.setXYZ(0, tipX, tipY, tipZ); p.setXYZ(1, tipX + F.dirx * 0.6, waterHeight(tipX, tipZ, ENV.time), tipZ + F.dirz * 0.6); p.needsUpdate = true;
      continue;
    }
    if (n.boat) { if (!far) { seat(n.S, n.x, n.side * (0.6 + 0.4 * Math.sin((simT + n.t0) * 0.1)), 'sit', simT + n.t0, 0); if (Math.sin((simT + n.t0) * 0.7) > 0.6) n.S.pose({ mode: 'wave', seated: true, t: simT }); } continue; }
    if (!n.walk) { if (!far) n.S.pose({ mode: 'sit', swing: true, t: simT + n.t0 }); continue; }
    if (n.wait > 0) { n.wait -= dt; n.speed = Math.max(0, n.speed - dt * 4); if (n.wait <= 0) npcs.plan(n); }
    else if (n.path.length) {
      const [tx, tz] = n.path[0], dx = tx - n.x, dz = tz - n.z, d = Math.hypot(dx, dz);
      if (d < 0.4) { n.path.shift(); if (!n.path.length) n.wait = 3 + rnd() * 6; }
      else {
        n.speed = Math.min(1.25, n.speed + dt * 2);
        const want = Math.atan2(dx, -dz); n.yaw += clamp(Math.atan2(Math.sin(want - n.yaw), Math.cos(want - n.yaw)), -dt * 5, dt * 5);
        n.x += Math.sin(n.yaw) * n.speed * dt; n.z -= Math.cos(n.yaw) * n.speed * dt;
        [n.x, n.z] = pushOut(n.x, n.z, 0.3);
      }
    } else n.wait = 1;
    // say hello when the player walks by; never walk through the player
    const pd = Math.hypot(me.x - n.x, me.z - n.z);
    if (me.mode === 'foot' && pd < 0.65 && pd > 1e-3) { n.x = me.x + (n.x - me.x) / pd * 0.65; n.z = me.z + (n.z - me.z) / pd * 0.65; }
    if (me.mode === 'foot' && pd < 5 && n.wave <= 0 && n.speed < 0.3 && !n.waved) { n.wave = 2; n.waved = true; n.yaw = Math.atan2(me.x - n.x, -(me.z - n.z)); }
    if (pd > 12) n.waved = false;
    if (n.wave > 0) n.wave -= dt;
    if (far) continue;
    const s = surfaceAt(n.x, n.z);
    n.S.group.position.set(n.x, s.water ? waterHeight(n.x, n.z, ENV.time) - 0.3 : s.h, n.z);
    n.S.group.rotation.set(0, Math.PI / 2 - n.yaw, 0);
    n.phase += dt * 2 * Math.PI * (0.9 + n.speed * 0.42) / 2 * Math.min(1, n.speed / 0.3 + 0.2);
    n.S.pose({ mode: n.wave > 0 ? 'wave' : s.water ? 'swim' : n.speed > 0.15 ? 'walk' : 'stand', phase: n.phase, speed: n.speed, t: simT + n.t0 });
  }
}
