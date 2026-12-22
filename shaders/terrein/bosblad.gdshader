shader_type spatial;
// Bladeren van de volledige bosbomen (BosDichtbij). Zelfde blad als op het terrein (blad.gdshader),
// maar de waarden per boom zitten in de boom zelf, zodat alle bomen één materiaal delen.
render_mode cull_disabled, world_vertex_coords, depth_prepass_alpha;
#include "res://shaders/terrein/bos_overgang.gdshaderinc"
uniform sampler2D t_blad : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_ruis : repeat_enable, filter_linear_mipmap;
uniform float door = 1.9;
uniform float helder = 0.83;     // zelfde helderheid als de foto's op de kaartjes
instance uniform vec3 kroon = vec3(0.0);
instance uniform vec3 tint = vec3(1.0);
instance uniform float groot = 1.0;
instance uniform vec3 voet = vec3(0.0);
varying vec3 v_out; varying float v_r; varying vec3 v_wn;
const vec4 R[5] = { vec4(0.400,0.030,0.200,0.437), vec4(0.728,0.045,0.190,0.410), vec4(0.706,0.515,0.205,0.443), vec4(0.406,0.530,0.192,0.436), vec4(0.400,0.030,0.200,0.437) };
void vertex() {
	v_r = INSTANCE_CUSTOM.y;
	vec4 q = R[int(INSTANCE_CUSTOM.x * 4.99)];
	UV = q.xy + vec2(UV.x, UV.y) * q.zw;
	vec3 o = MODEL_MATRIX[3].xyz;
	VERTEX = o + (VERTEX - o) * groot;
	float v = textureLod(t_ruis, VERTEX.xz * 0.06 - vec2(0.9, 0.4) * TIME * 0.11, 0.0).r;
	// Different leaf spans per shoot. Keep the stalk fixed during flutter.
	float tip = 1.0 - (UV.y - q.y) / q.w;
	VERTEX = o + (VERTEX - o) * (0.83 + 0.32 * v_r);
	float zw = 0.5 + v;
	float h = max(VERTEX.y - voet.y, 0.0);
	VERTEX += vec3(sin(TIME * 1.3 + VERTEX.y * 0.8), 0.0, cos(TIME * 1.1 + VERTEX.x)) * 0.012 * zw * h * 0.5;
	VERTEX += NORMAL * sin(TIME * 6.0 * (0.7 + v_r) + v_r * 40.0) * 0.012 * zw * tip;
	v_out = normalize(VERTEX - kroon + vec3(0.0, 0.6, 0.0));
	v_wn = NORMAL;
}
void fragment() {
	vec2 texel_coord = UV * vec2(textureSize(t_blad, 0));
	float leaf_lod = 0.5 * log2(max(1.0, max(dot(dFdx(texel_coord), dFdx(texel_coord)), dot(dFdy(texel_coord), dFdy(texel_coord)))));
	if (!IN_SHADOW_PASS && distance(CAMERA_POSITION_WORLD, u_oog) < 0.5 && bos_patroon(FRAGCOORD.xy) < bos_ver(voet)) {
		discard;
	}
	vec4 t = texture(t_blad, UV);
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 n = v_wn * sign(dot(v_wn, V) + 1e-4);
	n = normalize(n * 0.9 + v_out * 0.3);
	// binnenin de kroon is het donkerder, net als in de foto's van de kaartjes
	float ao = mix(0.55, 1.0, smoothstep(-0.2, 0.6, dot(v_out, n)));
	vec3 c = t.rgb * tint * helder * mix(vec3(0.80, 0.86, 0.55), vec3(1.20, 1.12, 0.75), v_r);
	float exposed = smoothstep(-0.65, 0.85, v_out.y);
	c *= mix(vec3(0.77, 0.86, 0.94), vec3(1.09, 1.05, 0.95), exposed);
	ALBEDO = c * 0.60 * ao;
	BACKLIGHT = c * vec3(0.87, 1.0, 0.52) * door * (0.53 + 0.47 * exposed);
	ROUGHNESS = FRONT_FACING ? 0.42 : 0.7; SPECULAR = 0.25;
	AO = ao;
	ALPHA = clamp(t.a * (1.0 + max(leaf_lod, 0.0) * 0.30), 0.0, 1.0); ALPHA_SCISSOR_THRESHOLD = 0.45;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
