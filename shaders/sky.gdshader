shader_type sky;

uniform vec3 u_sun = vec3(-0.47, 0.45, 0.76);
uniform float u_time = 0.0;
uniform vec2 u_wind = vec2(0.707, -0.707);
uniform vec3 u_fog = vec3(0.70, 0.77, 0.83);

float hsh(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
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
	vec3 zen = vec3(0.11, 0.27, 0.62);
	vec3 hor = vec3(0.62, 0.74, 0.86);
	vec3 col = mix(zen, hor, pow(1.0 - max(y, 0.0), 3.5));
	float sd = max(dot(d, sun_n), 0.0);
	col += vec3(1.0, 0.82, 0.55) * (pow(sd, 6.0) * 0.28 + pow(sd, 90.0) * 0.8);
	if (y > 0.0) {
		vec2 uv = d.xz / (y + 0.10) * 1.1 + u_wind * u_time * 0.0025;
		float c = fbm(uv);
		float c2 = fbm(uv * 0.37 + 3.1);
		float cov = smoothstep(0.52, 0.82, c * 0.72 + c2 * 0.5);
		float lit = clamp(0.55 + (c - fbm(uv + sun_n.xz * 0.22)) * 3.5, 0.0, 1.0);
		vec3 cc = mix(vec3(0.50, 0.55, 0.64), vec3(1.05, 1.0, 0.95), lit) + vec3(1.0, 0.75, 0.45) * pow(sd, 10.0) * 0.5;
		col = mix(col, cc, cov * smoothstep(0.0, 0.2, y));
	} else {
		col = mix(hor, vec3(0.30, 0.36, 0.33), clamp(-y * 5.0, 0.0, 1.0));
	}
	col += vec3(1.0, 0.94, 0.82) * smoothstep(0.99955, 0.99975, sd) * 6.0;
	col = mix(col, u_fog, pow(1.0 - abs(y), 14.0) * 0.75);
	COLOR = col;
}
