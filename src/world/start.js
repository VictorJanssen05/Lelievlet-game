// ===================== START POINT (Maasgroep 18 marina) =====================
const moored = [];
const PIERS = [];
const BENCHES = [];
const PENNANTS = []; // little flags on the jetty heads (animated in loop.js) // [x, z, yaw (compass, the way you look), seat height] // jetties as segments [x0, z0, x1, z1, half width] for collisions
const START = (() => { // the Maasgroep 18 marina on the west shore
  let x = POI.scout[0], z = POI.scout[1] + 60;
  for (let i = 0; i < 400 && landSDF(x, z) > 0; i++) x += 2;      // walk east to the shoreline
  const sx = x, sz = z, g = landGrad(x, z);
  return { x: sx - g[0] * 38, z: sz - g[1] * 38,  // just past the end of the 30 m jetty
    sx, sz, gx: g[0], gz: g[1] };
})();
