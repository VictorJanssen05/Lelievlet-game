// ===================== SKY =====================
const NOISE_GLSL = `
float hsh(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vns(vec2 p){ vec2 i = floor(p), f = fract(p); vec2 u = f*f*(3.0-2.0*f);
  float a = hsh(i), b = hsh(i+vec2(1.0,0.0)), c = hsh(i+vec2(0.0,1.0)), d = hsh(i+vec2(1.0,1.0));
  return a + (b-a)*u.x + (c-a)*u.y + (a-b-c+d)*u.x*u.y; }
`;
const skyMat = new THREE.ShaderMaterial({
  side: THREE.BackSide, depthWrite: false, fog: false,
  uniforms: { uSun: { value: sunDir }, uTime: { value: 0 }, uWind: { value: new THREE.Vector2(1, 0) }, uFog: { value: FOG } },
  vertexShader: `varying vec3 vDir; void main(){ vDir = position; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }`,
  fragmentShader: `
  uniform vec3 uSun; uniform float uTime; uniform vec2 uWind; uniform vec3 uFog; varying vec3 vDir;
  ${NOISE_GLSL}
  float fbm(vec2 p){ float a = 0.5, s = 0.0; for (int i = 0; i < 5; i++){ s += a * vns(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; } return s; }
  void main(){
    vec3 d = normalize(vDir); float y = d.y;
    vec3 zen = vec3(0.11, 0.27, 0.62), hor = vec3(0.62, 0.74, 0.86);
    vec3 col = mix(zen, hor, pow(1.0 - max(y, 0.0), 3.5));
    float sd = max(dot(d, uSun), 0.0);
    col += vec3(1.0, 0.82, 0.55) * (pow(sd, 6.0) * 0.28 + pow(sd, 90.0) * 0.8);
    if (y > 0.0) {
      vec2 uv = d.xz / (y + 0.10) * 1.1 + uWind * uTime * 0.0025;
      float c = fbm(uv), c2 = fbm(uv * 0.37 + 3.1);
      float cov = smoothstep(0.52, 0.82, c * 0.72 + c2 * 0.5);
      float lit = clamp(0.55 + (c - fbm(uv + uSun.xz * 0.22)) * 3.5, 0.0, 1.0);
      vec3 cc = mix(vec3(0.50, 0.55, 0.64), vec3(1.05, 1.0, 0.95), lit) + vec3(1.0, 0.75, 0.45) * pow(sd, 10.0) * 0.5;
      col = mix(col, cc, cov * smoothstep(0.0, 0.2, y));
    } else col = mix(hor, vec3(0.30, 0.36, 0.33), clamp(-y * 5.0, 0.0, 1.0));
    col += vec3(1.0, 0.94, 0.82) * smoothstep(0.99955, 0.99975, sd) * 14.0;
    gl_FragColor = vec4(col, 1.0);
    #include <tonemapping_fragment>
    #include <colorspace_fragment>
    gl_FragColor.rgb = mix(gl_FragColor.rgb, uFog, pow(1.0 - abs(y), 14.0) * 0.75);
  }`,
});
const sky = new THREE.Mesh(new THREE.SphereGeometry(7000, 40, 20), skyMat);
sky.frustumCulled = false; sky.renderOrder = -10;
scene.add(sky);
