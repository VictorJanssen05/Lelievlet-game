shader_type spatial;
render_mode cull_disabled;
// Vlak land voorbij de echte hoogtes (Omgeving._verre_grond), met gaten voor de vaarroute.
#include "res://shaders/route/route_gat.gdshaderinc"
varying vec2 v_p;

void vertex() {
	v_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	if (route_gat(v_p)) {
		discard;
	}
	ALBEDO = vec3(0.0331, 0.0509, 0.0222);
	ROUGHNESS = 0.95;
}
