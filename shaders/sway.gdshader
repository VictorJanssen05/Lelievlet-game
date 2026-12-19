shader_type spatial;
render_mode cull_disabled;

uniform float u_sway_t = 0.0;
uniform float u_amount = 0.012;

void vertex() {
	vec3 ip = MODEL_MATRIX[3].xyz;
	float h = max(VERTEX.y + 1.0, 0.0);
	float sw = sin(u_sway_t * 1.6 + ip.x * 0.11 + ip.z * 0.07) * 0.6 + sin(u_sway_t * 3.1 + ip.x * 0.3) * 0.25;
	VERTEX.x += sw * u_amount * h * h;
	VERTEX.z += sw * (u_amount * 0.6) * h * h;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
}
