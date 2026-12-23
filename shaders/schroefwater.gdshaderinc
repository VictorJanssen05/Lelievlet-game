// Schroefwater: leest de kaart van scripts/render/schroefwater.gd (r = wit schuim, g = glad gewoeld water, b = kolken).
uniform sampler2D u_schroef : filter_linear, repeat_disable;
uniform vec4 u_schroef_dom = vec4(0.0, 0.0, 1.0, 0.0);   // hoek x, hoek z, grootte (m), m per beeldpunt
uniform bool u_schroef_aan = false;

float sw_hsh(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float sw_ruis(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(sw_hsh(i), sw_hsh(i + vec2(1.0, 0.0)), u.x), mix(sw_hsh(i + vec2(0.0, 1.0)), sw_hsh(i + vec2(1.0, 1.0)), u.x), u.y);
}

vec3 sw_lees(vec2 p) {
	if (!u_schroef_aan) { return vec3(0.0); }
	vec2 uv = (p - u_schroef_dom.xy) / u_schroef_dom.z;
	vec2 e = min(uv, 1.0 - uv);
	float rand = smoothstep(0.0, 0.05, min(e.x, e.y));
	return rand <= 0.0 ? vec3(0.0) : (1.0 - textureLod(u_schroef, uv, 0.0).rgb) * rand;
}

// Helling van het kolkende water: de wolken in het schroefwater zijn bulten, met fijn gewoel erop.
vec2 sw_helling(vec2 p, vec3 sw, float t, float dist) {
	if (sw.b < 0.01) { return vec2(0.0); }
	float e = u_schroef_dom.w * 1.5;
	vec2 g = vec2(sw_lees(p + vec2(e, 0.0)).b - sw.b, sw_lees(p + vec2(0.0, e)).b - sw.b) / e;
	float dichtbij = 1.0 - smoothstep(25.0, 90.0, dist);
	vec2 q = p * 3.6 + vec2(t * 0.5, -t * 0.4);
	float h = sw_ruis(q);
	vec2 fijn = vec2(sw_ruis(q + vec2(0.35, 0.0)) - h, sw_ruis(q + vec2(0.0, 0.35)) - h) * 1.6;
	return clamp(g * 0.34, vec2(-0.5), vec2(0.5)) + fijn * sw.b * dichtbij;
}

// Licht dat de bellen onder water terugkaatsen.
vec3 sw_bellen(vec3 sw) {
	return vec3(0.045, 0.150, 0.130) * clamp(sw.r * 0.9 + sw.b * 0.35, 0.0, 1.0);
}

// Hoeveel van dit punt wit is: vol waar het vers is, daarna gaten, dan alleen nog draden.
float sw_schuim(vec2 p, float wit, float t, float dist) {
	if (wit < 0.01) { return 0.0; }
	vec2 b = vec2(sw_ruis(p * 1.7 + 3.1), sw_ruis(p * 1.7 + vec2(8.3, 1.9))) - 0.5;
	vec2 q = p + b * 0.5;
	// draden: dun waar de ruis door het midden gaat
	float d1 = 1.0 - abs(2.0 * sw_ruis(q * 2.6 + vec2(t * 0.06, 0.0)) - 1.0);
	float d2 = 1.0 - abs(2.0 * sw_ruis(q * 6.1 - vec2(0.0, t * 0.10)) - 1.0);
	float bel = sw_ruis(p * 19.0 + vec2(t * 0.7, -t * 0.5));
	float patroon = 0.50 * d1 + 0.32 * d2 + 0.18 * bel;
	patroon = mix(patroon, 0.62, smoothstep(45.0, 140.0, dist));      // ver weg te fijn om te zien
	float drempel = 1.0 - wit;
	return smoothstep(drempel - 0.12, drempel + 0.30, patroon) * smoothstep(0.01, 0.12, wit);
}

// Vers schuim is geen witte verf: bulten vangen licht, in de kuilen schemert groen water door.
vec3 sw_kleur(vec3 schuim, vec2 p, vec3 sw, float t, float dist) {
	float dichtbij = (1.0 - smoothstep(20.0, 80.0, dist)) * smoothstep(0.02, 0.25, sw.r);
	if (dichtbij <= 0.0) { return schuim; }
	float bult = 0.6 * sw_ruis(p * 4.3 + vec2(t * 0.9, -t * 0.7)) + 0.4 * sw_ruis(p * 11.0 - vec2(t * 1.3, t * 0.8));
	vec3 kuil = schuim * vec3(0.50, 0.70, 0.72);
	return mix(schuim, mix(kuil, schuim * 1.06, smoothstep(0.22, 0.68, bult)), dichtbij);
}
