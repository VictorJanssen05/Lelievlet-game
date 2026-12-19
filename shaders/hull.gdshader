shader_type spatial;
render_mode cull_disabled;

uniform float u_sheer[64];
uniform float u_rail[64];
uniform vec2 u_sx = vec2(-2.85, 0.1);
uniform vec3 u_red : source_color = vec3(0.36, 0.045, 0.075);
uniform vec3 u_yel : source_color = vec3(0.98, 0.72, 0.08);
uniform vec3 u_bei : source_color = vec3(0.56, 0.30, 0.12);
uniform float u_roughness = 0.42;

varying vec3 v_loc;

float h_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float h_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h_hash(i), h_hash(i + vec2(1.0, 0.0)), u.x),
		mix(h_hash(i + vec2(0.0, 1.0)), h_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	v_loc = VERTEX;
}

void fragment() {
	vec3 col = COLOR.rgb;
	float f = clamp((v_loc.x - u_sx.x) / max(u_sx.y, 1e-4), 0.0, 62.99);
	int i = int(f);
	float u = f - float(i);
	float ys = mix(u_sheer[i], u_sheer[i + 1], u);
	float yr = mix(u_rail[i], u_rail[i + 1], u);

	// Procedural wood grain for gunwale rail & interior floor/benches
	float grain = h_noise(vec2(v_loc.x * 6.0, v_loc.z * 38.0 + v_loc.y * 28.0));
	float fine = h_noise(vec2(v_loc.x * 24.0, v_loc.y * 42.0));

	// Outer hull vertices carry wine-red vertex color (high R, very low G)
	bool is_outer = (COLOR.r > 0.08 && COLOR.g < 0.03);
	float rough = u_roughness;
	float metal = 0.02;
	float cc = 0.22;
	float cc_r = 0.30;

	if (is_outer) {
		vec3 c = u_red * (0.94 + 0.12 * fine);
		float e = max(fwidth(v_loc.y) * 0.8, 0.003);
		float stripe_m = 1.0 - smoothstep(0.026 - e, 0.026 + e, abs(v_loc.y - yr));
		float rail_m = smoothstep(ys - 0.054 - e, ys - 0.054 + e, v_loc.y);
		float anti_m = 1.0 - smoothstep(-0.062 - e, -0.062 + e, v_loc.y);

		c = mix(c, u_yel, stripe_m);
		c = mix(c, u_bei * (0.85 + 0.30 * grain), rail_m);
		c = mix(c, vec3(0.015, 0.018, 0.028), anti_m);

		// Realistic wet-hull sheen band near the waterline
		float wet = (1.0 - smoothstep(-0.02, 0.20, v_loc.y)) * (1.0 - rail_m);
		c *= mix(1.0, 0.78, wet * 0.65);

		col = c;
		rough = mix(mix(0.24, 0.38, rail_m), 0.09, wet);
		metal = mix(mix(0.14, 0.02, rail_m), 0.18, stripe_m);
		cc = mix(mix(0.72, 0.45, rail_m), 0.94, wet);
		cc_r = mix(0.14, 0.05, wet);
	} else {
		// Rich varnished interior woodwork + subtle bilge AO
		float bilge_ao = smoothstep(-0.24, 0.26, v_loc.y);
		col = col * (0.76 + 0.24 * bilge_ao) * (0.88 + 0.22 * grain);
		rough = 0.34 + 0.12 * (1.0 - grain);
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	CLEARCOAT = cc;
	CLEARCOAT_ROUGHNESS = cc_r;
}
