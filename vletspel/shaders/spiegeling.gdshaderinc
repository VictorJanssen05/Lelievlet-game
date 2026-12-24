// Weerspiegeling uit de spiegelcamera (water_system.gd), voor water.gdshader en water_woest.gdshader.
uniform sampler2D u_refl : source_color, filter_linear, repeat_disable;
uniform bool u_has_refl = false;

// Ver weg vallen er meters water in één beeldpunt, met golven die alle kanten op staan. Neem je daar de stand van één golf, dan
// springt elk beeldpunt elk beeld naar een andere plek in de spiegeling: een witte mast wordt dan een wolk knipperende stippen.
// Daarom nemen we daar het gemiddelde over het stukje dat al die golven samen spiegelen: een rustige veeg omhoog en omlaag.
// straal = 2 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y), de hoek van een beeldpunt; oog = camera boven het water (m).
vec3 spiegel_lees(vec2 scherm, vec3 n, float dist, float oog, float straal) {
	float uitslag = 0.030 * (1.0 - smoothstep(30.0, 520.0, dist)) + 0.005;
	float meters = dist * dist * straal / max(oog, 0.5);      // zoveel water zit er in de hoogte in één beeldpunt
	float veeg = smoothstep(0.15, 1.5, meters);
	vec2 uv = vec2(scherm.x, 1.0 - scherm.y) + vec2(-n.x, n.z) * uitslag * (1.0 - 0.85 * veeg);
	if (veeg < 0.02) {
		return texture(u_refl, clamp(uv, vec2(0.002), vec2(0.998))).rgb;
	}
	vec3 som = vec3(0.0);
	float gewicht = 0.0;
	for (int i = -4; i <= 4; i++) {
		float t = float(i) / 4.0;
		float w = 1.0 - 0.8 * t * t;
		vec2 q = uv + vec2(0.12 * t * (i % 2 == 0 ? 1.0 : -1.0), t) * uitslag * 0.42 * veeg;
		som += textureLod(u_refl, clamp(q, vec2(0.002), vec2(0.998)), 0.0).rgb * w;
		gewicht += w;
	}
	return som / gewicht;
}
