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

// Surface slope (dh/dx, dh/dz) by central differences over two texels: smooth, no facets on a high wave.
vec2 bw_grad(vec2 p) {
	if (!u_bw_on) {
		return vec2(0.0);
	}
	float e = u_bw_dom.w;
	if (e <= 0.0) { return vec2(0.0); }
	return vec2(bw_h(p + vec2(e, 0.0)) - bw_h(p - vec2(e, 0.0)), bw_h(p + vec2(0.0, e)) - bw_h(p - vec2(0.0, e))) / (2.0 * e);
}

// Straight-track fallback for players outside the live grid or without a free
// history slot. RGB stores height (mm), aft and lateral derivatives (1/400).
uniform sampler2D u_far_bw : filter_linear, repeat_disable;
uniform int u_far_count = 0;
uniform vec4 u_far_boats[7]; // world xz, direction of travel
uniform vec3 u_far_speed[7]; // m/s, represented in local height field, times linear theory (Kielzog.ver_schaal)

// Capillary roughness at the two shoulders of the bow wave, along lines that lie on the water: every
// stretch stays where it was made and runs on in the direction of then (scripts/render/boeg_golf.gd).
// Only guides the light, never adds displacement or white paint.
const int ARM_P = 16;
uniform int u_arm_n = 0;
uniform vec4 u_arm[256];        // x, z, strength, metres behind the bow: 8 boats x 2 arms x 16 points
uniform vec4 u_arm_cirkel[8];   // x, z, radius around the arms of a boat

float bw_arms(vec2 p) {
	if (!u_bw_on) { return 0.0; }
	// Inside the live grid the water itself makes the V. The lines are only for boats further away.
	float far_part = 1.0 - bw_edge(bw_uv(p));
	if (far_part <= 0.0) { return 0.0; }
	float best = 0.0;
	for (int n = 0; n < u_arm_n; n++) {
		vec4 c = u_arm_cirkel[n];
		vec2 dc = p - c.xy;
		if (dot(dc, dc) > c.z * c.z) { continue; }
		for (int k = 0; k < 2; k++) {
			float side = k == 0 ? 1.0 : -1.0;
			int i0 = (n * 2 + k) * ARM_P;
			vec4 a = u_arm[i0];
			for (int i = 1; i < ARM_P; i++) {
				vec4 b = u_arm[i0 + i];
				vec2 ab = b.xy - a.xy;
				vec2 ap = p - a.xy;
				float f = clamp(dot(ap, ab) / max(dot(ab, ab), 1e-5), 0.0, 1.0);
				float strength = mix(a.z, b.z, f);
				float run = mix(a.w, b.w, f);
				float d = length(ap - ab * f);
				// Narrow leading edge on the outside, gentler fall-off into the disturbed water.
				float out_dist = d * sign(ab.y * ap.x - ab.x * ap.y) * side;
				float width = mix(0.13 + 0.034 * run, 0.078 + 0.018 * run, smoothstep(-0.06, 0.06, out_dist));
				float offset = d / width;
				float envelope = smoothstep(0.0, 0.85, run) * (1.0 - smoothstep(4.5, 17.0, run));
				best = max(best, strength * envelope * exp(-offset * offset));
				a = b;
			}
		}
	}
	return best * far_part;
}

vec3 bw_remote(vec2 p) {
	if (!u_bw_on) { return vec3(0.0); }
	vec3 total = vec3(0.0);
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
		if (weight < 0.001) { continue; }
		weight *= smoothstep(0.5, 1.0, speed) * smoothstep(-4.0, -2.6, aft)
			* (1.0 - smoothstep(21.0, 27.75, aft)) * (1.0 - smoothstep(9.0, 11.75, abs(across)));
		float layer = clamp((speed - 0.75) * 4.0, 0.0, 15.0);
		float base = min(floor(layer), 14.0);
		vec2 uv = (vec2((aft + 4.0) * 4.0, abs(across) * 4.0 + base * 48.0) + 0.5) / vec2(128.0, 768.0);
		vec3 sample0 = textureLod(u_far_bw, uv, 0.0).rgb;
		vec3 sample1 = textureLod(u_far_bw, uv + vec2(0.0, 0.0625), 0.0).rgb;
		vec3 field = (mix(sample0, sample1, layer - base) * 255.0 - 128.0) * vec3(0.001, 0.0025, 0.0025);
		total += weight * u_far_speed[i].z * vec3(field.x, -field.y * boat.zw + sign(across) * field.z * side);
	}
	return total * u_bw_gain;
}

// Resolve the actual small divergent crests against the wind ripples. The
// height field and the threshold for breaking foam are left untouched.
vec2 bw_optics(float height, vec2 slope, float dist) {
	float contrast = 1.0 - smoothstep(65.0, 175.0, dist);
	float face = smoothstep(0.009, 0.09, length(slope));
	// Rises on over the whole height, so a wave of 20 cm keeps its round shape and is no flat light patch.
	float crest = 0.4 * smoothstep(0.002, 0.018, height) + 0.6 * smoothstep(0.02, 0.30, height);
	float trough = 0.4 * smoothstep(0.002, 0.018, -height) + 0.6 * smoothstep(0.02, 0.30, -height);
	return contrast * vec2(max(face, crest), crest - 0.72 * trough);
}
