shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D t : source_color, repeat_enable, filter_linear_mipmap;
uniform int modus = 0;
void fragment() {
	ALBEDO = texture(t, UV).rgb * vec3(1.2, 1.15, 1.0);
	if (modus == 1) { ALBEDO = vec3(NORMAL.xy * 0.5 + 0.5, 0.35); }
}
