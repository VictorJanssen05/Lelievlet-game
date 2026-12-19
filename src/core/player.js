// ===================== PLAYER BOAT =====================
const world = new CANNON.World({ gravity: new CANNON.Vec3(0, -9.81, 0) });
world.allowSleep = false;
const B = createBoatBody(world);
const player = buildLelievlet({ logo: true, crew: true });
scene.add(player.group);
function resetBoat() {
  // beam reach heading away from the club
  const wf = ENV.windFrom, out = Math.atan2(-START.gx, START.gz); // compass bearing of "into the lake"
  let best = wf + Math.PI / 2, d1 = Math.abs(Math.sin((wf + Math.PI / 2 - out) / 2)), d2 = Math.abs(Math.sin((wf - Math.PI / 2 - out) / 2));
  if (d2 < d1) best = wf - Math.PI / 2;
  B.body.position.set(START.x, 0.15, START.z);
  B.body.quaternion.setFromAxisAngle(new CANNON.Vec3(0, 1, 0), Math.PI / 2 - best);
  B.body.velocity.setZero(); B.body.angularVelocity.setZero();
  B.boom = 0; input.sheet = 0.45; wake.length = 0;
}
