shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Tuien en vakwerk: een lint dat naar de camera draait. Van ver wordt het nooit dunner dan u_min beeldpunten, maar wel doorzichtiger:
// zo flikkert het niet en zie je toch de waaier van tuien.
// NORMAL = richting van de draad, UV.x = kant (-1 of 1), UV.y = halve dikte (m).
uniform float u_avond = 0.0;       // overdag van ver een beetje eigen licht, anders valt wit staal in de schaduw weg tegen de lucht
uniform float u_min = 0.55;

varying float v_dekking;

void vertex() {
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 langs = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 opzij = normalize(cross(langs, normalize(p)) + vec3(1e-6, 0.0, 0.0));
	float punt = 2.0 * max(-p.z, 0.1) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);      // m per beeldpunt op deze afstand
	float half_dik = max(UV.y, u_min * punt);
	v_dekking = clamp(pow(UV.y / half_dik, 0.6), 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(p + opzij * UV.x * half_dik, 1.0);
	NORMAL = normalize((inverse(MODELVIEW_MATRIX) * vec4(normalize(-p), 0.0)).xyz);
}

void fragment() {
	NORMAL = dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL;      // altijd de kant die je ziet, welke kant het vlak ook op gedraaid is
	vec3 k = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = k;
	ALPHA = v_dekking;
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
	EMISSION = k * COLOR.a * mix(0.8 * smoothstep(300.0, 1800.0, length(VERTEX)), 0.4, u_avond);
}
