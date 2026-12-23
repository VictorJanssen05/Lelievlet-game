shader_type spatial;
render_mode cull_back;

// Ropes of the lelievlet, drawn procedurally (no textures):
//   u_soort 0 = laid line (3 strands, e.g. polypropylene halyards, nylon marline)
//   u_soort 1 = braided line (16 carriers, e.g. the sheets; u_stippen = share of carriers in u_stip colour)
// Coordinates: x = around the rope (0..1), y = along the rope in metres. From UV, or for the unit
// cylinders of the moving ropes (u_cilinder) from the vertex and the length in the model matrix.

uniform vec3 u_kleur : source_color = vec3(0.95, 0.94, 0.91);
uniform vec3 u_stip : source_color = vec3(0.08, 0.22, 0.65);
uniform float u_stippen : hint_range(0.0, 1.0) = 0.0;
uniform int u_soort = 0;
uniform float u_slag = 0.02;        // lay length (m) per full turn of a strand
uniform float u_ruw : hint_range(0.0, 1.0) = 0.6;
uniform float u_glans : hint_range(0.0, 1.0) = 0.3;
uniform bool u_cilinder = false;

varying vec2 v_lijn;
varying vec2 v_rond;   // cylinder: local x/z, so "around" is taken per pixel (no seam)

void vertex() {
	v_rond = VERTEX.xz;
	v_lijn = u_cilinder ? vec2(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz)) : UV;
}

float hash1(float p) {
	return fract(sin(p * 127.1) * 43758.5453);
}

void fragment() {
	float a = u_cilinder ? atan(v_rond.y, v_rond.x) / TAU + 0.5 : v_lijn.x;
	float s = v_lijn.y / max(u_slag, 1e-4);
	vec3 col = u_kleur;
	float groef;
	float footprint = fwidth(a) * (u_soort == 0 ? 3.0 : 8.0) + fwidth(s);
	float detail = 1.0 - smoothstep(0.24, 0.88, footprint);
	float fibre = 1.0 - smoothstep(0.12, 0.52, fwidth(a) * 3.0 + fwidth(s) * 5.0);
	if (u_soort == 0) {
		float t = fract(a * 3.0 + s);
		groef = smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.8, 1.0, t));
		col *= mix(0.55, 1.0, groef);
		col *= 0.93 + 0.07 * fibre * sin((a * 3.0 - s * 5.0) * TAU);      // fibres twisted the other way
	} else {
		float n = 8.0;
		vec2 c = vec2(a * n + s, a * n - s);
		vec2 cel = floor(c);
		vec2 fr = fract(c);
		bool boven = mod(cel.x + cel.y, 2.0) > 0.5;
		float g = boven ? fr.y : fr.x;
		groef = smoothstep(0.0, 0.22, g) * (1.0 - smoothstep(0.78, 1.0, g));
		float streng = boven ? cel.x : cel.y + 100.0;
		if (hash1(mod(streng, n * 2.0)) < u_stippen) {
			col = u_stip;
		}
		col *= mix(0.6, 1.0, groef);
	}
	vec3 average_col = mix(u_kleur, u_stip, u_soort == 0 ? 0.0 : u_stippen);
	ALBEDO = mix(average_col * 0.88, col, detail);
	groef = mix(0.76, groef, detail);
	ROUGHNESS = clamp(u_ruw + (1.0 - groef) * 0.25, 0.0, 1.0);
	SPECULAR = (0.5 * u_glans + 0.25) * (0.6 + 0.4 * groef);
}
