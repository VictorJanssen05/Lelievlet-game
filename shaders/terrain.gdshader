shader_type spatial;

varying vec3 v_world;

float t_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float t_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(t_hash(i), t_hash(i + vec2(1.0, 0.0)), u.x),
		mix(t_hash(i + vec2(0.0, 1.0)), t_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n_macro = t_noise(v_world.xz * 0.08);
	float n_mid = t_noise(v_world.xz * 0.45);
	float n_fine = t_noise(v_world.xz * 2.6);
	float detail = 0.78 + 0.24 * n_macro + 0.14 * n_mid + 0.08 * n_fine;

	// Damp dark shoreline bank & wet sheen near water level y = 0
	float wet = 1.0 - smoothstep(0.02, 0.55, v_world.y);
	vec3 col = COLOR.rgb * detail;
	col = mix(col, col * vec3(0.42, 0.40, 0.36), wet * 0.72);

	ALBEDO = col;
	ROUGHNESS = mix(0.92 - 0.10 * n_fine, 0.24, wet * 0.85);
	METALLIC = 0.0;
}
