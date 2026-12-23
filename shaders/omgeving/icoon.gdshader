shader_type spatial;
render_mode cull_disabled;
// Bruggen en torens in de verte (scripts/world/omgeving/iconen.gd). COLOR: kleur, a = hoeveel schijnwerpers er 's avonds op staan.
uniform float u_avond = 0.0;       // overdag van ver een beetje eigen licht, anders valt wit staal in de schaduw weg tegen de lucht

varying flat vec4 v_kleur;

void vertex() {
	v_kleur = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
}

void fragment() {
	NORMAL = dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL;      // altijd de kant die je ziet, welke kant het vlak ook op gedraaid is
	ALBEDO = v_kleur.rgb;
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
	EMISSION = v_kleur.rgb * v_kleur.a * mix(0.8 * smoothstep(300.0, 1800.0, length(VERTEX)), 0.55, u_avond);
}
