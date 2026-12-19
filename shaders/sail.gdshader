shader_type spatial;
render_mode cull_back;

uniform sampler2D u_albedo : source_color, filter_linear_mipmap;
uniform sampler2D u_bump : filter_linear_mipmap;
uniform vec3 u_sun_world = vec3(-0.47, 0.45, 0.76);
uniform float u_roughness = 0.82;
uniform float u_translucency = 0.45;

void fragment() {
	vec3 tex = texture(u_albedo, UV).rgb;
	float b = texture(u_bump, UV).r;
	ALBEDO = tex * (0.94 + 0.12 * b);
	ROUGHNESS = u_roughness;
	METALLIC = 0.0;
	vec3 n_world = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float back_lit = max(0.0, -dot(normalize(n_world), normalize(u_sun_world)));
	EMISSION = tex * vec3(1.0, 0.85, 0.7) * u_translucency * back_lit;
}
