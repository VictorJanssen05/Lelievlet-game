// ===================== REFLECTION =====================
const reflCam = new THREE.PerspectiveCamera(); reflCam.matrixAutoUpdate = false; reflCam.matrixWorldAutoUpdate = false;
const MIRROR = new THREE.Matrix4().makeScale(1, -1, 1), FLIPX = new THREE.Matrix4().makeScale(-1, 1, 1);
const clipPlane = new THREE.Plane(new THREE.Vector3(0, 1, 0), 0.08);
function renderReflection() {
  camera.updateMatrixWorld();
  reflCam.matrixWorld.multiplyMatrices(MIRROR, camera.matrixWorld);
  reflCam.matrixWorldInverse.copy(reflCam.matrixWorld).invert();
  reflCam.projectionMatrix.multiplyMatrices(FLIPX, camera.projectionMatrix);
  reflCam.projectionMatrixInverse.copy(reflCam.projectionMatrix).invert();
  const sh = renderer.shadowMap.autoUpdate; renderer.shadowMap.autoUpdate = false;
  streaks.visible = false; spray.visible = false;
  renderer.setRenderTarget(reflRT); renderer.clippingPlanes = [clipPlane];
  renderer.render(scene, reflCam);
  renderer.clippingPlanes = []; renderer.setRenderTarget(null);
  renderer.shadowMap.autoUpdate = sh; streaks.visible = true; spray.visible = true;
}
