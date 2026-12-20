shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
uniform sampler2DArray t_a : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray t_n : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
varying flat float v_laag; varying flat float v_sp; varying flat vec3 v_r; varying flat vec3 v_f; varying float v_h;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float b = length(MODEL_MATRIX[0].xyz); float h = length(MODEL_MATRIX[1].xyz);
	vec2 q = vec2(UV.x - 0.5, 1.0 - UV.y);
	v_f = CAMERA_POSITION_WORLD - o; v_f.y = 0.0; v_f = normalize(v_f);
	v_r = normalize(cross(vec3(0.0, 1.0, 0.0), v_f));
	v_laag = INSTANCE_CUSTOM.x; v_sp = INSTANCE_CUSTOM.y; v_h = q.y * h;
	VERTEX = o + v_r * q.x * b + vec3(0.0, q.y * h, 0.0);
	NORMAL = v_f;
}
void fragment() {
	vec3 uv = vec3(v_sp > 0.5 ? 1.0 - UV.x : UV.x, UV.y, floor(v_laag + 0.5));
	vec4 a = texture(t_a, uv); vec4 nn = texture(t_n, uv);
	vec2 px = UV * vec2(textureSize(t_a, 0).xy);
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = clamp(a.a * (1.0 + lod * 0.28), 0.0, 1.0); ALPHA_SCISSOR_THRESHOLD = 0.45;
	vec2 xy = nn.rg * 2.0 - 1.0; if (v_sp > 0.5) { xy.x = -xy.x; }
	vec3 n = normalize(vec3(xy, sqrt(max(0.05, 1.0 - dot(xy, xy)))));
	vec3 w = v_r * n.x + vec3(0.0, 1.0, 0.0) * n.y + v_f * n.z;
	float ao = mix(0.42, 1.0, smoothstep(0.25, 1.0, nn.b)) * mix(0.5, 1.0, smoothstep(0.0, 6.0, v_h));
	vec3 c = a.rgb * COLOR.rgb * ao * 1.75;
	ALBEDO = c; BACKLIGHT = c * vec3(0.9, 1.0, 0.35) * 0.9; AO = ao;
	ROUGHNESS = 0.85; SPECULAR = 0.1;
	NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz);
}
