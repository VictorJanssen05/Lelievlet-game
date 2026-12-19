shader_type spatial;
render_mode cull_back;

uniform sampler2D u_albedo : source_color, filter_linear_mipmap;
uniform sampler2D u_bump : filter_linear_mipmap;
uniform vec3 u_sun_world = vec3(-0.47, 0.45, 0.76);
uniform float u_roughness = 0.78;
uniform float u_translucency = 0.62;
uniform float u_heatmap_blend = 0.0;

void fragment() {
	vec3 tex = texture(u_albedo, UV).rgb;
	float b = texture(u_bump, UV).r;
	// Micro-weave & cross-cut seam relief bump normal
	float bx = texture(u_bump, UV + vec2(0.0025, 0.0)).r - b;
	float by = texture(u_bump, UV + vec2(0.0, 0.0025)).r - b;
	NORMAL_MAP = normalize(vec3(-bx * 2.2, -by * 2.2, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.65;

	// Blend live VLM per-panel aerodynamic pressure color (COLOR.rgb) cleanly over woven cloth when active
	vec3 base_col = mix(tex, mix(tex * 0.28, COLOR.rgb, 0.86), u_heatmap_blend);
	ALBEDO = base_col * (0.88 + 0.22 * b);
	ROUGHNESS = u_roughness - 0.08 * b;
	METALLIC = 0.0;

	// Physically-inspired backlit golden-hour subsurface glow (thicker horizontal seams block light!)
	vec3 n_world = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 sun_n = normalize(u_sun_world);
	float back_lit = pow(max(0.0, -dot(normalize(n_world), sun_n)), 1.25);
	float rim_lit = pow(1.0 - max(0.0, dot(normalize(NORMAL), normalize(VIEW))), 2.2) * max(0.0, dot(-normalize(n_world), sun_n) * 0.5 + 0.5);
	float seam_block = 1.0 - smoothstep(0.66, 0.78, b) * 0.65;
	vec3 sss = base_col * vec3(1.08, 0.62, 0.26) * u_translucency * (back_lit + rim_lit * 0.28) * seam_block;
	EMISSION = sss * (1.0 - 0.55 * u_heatmap_blend) + COLOR.rgb * (0.22 * u_heatmap_blend);
}
