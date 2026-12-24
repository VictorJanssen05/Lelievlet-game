shader_type spatial;
render_mode cull_back;

// Kaal, gebruikt aluminium van de Animal: dof grijs oxide, streken in de lengte, blanke schuurplekken, deuken in de plaat en
// een donkere aanslag bij het water. u_verf: wit geverfde binnenkant en randen, afgesleten tot op het metaal.
uniform vec3 u_kleur : source_color = vec3(0.50, 0.52, 0.55);
uniform sampler2D u_slijtage : repeat_enable, filter_linear_mipmap_anisotropic;      // boothuid.jpg: slijtplekken, ruwheid, lekstrepen
uniform float u_verf : hint_range(0.0, 1.0) = 0.0;
uniform vec3 u_verf_kleur : source_color = vec3(0.78, 0.79, 0.77);
uniform float u_donker : hint_range(0.0, 1.0) = 0.0;       // de onderkant: antifouling en algen
uniform float u_deuk = 0.0040;        // m
uniform float u_water = 0.0;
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

void vertex() {
	plek = VERTEX;
	boven_water = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - waterpeil;
}

void fragment() {
	vec2 uv = UV + vec2(0.0, sign(plek.z) * 7.3);
	vec3 echt = texture(u_slijtage, uv.yx * 0.53).rgb;
	float wolk = ruis(uv * 2.3) * 0.40 + echt.r * 0.40 + ruis(uv * 6.7) * 0.20;
	float px = fwidth(uv.y * 260.0) + fwidth(uv.x * 9.0);
	float streek = mix(0.5, ruis(uv * vec2(9.0, 260.0)), 1.0 - smoothstep(0.35, 1.3, px));
	float loop = 1.0 - texture(u_slijtage, uv * vec2(0.8, 0.5)).b;
	float blank = smoothstep(0.62, 0.86, wolk + 0.14 * (streek - 0.5));
	vec3 metaal = u_kleur * (0.72 + 0.42 * wolk) * (0.93 + 0.14 * streek);
	metaal = mix(metaal, vec3(0.76, 0.77, 0.79), blank * 0.45);
	metaal *= 1.0 - 0.22 * smoothstep(0.55, 0.85, loop);
	float ruw = mix(0.50, 0.34, blank) + 0.10 * (streek - 0.5) + 0.16 * (echt.g - 0.5);
	float metal = 0.72;
	// verf, weggesleten waar hij het meest geraakt wordt
	float slijt = 1.0 - 0.75 * echt.r - 0.25 * ruis(uv * 11.0);
	float verf = u_verf * smoothstep(0.24, 0.30, slijt + 0.10 * (1.0 - blank));
	vec3 lak = u_verf_kleur * (0.86 + 0.18 * wolk);
	float vuil = smoothstep(0.42, 0.80, ruis(uv * 4.0 + 3.0) * 0.6 + ruis(uv * 27.0) * 0.4);
	lak = mix(lak, vec3(0.30, 0.31, 0.24), vuil * 0.38);
	vec3 kleur = mix(metaal, lak, verf);
	ruw = mix(ruw, 0.62, verf);
	metal = mix(metal, 0.0, verf);
	float onder = u_donker * smoothstep(0.10, 0.28, slijt + 0.25 * wolk);
	kleur = mix(kleur, vec3(0.045, 0.055, 0.065) * (0.7 + 0.7 * wolk), onder * 0.90);
	ruw = mix(ruw, 0.55, onder);
	metal = mix(metal, 0.10, onder);
	float nat = 0.0;
	if (u_buiten) {
		float rand = 1.0 - smoothstep(u_water - 0.01, u_water + 0.05 + 0.05 * wolk, plek.y);
		kleur = mix(kleur, kleur * vec3(0.55, 0.56, 0.50), rand * 0.6);
		nat = 1.0 - smoothstep(0.01, 0.08 + 0.06 * wolk, boven_water);
	}
	ALBEDO = kleur * (1.0 - 0.18 * nat);
	METALLIC = metal;
	ROUGHNESS = clamp(ruw - 0.24 * nat, 0.10, 0.9);
	SPECULAR = 0.5;
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	float h = u_deuk * (ruis(uv * 3.7) + 0.35 * ruis(uv * 9.3)) + 0.00004 * streek;
	vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);
}
