shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
// Shipped water inside the open hull: a level sheet cut to the hull's inside (half-width texture
// measured from the hull mesh, see scripts/render/hull_interior.gd).

uniform sampler2D u_hull_w : filter_linear, repeat_disable;
uniform vec4 u_hull_box = vec4(-2.9, -0.36, 5.8, 1.08);
uniform mat4 u_boat_inv = mat4(1.0);
const float SKIN = 0.006;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 lp = (u_boat_inv * vec4(v_world, 1.0)).xyz;
	vec2 uv = (lp.xy - u_hull_box.xy) / u_hull_box.zw;
	if (uv.x <= 0.0 || uv.x >= 1.0 || uv.y <= 0.0 || uv.y >= 1.0) {
		discard;
	}
	float w = texture(u_hull_w, uv).r;
	if (abs(lp.z) > w - SKIN) {
		discard;
	}
	float ripple = sin(v_world.x * 9.0 + TIME * 2.3) * sin(v_world.z * 8.0 - TIME * 1.9);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.03 * ripple, 1.0, 0.03 * cos(v_world.x * 7.0 + TIME), 0.0)).xyz);
	ALBEDO = vec3(0.10, 0.16, 0.15);
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = 0.82;
}
