shader_type spatial;
render_mode cull_back;

// Buitenkant van het stalen casco: hoogglans verf met blanke laklaag, zwarte antifouling onder de
// waterlijn (boot-lokale hoogte u_anti) en een heel lichte sinaasappelhuid in de verf (normal map op
// UV in meters), zodat spiegelingen natuurlijk breken. Materiaal: res://materials/casco_rood.tres.
uniform vec3 u_kleur : source_color = vec3(0.36, 0.045, 0.075);
uniform float u_ruwheid = 0.35;
uniform float u_lak = 0.9;
uniform float u_lak_ruwheid = 0.08;
uniform sampler2D u_huid : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 u_huid_schaal = vec2(3.0, 3.0);
uniform float u_huid_sterkte = 0.12;
uniform float u_anti = 0.019;
uniform vec3 u_anti_kleur : source_color = vec3(0.015, 0.018, 0.028);
uniform float u_anti_ruwheid = 0.55;

varying float v_y;

void vertex() {
	v_y = VERTEX.y;
}

void fragment() {
	float e = max(fwidth(v_y) * 0.8, 0.002);
	float anti = 1.0 - smoothstep(u_anti - e, u_anti + e, v_y);
	ALBEDO = mix(u_kleur, u_anti_kleur, anti);
	ROUGHNESS = mix(u_ruwheid, u_anti_ruwheid, anti);
	METALLIC = 0.0;
	CLEARCOAT = mix(u_lak, 0.25, anti);
	CLEARCOAT_ROUGHNESS = mix(u_lak_ruwheid, 0.35, anti);
	NORMAL_MAP = texture(u_huid, UV * u_huid_schaal).rgb;
	NORMAL_MAP_DEPTH = u_huid_sterkte;
}
