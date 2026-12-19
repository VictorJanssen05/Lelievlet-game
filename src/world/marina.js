// ===================== MAASGROEP 18 MARINA / PANNENKOEKHUIS =====================
{
  const woodD = new THREE.MeshLambertMaterial({ color: srgb(0.45, 0.36, 0.26) });
  const ang = Math.atan2(-START.gz, -START.gx); // direction pointing into the lake
  const ux = -START.gx, uz = -START.gz, vx = -uz, vz = ux;  // u: out into the lake, v: along the shore
  const piers = new THREE.Group();
  const deck = new THREE.BoxGeometry(1, 0.15, 1), post = new THREE.CylinderGeometry(0.1, 0.1, 3.2);
  const pierAt = (cx, cz, len, wid, a) => { const m = new THREE.Mesh(deck, woodD); m.scale.set(len, 1, wid); m.position.set(cx, 0.62, cz); m.rotation.y = -a; piers.add(m);
    // piles along both edges (they stick up above the deck as mooring posts), solid for walking
    for (let k = -len / 2; k <= len / 2; k += 4) for (const sd of [-1, 1]) { const px = cx + Math.cos(a) * k - Math.sin(a) * sd * (wid / 2 - 0.08), pz = cz + Math.sin(a) * k + Math.cos(a) * sd * (wid / 2 - 0.08); const p = new THREE.Mesh(post, woodD); p.position.set(px, -0.4, pz); piers.add(p); addSolidCircle(px, pz, 0.12); } };
  const N_PIER = 5, SP = 16, LEN = 34;
  // mooring lines (sagging rope from the boat to the jetty edge) and fenders between boat and jetty
  const ropeM = new THREE.MeshLambertMaterial({ color: srgb(0.86, 0.80, 0.62) }), fenderM = new THREE.MeshStandardMaterial({ color: 0xf2f2ee, roughness: 0.5 });
  const fenderG = new THREE.CylinderGeometry(0.07, 0.07, 0.3, 10); fenderG.translate(0, -0.15, 0);
  const rope = (a, b, sag = 0.35) => { const m = a.clone().lerp(b, 0.5); m.y -= sag; const g = new THREE.TubeGeometry(new THREE.QuadraticBezierCurve3(a, m, b), 12, 0.012, 4); const o = new THREE.Mesh(g, ropeM); piers.add(o); return o; };
  for (let k = 0; k < N_PIER; k++) {
    const off = (k - (N_PIER - 1) / 2) * SP, bx = START.sx + vx * off, bz = START.sz + vz * off;
    pierAt(bx + ux * (LEN / 2 - 4), bz + uz * (LEN / 2 - 4), LEN, 1.8, Math.atan2(uz, ux));
    PIERS.push([bx - ux * 4, bz - uz * 4, bx + ux * (LEN - 4), bz + uz * (LEN - 4), 0.9]);
    { // pennant in the club colours on a short pole at the head of the jetty
      const hx = bx + ux * (LEN - 4.3) - vx * 0.82, hz = bz + uz * (LEN - 4.3) - vz * 0.82, pole = new THREE.Group(); pole.position.set(hx, 0.62, hz);
      pole.add(new THREE.Mesh(new THREE.CylinderGeometry(0.025, 0.03, 2.2).translate(0, 1.1, 0), new THREE.MeshLambertMaterial({ color: 0xdedad2 })));
      const fl = new THREE.Mesh(new THREE.PlaneGeometry(0.9, 0.36, 10, 1).translate(0.45, 2.0, 0), new THREE.MeshLambertMaterial({ color: k % 2 ? 0x1f5fa8 : 0xf1c40f, side: THREE.DoubleSide }));
      { const p = fl.geometry.attributes.position; for (let i = 0; i < p.count; i++) { const x = p.getX(i); p.setY(i, 2.0 + (p.getY(i) - 2.0) * (1 - x / 0.9 * 0.85)); } } // tapering pennant
      pole.add(fl); scene.add(pole); PENNANTS.push(fl); addSolidCircle(hx, hz, 0.06);
    }
    for (let f = 0; f < 4; f++) for (const sd of [-1, 1]) { // moored lelievlets on both sides
      if (moored.length >= (isMobile ? 14 : 26) || rnd() < 0.25) continue;
      const b = buildLelievlet({ logo: false, crew: false, lowDetail: true });
      b.parts.main.visible = b.parts.jib.visible = false;
      b.parts.gaff.position.set(0.02, 0.09, 0.05); b.parts.gaff.rotation.set(0, 0, Math.PI / 2 + 0.02); // gaff lowered onto the boom
      const along = 4 + f * 7.5, px = bx + ux * along + vx * sd * 2.6, pz = bz + uz * along + vz * sd * 2.6;
      b.group.position.set(px, 0.1, pz); b.group.rotation.y = -Math.atan2(uz, ux);
      scene.add(b.group); moored.push(b.group);
      for (const fx of [-0.9, 0.7]) { const f = new THREE.Mesh(fenderG, fenderM); f.position.set(fx, 0.5, -sd * 0.93); f.castShadow = true; b.group.add(f); } // local +z = along the shore (v)
      for (const [bo, pa] of [[2.45, 3.4], [-2.6, -3.2]]) { // bow and stern line to the jetty edge
        const a = new THREE.Vector3(px + ux * bo - vx * sd * 0.3, 0.75, pz + uz * bo - vz * sd * 0.3);
        const e = new THREE.Vector3(bx + ux * (along + pa) + vx * sd * 0.85, 0.85, bz + uz * (along + pa) + vz * sd * 0.85);
        rope(a, e, 0.3);
      }
    }
  }
  scene.add(piers);
  // Maasgroep 18 clubhouse with a flag
  const cx = START.sx + START.gx * 24, cz = START.sz + START.gz * 24;
  const club = new THREE.Mesh(new THREE.BoxGeometry(20, 4.5, 9).translate(0, 2.25, 0), (() => { const m = glowMat(facadeTex(1, 6, '#ffffff', '#2a3540')); m.color.copy(srgb(0.55, 0.42, 0.30)); return m; })());
  club.position.set(cx, groundH(cx, cz, landSDF(cx, cz)) - 0.2, cz); club.rotation.y = -ang + Math.PI / 2; scene.add(club); addSolidBox(cx, cz, club.rotation.y, 20, 9);
  const roof = new THREE.Mesh(new THREE.BoxGeometry(21.5, 0.4, 10.5), new THREE.MeshLambertMaterial({ color: srgb(0.18, 0.22, 0.2) }));
  roof.position.copy(club.position).y += 4.7; roof.rotation.y = club.rotation.y; scene.add(roof);
  const fp = new THREE.Group(); fp.position.set(cx - START.gx * 12, club.position.y, cz - START.gz * 12);
  addSolidCircle(fp.position.x, fp.position.z, 0.12);
  fp.add(new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.08, 9).translate(0, 4.5, 0), new THREE.MeshLambertMaterial({ color: 0xeeeeee })));
  const fc = document.createElement('canvas'); fc.width = 6; fc.height = 3; const fg = fc.getContext('2d');
  ['#ae1c28', '#ffffff', '#21468b'].forEach((c, i) => { fg.fillStyle = c; fg.fillRect(0, i, 6, 1); });
  const ft = new THREE.CanvasTexture(fc); ft.magFilter = THREE.NearestFilter; ft.colorSpace = THREE.SRGBColorSpace;
  const flag = new THREE.Mesh(new THREE.PlaneGeometry(1.8, 1.2, 8, 1).translate(0.9, 8.3, 0), new THREE.MeshLambertMaterial({ map: ft, side: THREE.DoubleSide }));
  fp.add(flag); scene.add(fp); window.__flag = flag;
  // sign on the lake side of the clubhouse (local +z faces the lake)
  {
    const c = document.createElement('canvas'); c.width = 1024; c.height = 200; const g = c.getContext('2d');
    g.fillStyle = '#1d3a5f'; g.fillRect(0, 0, 1024, 200); g.strokeStyle = '#e9d9a8'; g.lineWidth = 10; g.strokeRect(8, 8, 1008, 184);
    g.save(); g.translate(110, 100); g.scale(1.15, -1.15); lilyPath(g); g.fillStyle = '#f2e6c4'; g.fill('nonzero'); g.restore();
    g.fillStyle = '#f2e6c4'; g.font = 'bold 92px "Arial Black", Arial, sans-serif'; g.textBaseline = 'middle'; g.fillText('MAASGROEP 18', 205, 88);
    g.font = '600 34px Arial, sans-serif'; g.fillText('scouting · waterwerk · Kralingse Plas', 210, 160);
    const tex = new THREE.CanvasTexture(c); tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = 4;
    const signMat = new THREE.MeshLambertMaterial({ map: tex, emissiveMap: tex, emissive: 0x000000 }); signMat.userData.sign = true; GLOW_MATS.push(signMat);
    const sign = new THREE.Mesh(new THREE.PlaneGeometry(9, 1.76), signMat);
    sign.position.set(0, 3.35, 4.56); club.add(sign);
  }
  // benches along the water near the club (facing the lake) and a few lamp posts
  {
    const wood = new THREE.MeshLambertMaterial({ color: srgb(0.52, 0.36, 0.22) }), iron = new THREE.MeshStandardMaterial({ color: 0x2b2f33, roughness: 0.5, metalness: 0.6 });
    const glow = new THREE.MeshBasicMaterial({ color: 0xfff1c8 });
    const haloMat = (() => { const c = document.createElement('canvas'); c.width = c.height = 64; const g = c.getContext('2d'), gr = g.createRadialGradient(32, 32, 0, 32, 32, 32);
      gr.addColorStop(0, 'rgba(255,225,160,1)'); gr.addColorStop(0.3, 'rgba(255,200,120,0.45)'); gr.addColorStop(1, 'rgba(255,190,110,0)'); g.fillStyle = gr; g.fillRect(0, 0, 64, 64);
      const m = new THREE.SpriteMaterial({ map: new THREE.CanvasTexture(c), transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, opacity: 0 }); GLOW_MATS.push(m); return m; })();
    const benchG = new THREE.Group();
    const part = (w, h, d, x, y, z, m, rx = 0) => { const o = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m); o.position.set(x, y, z); o.rotation.x = rx; o.castShadow = true; benchG.add(o); };
    part(1.7, 0.05, 0.42, 0, 0.45, 0, wood); part(1.7, 0.32, 0.04, 0, 0.72, -0.23, wood, -0.15);
    for (const sx of [-0.7, 0.7]) { part(0.05, 0.45, 0.4, sx, 0.22, 0, iron); part(0.05, 0.36, 0.04, sx, 0.66, -0.24, iron, -0.15); }
    let nb = 0;
    for (const off of [-9, 9, -26, 26, -40]) {
      let x = START.sx + vx * off + START.gx * 7, z = START.sz + vz * off + START.gz * 7;
      for (let k = 0; k < 20 && landSDF(x, z) < 4; k++) { x += START.gx; z += START.gz; }
      if (landSDF(x, z) > 30) continue;
      const y = groundH(x, z, landSDF(x, z)), b = benchG.clone(); b.position.set(x, y, z); b.rotation.y = -Math.atan2(uz, ux) + Math.PI / 2; scene.add(b);
      addSolidBox(x, z, b.rotation.y, 1.7, 0.5); BENCHES.push([x, z, Math.atan2(ux, -uz), y + 0.47]); nb++;
      if (nb % 2) { // lamp post next to every other bench
        const lx = x + vx * 1.6, lz = z + vz * 1.6, lp = new THREE.Group(); lp.position.set(lx, groundH(lx, lz, landSDF(lx, lz)), lz);
        const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.08, 3.6, 8).translate(0, 1.8, 0), iron); pole.castShadow = true; lp.add(pole);
        const head = new THREE.Mesh(new THREE.CylinderGeometry(0.22, 0.12, 0.3, 8).translate(0, 3.7, 0), iron); lp.add(head);
        const bulb = new THREE.Mesh(new THREE.SphereGeometry(0.11, 10, 8).translate(0, 3.5, 0), glow); lp.add(bulb);
        const halo = new THREE.Sprite(haloMat); halo.position.y = 3.5; halo.scale.set(2.2, 2.2, 1); lp.add(halo);
        scene.add(lp); addSolidCircle(lx, lz, 0.1);
      }
    }
  }
  applyGlow();
  // Pannenkoekhuis De Nachtegaal (east)
  let [px, pz] = POI.pannenkoek; [px, pz] = placeOnLand(px, pz, 20);
  const pav = new THREE.Mesh(new THREE.BoxGeometry(16, 5, 10).translate(0, 2.5, 0), (() => { const m = glowMat(facadeTex(1, 5, '#ffffff', '#3a3a3a')); m.color.copy(srgb(0.62, 0.48, 0.34)); return m; })());
  pav.position.set(px, groundH(px, pz, landSDF(px, pz)) - 0.1, pz); pav.rotation.y = 0.5; scene.add(pav); addSolidBox(px, pz, 0.5, 16, 10);
  const pr = new THREE.Mesh(prismGeo(), new THREE.MeshLambertMaterial({ color: srgb(0.25, 0.2, 0.18), side: THREE.DoubleSide }));
  pr.scale.set(17, 4, 11); pr.position.copy(pav.position).y += 5; pr.rotation.y = 0.5; scene.add(pr);
}
