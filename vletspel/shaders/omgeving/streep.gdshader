shader_type spatial;
// Wegmarkering: ligt vlak op het asfalt en komt in de diepte een klein stukje naar voren, zodat hij niet door de weg heen flikkert.
varying vec3 v_p;

void vertex() {
	v_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 oog = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	oog.xyz *= 0.995;
	POSITION = PROJECTION_MATRIX * oog;
}

void fragment() {
	float slijt = fract(sin(dot(floor(v_p.xz * 14.0), vec2(12.9, 78.2))) * 4375.85);
	ALBEDO = mix(vec3(0.62, 0.61, 0.57), vec3(0.30, 0.30, 0.29), step(0.86, slijt) * 0.8);
	ROUGHNESS = 0.8;
}
