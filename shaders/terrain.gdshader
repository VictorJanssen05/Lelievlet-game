shader_type spatial;

uniform sampler2D t_gras : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float u_gras = 0.0;   // grastextuur op groene grond (uit op beeldkwaliteit Laag)

varying vec3 v_world;

float t_hash(vec2 p) {   // zonder sin(): die gaf door afronding harde blokken
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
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

	if (u_gras > 0.0) {
		float groen = smoothstep(0.0, 0.05, COLOR.g - COLOR.r);
		float ver = length(VERTEX);
		float g1 = texture(t_gras, v_world.xz * 0.45).g;
		float g2 = texture(t_gras, v_world.zx * 0.061 + 0.3).g;
		float g = mix(g1 * 2.6, 1.0, smoothstep(8.0, 70.0, ver)) * mix(0.55 + g2 * 1.6, 1.0, smoothstep(80.0, 500.0, ver));
		detail *= mix(1.0, clamp(g, 0.25, 1.9), groen * u_gras);
	}

	// Damp dark shoreline bank & wet sheen near water level y = 0
	float wet = 1.0 - smoothstep(0.02, 0.55, v_world.y);
	vec3 col = COLOR.rgb * detail;
	col = mix(col, col * vec3(0.42, 0.40, 0.36), wet * 0.72);

	ALBEDO = col;
	ROUGHNESS = mix(0.92 - 0.10 * n_fine, 0.24, wet * 0.85);
	METALLIC = 0.0;
}
