shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 kleur = vec3(0.6, 0.5, 0.55);
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec3 f = CAMERA_POSITION_WORLD - o; f.y = 0.0;
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), normalize(f)));
	VERTEX = o + r * (UV.x - 0.5) * length(MODEL_MATRIX[0].xyz) + vec3(0.0, (1.0 - UV.y) * length(MODEL_MATRIX[1].xyz), 0.0);
}
void fragment() {
	ALBEDO = kleur;
	ALPHA = 0.13 * smoothstep(0.0, 0.5, UV.x) * smoothstep(1.0, 0.5, UV.x) * smoothstep(0.0, 0.9, UV.y);
}
