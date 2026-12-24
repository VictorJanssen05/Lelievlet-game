shader_type spatial;
render_mode cull_back;

// Rotatiegegoten polyetheen van de Whaly: door en door gekleurd, zijdeglans, met witte schrammen, matte plekken en een
// donkere, vette rand langs het water. Geen lak.
uniform vec3 u_kleur : source_color = vec3(0.89, 0.16, 0.05);
uniform sampler2D u_slijtage : repeat_enable, filter_linear_mipmap_anisotropic;      // boothuid.jpg: slijtplekken, ruwheid, lekstrepen
uniform float u_ruwheid = 0.46;
uniform float u_gebruikt : hint_range(0.0, 1.0) = 1.0;
uniform float u_water = 0.0;          // m, waterlijn in de boot
uniform bool u_buiten = true;
global uniform float waterpeil;
varying vec3 plek;
varying float boven_water;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float ruis(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

// korte rechte krassen: per vakje een lijntje onder een eigen hoek
float kras(vec2 p, float kans) {
	vec2 c = floor(p);
	float uit = 0.0;
	for (int k = 0; k < 2; k++) {
		vec2 cel = c + vec2(float(k) * 17.0, 0.0);
		float r = h21(cel + 3.7);
		if (r > kans) {
			continue;
		}
		float a = (h21(cel + 9.1) - 0.5) * 1.3;
		vec2 q = fract(p) - 0.5 - (vec2(h21(cel + 1.3), h21(cel + 5.9)) - 0.5) * 0.4;
		q = vec2(cos(a) * q.x + sin(a) * q.y, -sin(a) * q.x + cos(a) * q.y);
		float w = fwidth(q.y) + 0.004;
		uit = max(uit, (1.0 - smoothstep(0.006, 0.006 + w, abs(q.y))) * (1.0 - smoothstep(0.10, 0.30, abs(q.x))) * min(1.0, 0.012 / w));
	}
	return uit;
}

void vertex() {
	plek = VERTEX;
	boven_water = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - waterpeil;
}

void fragment() {
	vec2 uv = UV;
	vec3 echt = texture(u_slijtage, uv * vec2(0.55, 0.8)).rgb;
	float groot = ruis(uv * 3.1) * 0.5 + echt.r * 0.3 + ruis(uv * 9.0) * 0.2;
	float korrel = ruis(uv * 420.0);
	float ver = 1.0 - smoothstep(0.3, 1.2, fwidth(uv.x * 420.0) + fwidth(uv.y * 420.0));
	float krassen = max(kras(uv * vec2(5.0, 9.0), 0.42), kras(uv * vec2(11.0, 17.0) + 31.0, 0.30)) * u_gebruikt * smoothstep(0.35, 0.65, groot);
	vec3 kleur = u_kleur * (0.93 + 0.12 * groot);
	kleur = mix(kleur, kleur * vec3(1.05, 1.25, 1.35) + 0.02, 0.25 * smoothstep(0.5, 0.9, groot));       // verbleekt door de zon
	kleur = mix(kleur, vec3(0.90, 0.62, 0.54), krassen * 0.75);
	kleur *= 1.0 - 0.16 * u_gebruikt * (1.0 - echt.b);       // lekstrepen
	float rand = 0.0;
	if (u_buiten) {
		rand = (1.0 - smoothstep(u_water + 0.00, u_water + 0.07 + 0.05 * groot, plek.y)) * u_gebruikt;
		kleur = mix(kleur, kleur * vec3(0.42, 0.40, 0.36), rand * 0.62);
	} else {
		float vuil = smoothstep(0.45, 0.85, ruis(uv * 5.0 + 7.0) * 0.6 + ruis(uv * 21.0) * 0.4) * u_gebruikt;
		kleur = mix(kleur, vec3(0.20, 0.15, 0.12), vuil * 0.24);
	}
	float nat = (1.0 - smoothstep(0.01, 0.10 + 0.05 * groot, boven_water)) * (u_buiten ? 1.0 : 0.0);
	ALBEDO = kleur * (1.0 - 0.22 * nat);
	ROUGHNESS = clamp(u_ruwheid + 0.10 * (groot - 0.5) + 0.12 * (echt.g - 0.5) + 0.05 * (korrel - 0.5) * ver + 0.2 * krassen - 0.26 * nat, 0.12, 0.9);
	SPECULAR = 0.45;
	// het plastic laat wat licht door: de schaduwkant wordt niet zwart
	BACKLIGHT = u_kleur * 0.10;
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	float h = (ruis(uv * 14.0) * 0.0016 + korrel * 0.00005 * ver);
	vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);
}
