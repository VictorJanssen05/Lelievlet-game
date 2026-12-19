// ===================== RESIZE =====================
const resV = new THREE.Vector2();
function onResize() {
  camera.aspect = innerWidth / innerHeight; camera.updateProjectionMatrix();
  renderer.setSize(innerWidth, innerHeight);
  renderer.getDrawingBufferSize(resV); waterUniforms.uRes.value.copy(resV);
  reflRT.setSize(Math.max(64, Math.floor(resV.x * Q.refl)), Math.max(64, Math.floor(resV.y * Q.refl)));
  if (typeof composer !== 'undefined') { composer.setSize(innerWidth, innerHeight); bloom.resolution.set(innerWidth / 2, innerHeight / 2); }
}
addEventListener('resize', onResize); onResize();
