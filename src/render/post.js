// ===================== POST (bloom + grade) =====================
const composer = new EffectComposer(renderer, new THREE.WebGLRenderTarget(innerWidth, innerHeight, { type: THREE.HalfFloatType, samples: Q.aa ? 4 : 0 }));
composer.setPixelRatio(Q.dpr);
composer.addPass(new RenderPass(scene, camera));
composer.addPass(new ShaderPass({ // remove NaN/Inf pixels so the bloom can never smear them into black blocks
  uniforms: { tDiffuse: { value: null } },
  vertexShader: 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }',
  fragmentShader: `uniform sampler2D tDiffuse; varying vec2 vUv;
    void main(){ vec4 c = texture2D(tDiffuse, vUv);
      if (!(c.r == c.r && c.g == c.g && c.b == c.b) || any(greaterThan(abs(c.rgb), vec3(1e4)))) c = vec4(0.0, 0.0, 0.0, 1.0);
      gl_FragColor = vec4(min(c.rgb, vec3(40.0)), 1.0); }`,
}));
const bloom = new UnrealBloomPass(new THREE.Vector2(innerWidth / 2, innerHeight / 2), isMobile ? 0.28 : 0.38, 0.55, 0.92);
composer.addPass(bloom);
composer.addPass(new ShaderPass({
  uniforms: { tDiffuse: { value: null } },
  vertexShader: 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }',
  fragmentShader: `uniform sampler2D tDiffuse; varying vec2 vUv;
    void main(){ vec4 c = texture2D(tDiffuse, vUv);
      float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
      c.rgb = mix(vec3(l), c.rgb, 1.08);                 // a touch more colour
      c.rgb *= vec3(1.03, 1.0, 0.97);                    // warm afternoon
      vec2 d = vUv - 0.5; c.rgb *= 1.0 - dot(d, d) * 0.45; // soft vignette
      gl_FragColor = c; }`,
}));
composer.addPass(new OutputPass());
