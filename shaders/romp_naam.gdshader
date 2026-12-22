shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never;

// De naam van de vlet, met de kwast op de boeiplaat (scripts/render/naam_plaat.gd). Zelfde lak als de romp.
uniform sampler2D u_letters : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 u_kleur : source_color = vec3(0.98, 0.72, 0.08);

void fragment() {
	float a = UV.x < 0.0 || UV.x > 1.0 || UV.y < 0.0 || UV.y > 1.0 ? 0.0 : texture(u_letters, UV).r;
	if (a < 0.02) {
		discard;
	}
	float streek = sin(UV.y * 140.0 + sin(UV.x * 31.0) * 2.0) * 0.5 + 0.5;
	ALBEDO = u_kleur * (0.95 + 0.05 * streek);
	ROUGHNESS = 0.33 + 0.05 * streek;
	SPECULAR = 0.5;
	CLEARCOAT = 0.34;
	CLEARCOAT_ROUGHNESS = 0.22;
	ALPHA = smoothstep(0.30, 0.62, a);
}
