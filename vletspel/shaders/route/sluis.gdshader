shader_type spatial;
// Steen van de sluis: metselwerk, grote natuursteenblokken of tegels, met algen en een natte rand waar het water stijgt en zakt.
uniform int u_soort = 0;             // 0 baksteen, 1 blokken, 2 tegels
uniform vec2 u_as = vec2(1.0, 0.0);  // richting van de kolk (xz)
uniform vec3 u_kleur : source_color = vec3(0.5);
uniform vec3 u_voeg : source_color = vec3(0.35);
uniform float u_nat = -9.0;          // m, tot hier staat het water soms
varying vec3 w;
varying vec3 wn;

float h1(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float ruis(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 dw = vec2(-u_as.y, u_as.x);
	float l = dot(w.xz, u_as);
	float d = dot(w.xz, dw);
	bool plat = abs(wn.y) > 0.6;
	vec2 p = plat ? vec2(l, d) : vec2(abs(dot(wn.xz, dw)) > 0.7 ? l : d, w.y);
	vec2 maat = u_soort == 0 ? vec2(0.22, 0.065) : (u_soort == 1 ? vec2(0.95, 0.42) : vec2(0.6, 0.6));
	vec2 q = p / maat;
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 c = floor(q);
	vec2 f = abs(fract(q) - 0.5) * maat;
	vec2 rand = maat * 0.5 - f;
	float voeg = u_soort == 0 ? 0.006 : 0.012;
	float px = max(length(fwidth(p)), 0.0005);
	float v = 1.0 - smoothstep(voeg - px * 0.5, voeg + px, min(rand.x, rand.y));
	v *= clamp(maat.y / (px * 3.0), 0.0, 1.0);
	float toon = h1(c + 7.0);
	vec3 k = u_kleur * (0.78 + 0.40 * toon) * (0.82 + 0.36 * ruis(p * 3.1));
	k = mix(k, k * vec3(1.06, 1.0, 0.90), ruis(p * 0.7));
	k = mix(k, u_voeg, v * 0.8);
	// vuil en algen onder de hoogste waterstand
	float alg = (1.0 - smoothstep(u_nat - 0.15, u_nat + 0.25, w.y + 0.25 * ruis(p * 1.7))) * (plat ? 0.0 : 1.0);
	k = mix(k, vec3(0.030, 0.040, 0.018) * (0.7 + 0.9 * ruis(p * 6.0)), alg * 0.78);
	k *= plat ? 0.88 + 0.24 * ruis(p * 0.45) : 1.0;
	ALBEDO = k;
	ROUGHNESS = mix(0.92, 0.45, alg);
	SPECULAR = 0.3;
}
