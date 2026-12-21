shader_type spatial;
render_mode cull_disabled;

// A cool reflected sky at grazing angles, retaining the view indoors.
void fragment() {
	float cosine = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - cosine, 5.0);
	float edge = 1.0 - smoothstep(0.0, 0.12, min(min(UV.x, UV.y), min(1.0 - UV.x, 1.0 - UV.y)));
	ALBEDO = mix(vec3(0.12, 0.17, 0.18), vec3(0.84, 0.91, 0.94), fresnel);
	METALLIC = 0.52;
	ROUGHNESS = 0.065 + edge * 0.09;
	ALPHA = mix(0.47, 0.98, fresnel) + edge * 0.02;
}
