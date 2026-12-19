// ===================== START POINT (Maasgroep 18 marina) =====================
const moored = [];
const START = (() => { // the Maasgroep 18 marina on the west shore
  let x = POI.scout[0], z = POI.scout[1] + 60;
  for (let i = 0; i < 400 && landSDF(x, z) > 0; i++) x += 2;      // walk east to the shoreline
  const sx = x, sz = z, g = landGrad(x, z);
  return { x: sx - g[0] * 30, z: sz - g[1] * 30, sx, sz, gx: g[0], gz: g[1] };
})();
