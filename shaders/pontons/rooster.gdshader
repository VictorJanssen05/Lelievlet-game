shader_type spatial;
// Roostervloer op de oefenpontons: vierkante gaten in een plaat, met naden tussen de panelen. Werkt in meters over het dek (lokale
// x en z), zonder UV's. Van veraf vloeien de gaten samen tot een egale kleur, zodat het niet flikkert.
uniform vec3 kleur : source_color = vec3(0.45, 0.44, 0.41);
uniform vec3 gat : source_color = vec3(0.03, 0.03, 0.03);
uniform float maas = 0.04;             // m van gat tot gat
uniform float spijl = 0.32;            // deel van de maas dat dicht is
uniform vec2 paneel = vec2(1.0, 1.0);  // m, maat van een paneel
uniform float metaal = 0.0;
uniform float ruw = 0.85;
uniform float slijtage = 0.25;
uniform sampler2D t_ruis : repeat_enable, filter_linear_mipmap;
varying vec3 w;

void vertex() { w = VERTEX; }

// Deel van de pixel dat spijl is, in een richting.
float spijlen(float x, float b) {
	float f = max(fwidth(x), 1e-4);
	float lo = x - f * 0.5;
	float hi = x + f * 0.5;
	float a = floor(hi) * b + min(fract(hi), b);
	float c = floor(lo) * b + min(fract(lo), b);
	return clamp((a - c) / f, 0.0, 1.0);
}

void fragment() {
	vec2 p = w.xz / maas;
	// het gat is diep: schuin van opzij zie je meer spijl dan van boven
	float schuin = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float dx = spijlen(p.x, spijl);
	float dz = spijlen(p.y, spijl);
	float dicht = 1.0 - (1.0 - dx) * (1.0 - dz) * (1.0 - 0.75 * schuin * schuin);
	vec2 q = abs(fract(w.xz / paneel) - 0.5) * paneel;
	vec2 aa = fwidth(w.xz) + 0.002;
	vec2 rand = smoothstep(paneel * 0.5 - 0.006 - aa, paneel * 0.5 - 0.004, q) * min(vec2(1.0), 0.008 / aa);
	float naad = max(rand.x, rand.y);
	float groot = texture(t_ruis, w.xz * 0.13).r;
	float klein = texture(t_ruis, w.xz * 0.9).r;
	vec3 c = kleur * mix(1.0 - slijtage, 1.0 + slijtage * 0.6, groot * 0.6 + klein * 0.4);
	c = mix(gat, c, dicht);
	ALBEDO = mix(c, gat, naad * 0.8);
	METALLIC = metaal * dicht;
	ROUGHNESS = mix(1.0, ruw, dicht);
	SPECULAR = 0.35 * dicht;
}
