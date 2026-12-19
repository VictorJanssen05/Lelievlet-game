// ===================== RENDERER / SCENE =====================
const renderer = new THREE.WebGLRenderer({ antialias: Q.aa, powerPreference: 'high-performance' });
renderer.setPixelRatio(Q.dpr);
renderer.setSize(innerWidth, innerHeight);
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.05;
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.shadowMap.enabled = Q.shadows;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
$('app').appendChild(renderer.domElement);

const scene = new THREE.Scene();
const FOG = new THREE.Color().setRGB(0.70, 0.77, 0.83, THREE.SRGBColorSpace);
scene.fog = new THREE.FogExp2(FOG, 0.0003);
const camera = new THREE.PerspectiveCamera(55, innerWidth / innerHeight, 0.1, 12000);
camera.layers.enable(1);
camera.layers.enable(2); // sailors (not in the water reflection)

const sunAz = THREE.MathUtils.degToRad(212), sunEl = THREE.MathUtils.degToRad(27);
const sunDir = new THREE.Vector3(Math.sin(sunAz) * Math.cos(sunEl), Math.sin(sunEl), -Math.cos(sunAz) * Math.cos(sunEl));
const SUN_COL = new THREE.Color(1.0, 0.9, 0.75);

const GLOW_MATS = []; // materials with lit windows / lamps: glow in the evening (see setTimeOfDay)
const hemi = new THREE.HemisphereLight(0xc4dcff, 0x4c5a38, 1.15); scene.add(hemi);
const sun = new THREE.DirectionalLight(0xfff0dc, 2.7);
sun.castShadow = Q.shadows;
sun.shadow.mapSize.set(1024, 1024);
Object.assign(sun.shadow.camera, { left: -9, right: 9, top: 9, bottom: -9, near: 1, far: 80 });
sun.shadow.bias = -0.0005; sun.shadow.normalBias = 0.03;
sun.shadow.camera.layers.enable(2);
scene.add(sun, sun.target);
