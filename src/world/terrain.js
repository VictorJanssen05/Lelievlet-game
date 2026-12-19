// ===================== GROUND =====================
{
  const seg = Q.ground, geo = new THREE.PlaneGeometry(SDF_SIZE, SDF_SIZE, seg, seg); geo.rotateX(-Math.PI / 2);
  const p = geo.attributes.position, cols = new Float32Array(p.count * 3), c = new THREE.Color();
  for (let i = 0; i < p.count; i++) {
    const x = p.getX(i), z = p.getZ(i), s = landSDF(x, z), y = groundH(x, z, s);
    p.setY(i, y);
    const n = fbm2(x / 35, z / 35), l = luAt(x, z);
    if (s < 0) c.copy(srgb(0.26, 0.23, 0.15));
    else if (isBeach(x, z, s) || (l === 5 && s < 90)) c.copy(srgb(0.82, 0.74, 0.55));
    else if (s < 3.5) c.copy(srgb(0.40, 0.37, 0.25));
    else if (l === 4) c.copy(srgb(0.62, 0.59, 0.52));               // paden
    else if (l === 6) c.copy(srgb(0.70, 0.33, 0.20));               // tennisbanen
    else if (l === 3) c.copy(srgb(0.44, 0.43, 0.41)).lerp(srgb(0.32, 0.42, 0.22), n * 0.5);
    else if (l === 2) c.copy(srgb(0.38, 0.55, 0.22)).lerp(srgb(0.45, 0.6, 0.26), n);
    else c.copy(srgb(0.20, 0.30, 0.12)).lerp(srgb(0.26, 0.36, 0.15), n);
    cols.set([c.r, c.g, c.b], i * 3);
  }
  geo.setAttribute('color', new THREE.BufferAttribute(cols, 3));
  geo.computeVertexNormals();
  const ground = new THREE.Mesh(geo, new THREE.MeshLambertMaterial({ vertexColors: true }));
  ground.receiveShadow = Q.shadows;
  scene.add(ground);
  const far = new THREE.Mesh(new THREE.RingGeometry(1150, 9000, 64, 1).rotateX(-Math.PI / 2), new THREE.MeshLambertMaterial({ color: srgb(0.30, 0.40, 0.22) }));
  far.position.y = 0.55; scene.add(far);
}
