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

// Straight-track fallback for players outside the live grid or without a free
// history slot. RGB stores height (mm), aft and lateral derivatives (1/400).
uniform sampler2D u_far_bw : filter_linear, repeat_disable;
uniform int u_far_count = 0;
uniform vec4 u_far_boats[7]; // world xz, direction of travel
uniform vec2 u_far_speed[7]; // m/s, represented in local height field

// Capillary roughness at the two shoulders of the bow wave. Measure aft
// from the 4.7 m waterline entry. Slope samples follow EigenGolf.kelvinhoek
// at 2 m depth. Only guide the light, never add displacement or white paint.
float bw_shoulders(float aft, float across, float speed) {
	float run = aft + 2.35;
	if (speed < 0.55 || run < 0.0 || run > 17.0) { return 0.0; }
	float slope = 0.354 + 0.013 * smoothstep(2.5, 3.0, speed)
		+ 0.073 * smoothstep(3.0, 3.5, speed) + 0.264 * smoothstep(3.5, 4.0, speed)
		+ 0.466 * smoothstep(4.0, 4.25, speed);
	float line = run * slope + 0.44 * smoothstep(0.0, 1.5, run);
	// Narrow leading edge, gentler fall-off into the disturbed water.
	float side_dist = abs(across) - line;
	float width = mix(0.13 + 0.034 * run, 0.078 + 0.018 * run, smoothstep(-0.06, 0.06, side_dist));
	float offset = side_dist / width;
	float envelope = smoothstep(0.0, 0.85, run) * (1.0 - smoothstep(4.5, 17.0, run));
	return smoothstep(0.55, 2.1, speed) * envelope * exp(-offset * offset);
}

vec4 bw_remote(vec2 p) {
	if (!u_bw_on) { return vec4(0.0); }
	vec3 total = vec3(0.0);
	vec2 local_d = p - u_boat.xy;
	float shoulder = bw_shoulders(-dot(local_d, u_boat_dir),
		dot(local_d, vec2(-u_boat_dir.y, u_boat_dir.x)), u_boat.w);
	float grid = bw_edge(bw_uv(p));
	for (int i = 0; i < u_far_count; i++) {
		float weight = 1.0 - grid * u_far_speed[i].y;

		vec4 boat = u_far_boats[i];
		vec2 d = p - boat.xy;
		vec2 side = vec2(-boat.w, boat.z);
		float aft = -dot(d, boat.zw);
		float across = dot(d, side);
		if (aft < -4.0 || aft > 27.75 || abs(across) > 11.75) { continue; }
		float speed = u_far_speed[i].x;
		shoulder = max(shoulder, bw_shoulders(aft, across, speed));
		if (weight < 0.001) { continue; }
		weight *= smoothstep(0.5, 1.0, speed) * smoothstep(-4.0, -2.6, aft)
			* (1.0 - smoothstep(21.0, 27.75, aft)) * (1.0 - smoothstep(9.0, 11.75, abs(across)));
		float layer = clamp((speed - 0.75) * 4.0, 0.0, 15.0);
		float base = min(floor(layer), 14.0);
		vec2 uv = (vec2((aft + 4.0) * 4.0, abs(across) * 4.0 + base * 48.0) + 0.5) / vec2(128.0, 768.0);
		vec3 sample0 = textureLod(u_far_bw, uv, 0.0).rgb;
		vec3 sample1 = textureLod(u_far_bw, uv + vec2(0.0, 0.0625), 0.0).rgb;
		vec3 field = (mix(sample0, sample1, layer - base) * 255.0 - 128.0) * vec3(0.001, 0.0025, 0.0025);
		total += weight * vec3(field.x, -field.y * boat.zw + sign(across) * field.z * side);
	}
	return vec4(total * u_bw_gain, shoulder);
}

// Resolve the actual small divergent crests against the wind ripples. The
// height field and the threshold for breaking foam are left untouched.
vec2 bw_optics(float height, vec2 slope, float dist) {
	float contrast = 1.0 - smoothstep(65.0, 175.0, dist);
	float face = smoothstep(0.009, 0.058, length(slope));
	float crest = smoothstep(0.002, 0.018, height);
	float trough = smoothstep(0.002, 0.018, -height);
	return contrast * vec2(max(face, crest), crest - 0.72 * trough);
}
