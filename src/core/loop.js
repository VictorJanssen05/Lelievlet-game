// ===================== LOOP =====================
const wake = [];
let acc = 0, lastT = performance.now(), frame = 0, wakeTimer = 0, simT = 0, capsizeT = 0;
const tmpV = new THREE.Vector3(), tmpQ = new THREE.Quaternion();
mooredStart(); // on the jetty, the boat moored alongside
try {
  const hot = window.claude?.hot;
  hot?.snapshot?.(() => ({ p: [B.body.position.x, B.body.position.y, B.body.position.z], q: [B.body.quaternion.x, B.body.quaternion.y, B.body.quaternion.z, B.body.quaternion.w], sheet: input.sheet, wind: windLevel, from: windBaseFrom }));
  hot?.ready?.((d) => { if (d && d.p) { B.body.position.set(...d.p); B.body.quaternion.set(...d.q); input.sheet = d.sheet; windBaseFrom = d.from; setWind(d.wind); $('intro').classList.add('hidden'); boardBoat(); } });
} catch (e) {}

function tick(now) {
  requestAnimationFrame(tick);
  const dt = clamp((now - lastT) / 1000, 0, 0.05); lastT = now; frame++;

  if (me.mode === 'boat') {
    // keyboard steering (smooth ramp) / touch
    let kr = 0;
    if (keys.KeyA || keys.ArrowLeft) kr -= 1;
    if (keys.KeyD || keys.ArrowRight) kr += 1;
    if (input.touchRudder !== null) input.player = input.touchRudder;
    else input.player = lerp(input.player || 0, kr, Math.min(1, dt * (kr ? 3 : 5)));
    // course keeping: hands off the tiller -> the boat holds its heading (like a helmsman holding the tiller still).
    // In a gust the boat heels more and luffs up a few degrees, then comes back when the gust has passed.
    {
      const fq = B.body.quaternion.vmult(new CANNON.Vec3(1, 0, 0)), hdg = Math.atan2(fq.x, -fq.z);
      const steering = Math.abs(input.player) > 0.04 || kr !== 0 || input.touchRudder !== null || input.jibMode !== 'normal';
      if (steering || !assist.on) { assist.hold = null; assist.idle = 0; input.rudder = input.player; }
      else {
        assist.idle += dt;
        if (assist.hold === null && assist.idle > 0.25) assist.hold = hdg;
        if (assist.hold !== null) {
          const gustHeel = clamp((Math.abs(B.heel) - 0.2) / 0.25, 0, 1);
          assist.luff = 0; void gustHeel;
          let err = assist.hold + assist.luff - hdg; err = Math.atan2(Math.sin(err), Math.cos(err));
          input.rudder = clamp(err * 2.2 + B.body.angularVelocity.y * 1.4, -0.45, 0.45);
        } else input.rudder = input.player;
      }
    }
    if (keys.KeyW || keys.ArrowUp) input.sheet = clamp(input.sheet - dt * 0.3, 0, 1);
    if (keys.KeyS || keys.ArrowDown) input.sheet = clamp(input.sheet + dt * 0.3, 0, 1);
    if ((keys.KeyQ || keys.KeyE) && input.jibAuto) { input.jibAuto = false; setJibUI(); }
    if (keys.KeyQ) input.jibSheet = clamp(input.jibSheet - dt * 0.3, 0, 1);
    if (keys.KeyE) input.jibSheet = clamp(input.jibSheet + dt * 0.3, 0, 1);
    // jib on automatic: the crew trims it to the best setting for this course and wind (from the polar)
    if (input.jibAuto && input.jibMode === 'normal') input.jibSheet = lerp(input.jibSheet, polarAt(currentTWA(), ENV.windSpeed).jibSheet, Math.min(1, dt * 1.5));
  } else {
    // on foot: WASD / arrows / joystick move the sailor (relative to the camera), Shift = run
    input.rudder = 0; input.player = 0;
    if (wardrobeOpen) { move.x = move.z = 0; move.run = false; } else {
    move.z = (keys.KeyW || keys.ArrowUp ? 1 : 0) - (keys.KeyS || keys.ArrowDown ? 1 : 0) - joy.y;
    move.x = (keys.KeyD || keys.ArrowRight ? 1 : 0) - (keys.KeyA || keys.ArrowLeft ? 1 : 0) + joy.x;
    move.run = !!(keys.ShiftLeft || keys.ShiftRight) || Math.hypot(joy.x, joy.y) > 0.92;
    }
  }

  // natural wind shifts
  // shared clock (same waves and gusts for every player), slow natural wind shifts
  const nowS = Date.now() / 1000, clockT = nowS % 7200;
  ENV.gustBase = (Math.floor(nowS / 7200) % 12) * 7200; // gusts keep flowing when the wave clock wraps (once a day a jump)
  ENV.windBaseFrom = windBaseFrom;
  if (Math.abs(clockT - ENV.time) > 2) ENV.time = clockT; else ENV.time += (clockT - ENV.time) * 0.05;
  ENV.windFrom = windBaseFrom + 0.07 * Math.sin(ENV.time / 47) + 0.04 * Math.sin(ENV.time / 13.7 + 1);
  updateGusts(ENV.time);

  // nothing moves until "Beginnen" is pressed
  const waiting = !$('intro').classList.contains('hidden');
  acc = waiting ? 0 : acc + dt; let steps = 0;
  while (acc >= 1 / 60 && steps < 4) {
    if (USE_NEW_PHYSICS) {
      // 4-DOF: mooring line and bumps first, stepBoat4 takes their forces off the body (DYNAMIC only while they push)
      B.body.type = CANNON.Body.DYNAMIC;
      if (me.mode !== 'boat') holdMooring(B);
      collideBoat(B);
      lastOut = stepBoat4(B, me.mode === 'boat' ? input : unmanned, { landSDF }, 1 / 60);
    } else {
      lastOut = stepBoat(B, me.mode === 'boat' ? input : unmanned, { landSDF }, 1 / 60);
      if (me.mode !== 'boat') holdMooring(B);
      collideBoat(B);
    }
    world.step(1 / 60);
    ENV.time += 1 / 60; simT += 1 / 60; acc -= 1 / 60; steps++;
  }
  if (steps === 4) acc = 0;
  const bp = B.body.position;
  if (bp.y < -3 || isNaN(bp.x)) resetBoat();
  // capsized (lying on its side or upside down): after a few seconds the boat is put upright on the spot
  const upY = B.body.quaternion.vmult(new CANNON.Vec3(0, 1, 0)).y;
  capsizeT = upY < 0.35 && !waiting && me.mode === 'boat' ? capsizeT + dt : 0;
  B.capsized = capsizeT > 1;
  if (capsizeT > 5) { capsizeT = 0; rightBoat(); }

  player.group.position.set(bp.x, bp.y, bp.z);
  player.group.quaternion.set(B.body.quaternion.x, B.body.quaternion.y, B.body.quaternion.z, B.body.quaternion.w);
  poseBoat(player.parts, B, simT, true);
  updateTelltales(player.parts, { aoa: B.aoa, jaoa: B.jaoa, tt: USE_NEW_PHYSICS && B.p4diag ? B.p4diag.telltales : null, jibMode: me.mode === 'boat' ? input.jibMode : 'los' }, simT);
  if (waiting) { move.x = move.z = 0; me.jump = false; }
  updateWalker(dt);
  updateNPCs(dt);
  updateLesson(dt);

  // wake trail
  const f = B.body.quaternion.vmult(new CANNON.Vec3(1, 0, 0)); const fl = Math.hypot(f.x, f.z) || 1;
  const fx = f.x / fl, fz = f.z / fl;
  wakeTimer += dt;
  for (const w of wake) w.age += dt;
  if (wakeTimer > WAKE_DT) {
    wakeTimer = 0;
    wake.unshift({ x: bp.x - fx * 2.4, z: bp.z - fz * 2.4, age: 0, s: clamp(lastOut.speed / 2.5, 0, 1) });
    if (wake.length > WAKE_N) wake.pop();
  }
  const wu = waterUniforms.uWake.value;
  for (let i = 0; i < WAKE_N; i++) { const w = wake[i]; if (w) wu[i].set(w.x, w.z, w.age, w.s); else wu[i].set(0, 0, 0, 0); }
  if (wake[0]) wu[0].set(bp.x - fx * 2.3, bp.z - fz * 2.3, 0, wake[0].s);
  waterUniforms.uBoat.value.set(bp.x, bp.z, 0, lastOut.speed);
  waterUniforms.uBoatDir.value.set(fx, fz);
  const vy = B.body.velocity.y, bobNow = Math.abs(vy) * 2 + Math.abs(B.body.angularVelocity.x) * 0.3 + Math.abs(B.body.angularVelocity.z) * 0.3;
  bobS = lerp(bobS, clamp(bobNow, 0, 1.5), Math.min(1, dt * 3)); waterUniforms.uBoatBob.value = bobS;
  // spray when the bow slams into a wave or the boat goes fast
  const slam = lastVy - vy; lastVy = vy;
  if (lastOut.speed > 1.3 && (slam > 0.05 || rnd() < (lastOut.speed - 1.3) * 0.25 * dt * 60)) emitSpray(Math.ceil(1 + slam * 30 + lastOut.speed), bp.x, bp.z, fx, fz, lastOut.speed, 1);
  { const sp = sprayGeo.attributes.position.array;
    for (let i = 0; i < SPRAY_N; i++) { const p = sprayP[i]; if (p.life > 0) { p.life -= dt; p.vy -= 9.81 * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt; if (p.y < -0.05) p.life = 0; } sp[i * 3] = p.x; sp[i * 3 + 1] = p.life > 0 ? p.y : -999; sp[i * 3 + 2] = p.z; }
    sprayGeo.attributes.position.needsUpdate = true; }

  // AI boats
  for (const A of ai) updateAI(A, dt);
  for (const b of moored) { b.position.y = waterHeight(b.position.x, b.position.z, ENV.time) + 0.12; const ph = b.position.x * 0.7 + b.position.z; b.rotation.x = Math.sin(simT * 1.1 + ph) * 0.025 * ENV.windSpeed / 6; b.rotation.z = Math.sin(simT * 0.8 + ph * 1.3) * 0.015; }
  for (const s of swans) {
    s.a += dt * 0.05; s.x += Math.cos(s.a) * dt * 0.25; s.z += Math.sin(s.a) * dt * 0.25;
    if (landSDF(s.x, s.z) > -4) s.a += Math.PI * 0.7;
    s.g.position.set(s.x, waterHeight(s.x, s.z, ENV.time), s.z); s.g.rotation.y = -s.a;
  }
  updateDucks(dt);
  updateRain(dt);
  updateGulls(dt);
  for (const m of mills) { m.rotor.rotation.z -= dt * 0.25 * ENV.windSpeed / 6; m.g.rotation.y = -ENV.windFrom + Math.PI; }
  for (const f of PENNANTS) { const p = f.geometry.attributes.position; for (let i = 0; i < p.count; i++) { const x = p.getX(i); p.setZ(i, Math.sin(simT * 7 + x * 4 + f.id) * 0.08 * (x / 0.9)); } p.needsUpdate = true; f.parent.rotation.y = -Math.atan2(windVec().z, windVec().x); }
  if (window.__flag) { const p = window.__flag.geometry.attributes.position; for (let i = 0; i < p.count; i++) { const x = p.getX(i); p.setZ(i, Math.sin(simT * 6 + x * 3) * 0.12 * (x / 1.8)); } p.needsUpdate = true; window.__flag.parent.rotation.y = Math.atan2(windVec().z, windVec().x) * -1; }

  // camera
  const onFoot = me.mode === 'foot', host = me.mode === 'ride' ? peers.get(me.ride) : null;
  const target = onFoot ? tmpV.set(me.x, me.y + 1.15 + cam.offY, me.z) : host ? tmpV.set(host.pos.x, host.pos.y + 1.3 + cam.offY, host.pos.z) : tmpV.set(bp.x, bp.y + 1.3 + cam.offY, bp.z);
  const hf = host ? new THREE.Vector3(1, 0, 0).applyQuaternion(host.quat) : null;
  if (cam.offSide) target.add(new THREE.Vector3(-Math.sin(cam.yaw) * cam.offSide, 0, -Math.cos(cam.yaw) * cam.offSide)); // "Jouw zeiler": figure left of the panel
  const boatYaw = onFoot ? Math.atan2(Math.cos(me.yaw), Math.sin(me.yaw)) : hf ? Math.atan2(-hf.z, hf.x) : Math.atan2(-fz, fx);
  cam.idle += dt;
  if (cam.mode === 2 && me.mode === 'boat') {
    const helmPos = new THREE.Vector3(-1.6, 1.05, (B.crewSide || 1) * 0.45).applyQuaternion(player.group.quaternion).add(player.group.position);
    camera.position.copy(helmPos);
    const ly = boatYaw + cam.yaw, lp = cam.pitch - 0.05;
    camera.lookAt(helmPos.x + Math.cos(ly) * Math.cos(lp) * 10, helmPos.y + Math.sin(lp) * 10, helmPos.z - Math.sin(ly) * Math.cos(lp) * 10);
  } else {
    if (cam.mode !== 1 && cam.idle > (onFoot ? 1.2 : 2.5) && (!onFoot || me.speed > 0.6)) {
      let d = (boatYaw + Math.PI) - cam.yaw; d = Math.atan2(Math.sin(d), Math.cos(d));
      cam.yaw += d * Math.min(1, dt * 0.8);
    }
    cam.tgt.lerp(target, Math.min(1, dt * 6));
    const cp = Math.cos(cam.pitch);
    camera.position.set(cam.tgt.x + Math.cos(cam.yaw) * cp * cam.dist, cam.tgt.y + Math.sin(cam.pitch) * cam.dist, cam.tgt.z - Math.sin(cam.yaw) * cp * cam.dist);
    const wh = waterHeight(camera.position.x, camera.position.z, ENV.time);
    const gh = onFoot ? groundMeshH(camera.position.x, camera.position.z) : -9;
    if (camera.position.y < Math.max(wh, gh) + 0.5) camera.position.y = Math.max(wh, gh) + 0.5;
    camera.lookAt(cam.tgt);
  }

  // water mesh follows camera
  const snap = 4;
  waterInner.position.set(Math.round(camera.position.x / snap) * snap, 0, Math.round(camera.position.z / snap) * snap);
  waterUniforms.uInner.value.set(waterInner.position.x, waterInner.position.z, WATER_HALF);
  waterUniforms.uTime.value = ENV.time;
  const wv = windVec();
  waterUniforms.uWind.value.set(wv.x, wv.z); waterUniforms.uWindSpd.value = ENV.windSpeed;
  skyMat.uniforms.uTime.value = simT; skyMat.uniforms.uWind.value.set(wv.x, wv.z);
  sky.position.copy(camera.position);
  SUN_VIEW.value.copy(sunDir).transformDirection(camera.matrixWorldInverse);
  swayUniform.value = simT * (0.5 + ENV.windSpeed / 8);
  sun.position.set(target.x + sunDir.x * 40, target.y + sunDir.y * 40, target.z + sunDir.z * 40); sun.target.position.copy(target);

  // wind streaks around camera
  const sp = streakGeo.attributes.position.array, ws = ENV.windSpeed * lastOut.gust;
  for (let i = 0; i < STREAKS; i++) {
    const S = streakData[i];
    S.x += wv.x * ws * dt; S.z += wv.z * ws * dt;
    let rx = S.x - camera.position.x, rz = S.z - camera.position.z;
    if (Math.abs(rx) > 40) S.x -= Math.sign(rx) * 80; if (Math.abs(rz) > 40) S.z -= Math.sign(rz) * 80;
    const L = S.l * ws / 5;
    sp.set([S.x, S.y, S.z, S.x - wv.x * L, S.y, S.z - wv.z * L], i * 6);
  }
  streakGeo.attributes.position.needsUpdate = true;
  streaks.material.opacity = clamp(ENV.windSpeed / 90, 0.03, 0.11) * (1 - smooth(8, 30, camera.position.y));

  // audio
  if (audio && audio.ac) {
    const on = audio.on ? 1 : 0, t = audio.ac.currentTime;
    audio.wind.g.gain.setTargetAtTime(on * clamp(lastOut.apparent / 14, 0, 0.5), t, 0.3);
    audio.wind.fl.frequency.setTargetAtTime(300 + lastOut.apparent * 70, t, 0.3);
    audio.water.g.gain.setTargetAtTime(on * clamp(0.04 + lastOut.speed / 8, 0, 0.45), t, 0.3);
    // flapping: the sails luff (or the jib is let fly); louder in more wind, only near your own boat
    const flapAmt = me.mode === 'boat' || me.mode === 'ride' || camera.position.distanceTo(player.group.position) < 25 ? Math.max(B.flap || 0, (B.jflap || 0) * 0.7) : 0;
    audio.flap.g.gain.setTargetAtTime(on * clamp(flapAmt * lastOut.apparent / 30, 0, 0.35), t, 0.15);
    audio.flap.lfo.frequency.setTargetAtTime(6 + lastOut.apparent * 0.9, t, 0.3);
    audio.rain.gain.setTargetAtTime(on * (weather === 'regen' ? 0.12 : 0), t, 0.8);
    // now and then a gull or a duck nearby
    if (weather !== 'regen' && rnd() < dt / 25) { const G = gulls[Math.floor(rnd() * gulls.length)]; const d = G ? G.g.position.distanceTo(camera.position) : 999; if (d < 90) birdCall('gull', clamp(1.2 - d / 90, 0.2, 1)); }
    if (rnd() < dt / 12) { const F = ducks.find((D) => Math.hypot(D.x - camera.position.x, D.z - camera.position.z) < 30); if (F) { birdCall('duck', 0.8); setTimeout(() => birdCall('duck', 0.7), 180); } }
  }

  renderReflection();
  if (window.__noPost) renderer.render(scene, camera); else composer.render();
  if (photoReq) takePhoto();
  if (frame % 6 === 0) updateHUD();
  window.__cam = cam; window.__B = B; window.__P = player; window.__input = input; window.__dbg = { frame, x: bp.x, z: bp.z, y: bp.y, spd: lastOut.speed, boom: B.boom, F: B.sailForce, land: B.onLand, t: simT };
  updatePeers(dt);
  updateGustTex(16);
  if (frame % 30 === 0) updateGustMap();
  if (frame % 10 === 0) drawMinimap();
  if (frame % 2 === 0) drawCompass();
  if (frame % 8 === 0) drawPolar();
  recordPolar(dt);
  if (frame === 2) $('loading').classList.add('hidden');
}
requestAnimationFrame(tick);
