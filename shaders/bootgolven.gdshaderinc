// Boat waves (Kelvin wake) from scripts/render/boat_waves.gd: a height field in metres on a square
// around the player's boat, computed on the GPU from linear water-wave theory every frame.
uniform sampler2D u_bw : filter_linear, repeat_disable;
uniform vec4 u_bw_dom = vec4(0.0, 0.0, 1.0, 0.0);   // origin x, origin z, size (m), texel (m)
uniform bool u_bw_on = false;
uniform float u_bw_gain = 1.0;                       // 1 = real height (only for checks)

vec2 bw_uv(vec2 p) {
	return (p - u_bw_dom.xy) / u_bw_dom.z;
}

// 1 inside, fading to 0 over the outer 8 % so the square never shows.
float bw_edge(vec2 uv) {
	vec2 e = smoothstep(vec2(0.0), vec2(0.08), uv) * (1.0 - smoothstep(vec2(0.92), vec2(1.0), uv));
	return e.x * e.y;
}

float bw_h(vec2 p) {
	if (!u_bw_on) {
		return 0.0;
	}
	vec2 uv = bw_uv(p);
	if (uv.x <= 0.0 || uv.y <= 0.0 || uv.x >= 1.0 || uv.y >= 1.0) {
		return 0.0;
	}
	return textureLod(u_bw, uv, 0.0).r * bw_edge(uv) * u_bw_gain;
}

// Surface slope (dh/dx, dh/dz) by central differences across a single texel.
vec2 bw_grad(vec2 p) {
	if (!u_bw_on) {
		return vec2(0.0);
	}
	float e = u_bw_dom.w * 0.5;
	if (e <= 0.0) { return vec2(0.0); }
	return vec2(bw_h(p + vec2(e, 0.0)) - bw_h(p - vec2(e, 0.0)), bw_h(p + vec2(0.0, e)) - bw_h(p - vec2(0.0, e))) / (2.0 * e);
}
