shader_type spatial;
render_mode cull_disabled;
// Vlag met drie banen die golft vanaf de mast (UV.x = 0).
uniform vec3 k0 : source_color;
uniform vec3 k1 : source_color;
uniform vec3 k2 : source_color;
uniform float breed = 1.8;
uniform float lelie = 0.0;     // 1 = witte scoutinglelie in het midden (scoutingvlag)

// Eenvoudige lelie: middenblad, twee omgekrulde zijbladen, band en voet. p in vlaghoogtes, y omhoog.
float lelie_vorm(vec2 p) {
	p.x = abs(p.x);
	float s = step(abs(p.y - 0.06), 0.24) * step(p.x, 0.075 * (1.0 - pow(abs(p.y - 0.02) / 0.28, 2.0)));
	float r = length((p - vec2(0.115, 0.03)) / vec2(0.085, 0.125));
	s = max(s, step(r, 1.0) * step(0.62, length((p - vec2(0.150, -0.02)) / vec2(0.075, 0.105))));
	s = max(s, step(abs(p.y + 0.09), 0.018) * step(p.x, 0.13));
	s = max(s, step(abs(p.y + 0.16), 0.06) * step(abs(p.x - (-0.10 - p.y) * 0.7), 0.025));
	return s;
}
void vertex() {
	float u = UV.x;
	float f = u * 6.5 - TIME * 5.5;
	VERTEX.z += sin(f + UV.y * 1.2) * 0.11 * breed * u;
	VERTEX.y -= u * u * 0.10 * breed - cos(f * 0.7) * 0.015 * u;
	float h = cos(f + UV.y * 1.2) * 0.65 * u;
	NORMAL = normalize(vec3(-h, 0.0, 1.0));
}
void fragment() {
	vec3 c = UV.y < 0.3333 ? k0 : (UV.y < 0.6667 ? k1 : k2);
	c = mix(c, vec3(0.9), lelie * lelie_vorm(vec2((UV.x - 0.5) / 0.62, 0.5 - UV.y)));
	ALBEDO = c * 0.85;
	BACKLIGHT = c * 0.45;
	ROUGHNESS = 0.85;
	SPECULAR = 0.1;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
