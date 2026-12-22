shader_type spatial;
render_mode cull_disabled;
// Rietdek: rechte halmen naar beneden, in lagen, bovenop verweerd en met wat mos.
varying vec3 v_p;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float ruis(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	v_p = VERTEX;
}

void fragment() {
	vec3 n = normalize(cross(dFdy(v_p), dFdx(v_p)));
	float u = abs(n.x) > abs(n.z) ? v_p.z : v_p.x;
	float w = max(fwidth(u), fwidth(v_p.y));
	float halm = mix(ruis(vec2(u * 70.0, v_p.y * 3.0)), 0.5, smoothstep(0.01, 0.05, w));
	float bos = ruis(vec2(u * 9.0, v_p.y * 1.2));
	float vlek = ruis(vec2(u * 0.7 + 3.0, v_p.y * 0.35));
	float laag = mix(smoothstep(0.0, 0.12, fract(v_p.y / 0.42 + 0.15 * bos)), 0.9, smoothstep(0.05, 0.2, w));
	vec3 c = mix(vec3(0.115, 0.095, 0.068), vec3(0.27, 0.235, 0.17), 0.45 * halm + 0.35 * bos + 0.2 * vlek);
	c = mix(c, vec3(0.09, 0.105, 0.05), smoothstep(0.62, 0.85, vlek) * 0.45);
	ALBEDO = c * (0.75 + 0.25 * laag);
	ROUGHNESS = 0.96;
	SPECULAR = 0.15;
}
