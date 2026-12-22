shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never;

// Alle krassen en kapotte lak van één boot in één keer, als dun vel over de romp (scripts/render/schade_vel.gd).
// UV = plek in deze beschadiging, UV2 = plek in de atlas; COLOR = ernst, halve maat / 0,3 m, zaad, stap van het klussen.
#include "res://shaders/schade_lak.gdshaderinc"
uniform sampler2D u_vorm : filter_linear_mipmap, repeat_disable;
varying flat vec3 v_lak;

void vertex() {
	v_lak = vec3(CUSTOM0.xyz);
}

void fragment() {
	float v = texture(u_vorm, UV2).r;
	if (v < 0.03) {
		discard;
	}
	float ernst = COLOR.r;
	vec2 m = UV * COLOR.g * 0.6;
	float ruw, metaal, dekt;
	vec3 c = lak_kapot(m, v, ernst, v_lak, floor(COLOR.b * 97.0 + 0.5), ruw, metaal, dekt);
	// al geschuurd: egaal grijs; gegrond of droog: lichtgrijs
	float bewerkt = step(0.05, COLOR.a);
	c = mix(c, vec3(0.42, 0.42, 0.41), bewerkt * 0.9);
	metaal *= 1.0 - bewerkt;
	ALBEDO = c;
	ROUGHNESS = ruw;
	METALLIC = metaal;
	SPECULAR = 0.45;
	// de rand van de lak heeft dikte: het licht valt er anders op
	vec3 px = dFdx(VERTEX), py = dFdy(VERTEX);
	float hx = dFdx(v), hy = dFdy(v);
	vec3 g = cross(py, NORMAL) * hx + cross(NORMAL, px) * hy;
	float det = dot(px, cross(py, NORMAL));
	NORMAL = normalize(NORMAL + g / (abs(det) + 1e-9) * sign(det) * 0.0035 * smoothstep(0.2, 0.7, ernst));
	ALPHA = dekt;
}
