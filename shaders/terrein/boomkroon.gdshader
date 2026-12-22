shader_type spatial;
render_mode cull_disabled;
// Boomkronen rond de plas: kaartjes met een pluk bladeren (UV >= 0) rond een donkere kern (UV.x < 0). Kleur per boom.
uniform sampler2D t_pluk : repeat_disable, filter_linear_mipmap;
uniform float u_sway_t = 0.0;
uniform float u_amount = 0.012;
varying float v_vlek;
void vertex() {
	vec3 ip = MODEL_MATRIX[3].xyz;
	float h = max(VERTEX.y + 1.0, 0.0);
	float sw = sin(u_sway_t * 1.6 + ip.x * 0.11 + ip.z * 0.07) * 0.6 + sin(u_sway_t * 3.1 + ip.x * 0.3) * 0.25;
	VERTEX.x += sw * u_amount * h * h;
	VERTEX.z += sw * u_amount * 0.6 * h * h;
	v_vlek = fract(UV2.x * 7.13 + ip.x * 0.37);
}
void fragment() {
	vec2 texel_coord = UV * vec2(textureSize(t_pluk, 0));
	float leaf_lod = 0.5 * log2(max(1.0, max(dot(dFdx(texel_coord), dFdx(texel_coord)), dot(dFdy(texel_coord), dFdy(texel_coord)))));
	vec3 col = COLOR.rgb;
	if (UV.x >= 0.0) {
		vec4 t = texture(t_pluk, UV);
		ALPHA = clamp(t.a * (1.0 + max(leaf_lod, 0.0) * 0.25), 0.0, 1.0);
		ALPHA_SCISSOR_THRESHOLD = 0.42;
		col *= mix(0.55, 1.45, t.r) * mix(0.80, 1.18, v_vlek);
	} else {
		col *= 0.5;
	}
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = col;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = col * vec3(1.1, 0.78, 0.36) * 0.5;
}
