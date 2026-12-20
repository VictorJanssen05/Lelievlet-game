shader_type spatial;
render_mode cull_disabled;
void fragment() {
	float f = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 4.0);
	ALBEDO = vec3(mix(0.20, 0.92, f)) * vec3(0.94, 1.0, 0.99);
	METALLIC = 1.0; ROUGHNESS = 0.015;
	ALPHA = mix(0.72, 1.0, f);
}
