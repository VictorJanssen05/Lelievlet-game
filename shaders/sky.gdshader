shader_type sky;

uniform vec3 u_sun = vec3(-0.47, 0.45, 0.76);
uniform float u_time = 0.0;
uniform vec2 u_wind = vec2(0.707, -0.707);
uniform vec3 u_fog = vec3(0.70, 0.77, 0.83);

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
	float y = d.y;
	vec3 sun_n = normalize(u_sun);
	float sd = max(dot(d, sun_n), 0.0);
	float sun_az_match = max(dot(normalize(vec2(d.x, d.z) + vec2(1e-5)), normalize(sun_n.xz + vec2(1e-5))), 0.0);

	// AAA Golden-Hour / Late-Afternoon Dutch Sky: rich royal cobalt-indigo zenith to vivid sunset coral-amber & mauve-violet horizon (360° luminous!)
	vec3 zen = vec3(0.055, 0.14, 0.36);
	vec3 mid = vec3(0.14, 0.29, 0.58);
	vec3 hor_cool = vec3(0.38, 0.32, 0.52);
	vec3 hor_warm = vec3(0.92, 0.42, 0.20);
	vec3 hor = mix(hor_cool, hor_warm, pow(sun_az_match, 1.5) * 0.85 + 0.15);

	float t_hi = pow(clamp(y, 0.0, 1.0), 0.52);
	vec3 col = mix(mid, zen, t_hi);
	col = mix(col, hor, pow(1.0 - max(y, 0.0), 2.8));

	// Warm horizon rose-gold belt visible around the entire lake
	float belt = exp(-abs(y) * 12.0) * (0.35 + 0.65 * pow(sun_az_match, 1.8));
	col += vec3(0.72, 0.28, 0.18) * belt * 0.32;

	// Balanced Mie solar scattering aura (keeps sunset clouds crisp and visible near sun!)
	col += vec3(1.0, 0.54, 0.20) * (pow(sd, 5.0) * 0.24 + pow(sd, 26.0) * 0.42);
	col += vec3(1.0, 0.82, 0.48) * pow(sd, 130.0) * 0.95;

	if (y > 0.002) {
		// Layer 1: High altitude wispy cirrus streaks catching rose-gold & lavender sunset
		vec2 cuv = d.xz / (y + 0.24) * 1.65 + u_wind * u_time * 0.0014;
		float ci = fbm(vec2(cuv.x * 2.4, cuv.y * 0.75) + vec2(4.2, 1.9));
		float cirrus = smoothstep(0.50, 0.80, ci) * smoothstep(0.03, 0.30, y) * (1.0 - smoothstep(0.58, 0.96, y)) * 0.50;
		vec3 cirrus_col = mix(vec3(0.84, 0.52, 0.66), vec3(1.12, 0.74, 0.44), pow(sun_az_match, 1.2));
		col = mix(col, cirrus_col, cirrus);

		// Layer 2: Dramatic volumetric-lit cumulus clouds with 2-step directional self-shadowing
		vec2 uv = d.xz / (y + 0.12) * 1.15 + u_wind * u_time * 0.0028;
		float c = fbm(uv);
		float c2 = fbm(uv * 0.38 + 3.1);
		float density = c * 0.72 + c2 * 0.52;
		float cov = smoothstep(0.47, 0.80, density);
		float sh1 = fbm(uv + sun_n.xz * 0.14);
		float sh2 = fbm(uv + sun_n.xz * 0.32);
		float lit = clamp(0.46 + (c - sh1) * 3.2 + (c - sh2) * 1.5, 0.0, 1.0);
		float edge_rim = smoothstep(0.45, 0.64, density) * (1.0 - smoothstep(0.64, 0.82, density));

		vec3 cloud_dark = mix(vec3(0.18, 0.21, 0.36), vec3(0.36, 0.20, 0.30), pow(sun_az_match, 1.6));
		vec3 cloud_lit = mix(vec3(0.86, 0.66, 0.72), vec3(1.14, 0.74, 0.44), pow(sun_az_match, 1.3));
		vec3 cc = mix(cloud_dark, cloud_lit, lit);
		// Fiery golden-orange silver lining on cloud edges facing sun
		cc += vec3(1.05, 0.50, 0.18) * (pow(sd, 7.0) * (0.35 + 0.55 * lit) + edge_rim * pow(sd, 3.0) * 0.65);
		col = mix(col, cc, cov * smoothstep(0.0, 0.18, y) * 0.90);
	} else {
		col = mix(hor * 0.68, vec3(0.04, 0.08, 0.16), clamp(-y * 5.0, 0.0, 1.0));
	}

	// Crisp glowing golden sun disc
	col += vec3(1.0, 0.88, 0.60) * smoothstep(0.99945, 0.99974, sd) * 5.5;
	col = mix(col, u_fog, pow(1.0 - abs(y), 15.0) * 0.52);
	COLOR = col;
}
