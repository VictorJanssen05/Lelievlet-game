shader_type sky;

uniform vec3 u_sun = vec3(-0.47, 0.45, 0.76);
#include "res://shaders/daglicht.gdshaderinc"
uniform vec2 u_drift = vec2(0.0);

float hsh(vec2 p) {   // zonder sin(): die gaf door afronding harde blokken
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vns(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hsh(i);
	float b = hsh(i + vec2(1.0, 0.0));
	float c = hsh(i + vec2(0.0, 1.0));
	float d = hsh(i + vec2(1.0, 1.0));
	return a + (b - a) * u.x + (c - a) * u.y + (a - b - c + d) * u.x * u.y;
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * vns(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float sd = clamp(dot(d, u_sun), 0.0, 1.0);
	vec3 radiance = daylight(d, u_sun);
	if (d.y > 0.0) {
		// Project onto two cloud decks. Lose detail gradually in the horizon haze.
		vec2 plane = d.xz / (d.y + 0.055);
		vec2 p = plane * 2.15 - u_drift;
		vec2 billow = vec2(vns(p * 1.65), vns(p * 1.65 + 27.1));
		p += 0.34 * (billow - 0.5);
		float field = fbm(p);
		float edge = 0.62 - 0.32 * u_cover;
		float density = smoothstep(edge - 0.06, edge + 0.11, field);
		float depth = smoothstep(edge + 0.02, edge + 0.24, field);
		float sunward = vns(p + 0.19 * u_sun.xz);
		if (!AT_CUBEMAP_PASS) {
			sunward = fbm(p + 0.19 * u_sun.xz);
			vec2 high = plane * vec2(1.2, 5.0) - u_drift * vec2(0.25, 1.04);
			float veil = smoothstep(0.48, 0.79, fbm(high + field * 0.38));
			radiance = mix(radiance, vec3(1.14, 1.18, 1.23), veil * 0.38);
			radiance += vec3(1.0, 0.89, 0.69) * (2.1 * pow(sd, 480.0)
				+ 16.0 * smoothstep(0.999978, 0.999993, sd)) * (1.0 - 0.7 * u_cover);
		}
		float rim = clamp((field - sunward) * 3.8, 0.0, 1.0);
		vec3 shade = mix(vec3(0.43, 0.53, 0.66), vec3(0.22, 0.28, 0.36), u_cover);
		vec3 lit = vec3(1.32, 1.31, 1.26) * (1.0 - 0.43 * u_cover);
		vec3 cloud = mix(lit, shade, 0.14 + 0.86 * depth);
		cloud += vec3(1.0, 0.91, 0.77) * rim * (0.70 + pow(sd, 8.0)) * (1.0 - u_cover);
		radiance = mix(radiance, cloud, density);
	}
	COLOR = mix(horizon_light(), radiance, smoothstep(0.0, 0.16, d.y));
}
