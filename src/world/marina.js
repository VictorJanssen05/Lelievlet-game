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
    for (let f = 0; f < 4; f++) for (const sd of [-1, 1]) { // moored lelievlets on both sides
      if (moored.length >= (isMobile ? 14 : 26) || rnd() < 0.25) continue;
      const b = buildLelievlet({ logo: false, crew: false, lowDetail: true });
      b.parts.main.visible = b.parts.jib.visible = false;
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
  const club = new THREE.Mesh(new THREE.BoxGeometry(20, 4.5, 9).translate(0, 2.25, 0), new THREE.MeshLambertMaterial({ map: facadeTex(1, 6, '#ffffff', '#2a3540'), color: srgb(0.55, 0.42, 0.30) }));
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
  // Pannenkoekhuis De Nachtegaal (east)
  let [px, pz] = POI.pannenkoek; [px, pz] = placeOnLand(px, pz, 20);
  const pav = new THREE.Mesh(new THREE.BoxGeometry(16, 5, 10).translate(0, 2.5, 0), new THREE.MeshLambertMaterial({ map: facadeTex(1, 5, '#ffffff', '#3a3a3a'), color: srgb(0.62, 0.48, 0.34) }));
  pav.position.set(px, groundH(px, pz, landSDF(px, pz)) - 0.1, pz); pav.rotation.y = 0.5; scene.add(pav); addSolidBox(px, pz, 0.5, 16, 10);
  const pr = new THREE.Mesh(prismGeo(), new THREE.MeshLambertMaterial({ color: srgb(0.25, 0.2, 0.18), side: THREE.DoubleSide }));
  pr.scale.set(17, 4, 11); pr.position.copy(pav.position).y += 5; pr.rotation.y = 0.5; scene.add(pr);
}
