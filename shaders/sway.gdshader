shader_type spatial;
render_mode cull_disabled;

uniform float u_sway_t = 0.0;
uniform float u_amount = 0.012;

varying vec3 v_wpos;

float f_hash(vec2 p) {   // zonder sin(): die gaf door afronding harde blokken
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float f_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(f_hash(i), f_hash(i + vec2(1.0, 0.0)), u.x),
		mix(f_hash(i + vec2(0.0, 1.0)), f_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	vec3 ip = MODEL_MATRIX[3].xyz;
	float h = max(VERTEX.y + 1.0, 0.0);
	float sw = sin(u_sway_t * 1.6 + ip.x * 0.11 + ip.z * 0.07) * 0.6 + sin(u_sway_t * 3.1 + ip.x * 0.3) * 0.25;
	VERTEX.x += sw * u_amount * h * h;
	VERTEX.z += sw * (u_amount * 0.6) * h * h;
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float leaf = f_noise(v_wpos.xz * 1.6 + v_wpos.y * 1.3);
	vec3 col = COLOR.rgb * (0.74 + 0.42 * leaf);
	ALBEDO = col;
	ROUGHNESS = 0.84 - 0.14 * leaf;
	METALLIC = 0.0;
	// Warm golden-hour backlit foliage translucency
	BACKLIGHT = col * vec3(1.1, 0.72, 0.34) * 0.48;
}
