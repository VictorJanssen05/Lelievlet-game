shader_type spatial;
render_mode cull_disabled, world_vertex_coords, depth_prepass_alpha;
uniform sampler2D t_blad : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D t_ruis : repeat_enable, filter_linear_mipmap;
uniform vec3 kroon = vec3(0.0);
uniform vec3 tint = vec3(1.0);
uniform float door = 1.9;
uniform float groot = 1.0;
varying vec3 v_out; varying float v_r; varying vec3 v_wn;
const vec4 R[5] = { vec4(0.400,0.030,0.200,0.437), vec4(0.728,0.045,0.190,0.410), vec4(0.706,0.515,0.205,0.443), vec4(0.406,0.530,0.192,0.436), vec4(0.400,0.030,0.200,0.437) };
void vertex() {
	v_r = INSTANCE_CUSTOM.y;
	vec4 q = R[int(INSTANCE_CUSTOM.x * 4.99)];
	UV = q.xy + vec2(UV.x, UV.y) * q.zw;
	vec3 o = MODEL_MATRIX[3].xyz;
	VERTEX = o + (VERTEX - o) * groot;
	float v = textureLod(t_ruis, VERTEX.xz * 0.06 - vec2(0.9, 0.4) * TIME * 0.11, 0.0).r;
	float zw = 0.5 + v;
	VERTEX += vec3(sin(TIME * 1.3 + VERTEX.y * 0.8), 0.0, cos(TIME * 1.1 + VERTEX.x)) * 0.012 * zw * max(VERTEX.y, 0.0) * 0.5;
	VERTEX += NORMAL * sin(TIME * 6.0 * (0.7 + v_r) + v_r * 40.0) * 0.008 * zw;
	v_out = normalize(VERTEX - (o * 0.0 + kroon) + vec3(0.0, 0.6, 0.0));
	v_wn = NORMAL;
}
void fragment() {
	vec2 texel_coord = UV * vec2(textureSize(t_blad, 0));
	float leaf_lod = 0.5 * log2(max(1.0, max(dot(dFdx(texel_coord), dFdx(texel_coord)), dot(dFdy(texel_coord), dFdy(texel_coord)))));
	vec4 t = texture(t_blad, UV);
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 n = v_wn * sign(dot(v_wn, V) + 1e-4);
	n = normalize(n * 0.9 + v_out * 0.3);
	vec3 c = t.rgb * tint * mix(vec3(0.80, 0.86, 0.55), vec3(1.20, 1.12, 0.75), v_r);
	ALBEDO = c * 0.60;
	BACKLIGHT = c * vec3(0.9, 1.0, 0.35) * door;
	ROUGHNESS = FRONT_FACING ? 0.42 : 0.7; SPECULAR = 0.25;
	ALPHA = clamp(t.a * (1.0 + max(leaf_lod, 0.0) * 0.30), 0.0, 1.0); ALPHA_SCISSOR_THRESHOLD = 0.45;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
