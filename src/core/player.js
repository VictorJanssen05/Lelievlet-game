// ===================== PLAYER BOAT =====================
const world = new CANNON.World({ gravity: new CANNON.Vec3(0, -9.81, 0) });
world.allowSleep = false;
const B = createBoatBody(world);
const player = buildLelievlet({ logo: true, crew: false }); // the sailors are added in walker.js
scene.add(player.group);
function resetBoat() {
  // beam reach heading away from the club
  const wf = ENV.windFrom, out = Math.atan2(-START.gx, START.gz); // compass bearing of "into the lake"
  let best = wf + Math.PI / 2, d1 = Math.abs(Math.sin((wf + Math.PI / 2 - out) / 2)), d2 = Math.abs(Math.sin((wf - Math.PI / 2 - out) / 2));
  if (d2 < d1) best = wf - Math.PI / 2;
  B.body.position.set(START.x, 0.15, START.z);
  B.body.quaternion.setFromAxisAngle(new CANNON.Vec3(0, 1, 0), Math.PI / 2 - best);
  B.body.velocity.setZero(); B.body.angularVelocity.setZero();
  B.boom = 0; B.jib = 0; B.rudder = 0; B.awx = B.awz = undefined; wake.length = 0;
  input.sheet = 0.45; input.jibSheet = 0.45; input.player = 0;
  input.board = 1; B.board = 1; $('boardBtn').textContent = '⬇ Zwaard neer';
  input.jibMode = 'normal'; $('jibBtn').textContent = JIB_MODES.normal;
  assist.hold = null; assist.idle = 0; // course keeping must not steer back to the heading from before the reset
}
function rightBoat() { // capsized: put the boat upright where it is, same heading, sheets eased
  const f = B.body.quaternion.vmult(new CANNON.Vec3(1, 0, 0)), hdg = Math.atan2(f.x, -f.z);
  B.body.position.y = 0.15;
  B.body.quaternion.setFromAxisAngle(new CANNON.Vec3(0, 1, 0), Math.PI / 2 - hdg);
  B.body.velocity.setZero(); B.body.angularVelocity.setZero();
  B.awx = B.awz = undefined; input.sheet = 1; input.jibSheet = 1;
  assist.hold = null; assist.idle = 0;
  flashTip('Rechtgezet. De schoten zijn gevierd: trek ze rustig weer aan.');
}
