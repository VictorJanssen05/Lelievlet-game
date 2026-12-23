shader_type spatial;
// Takjes vol blad (assets/bos/takjes.png) van de volledige bosbomen (BosDichtbij): één kaartje in plaats van vijftien losse bladeren.
// INSTANCE_CUSTOM: x = toeval, y = hoe ver naar buiten in de kroon (0..1), z = hoogte in de kroon (0..1)
render_mode cull_disabled, world_vertex_coords, alpha_to_coverage;
#include "res://shaders/terrein/bos_overgang.gdshaderinc"
global uniform float natuur_goud;      // 1 = golden hour (Daylight)
uniform sampler2D t_tak : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform int modus = 0;            // 1 = kleur en 2 = vorm voor de foto's van de verre bomen (tools/foto_bomen.gd)
uniform float wind = 1.0;
instance uniform vec3 kroon = vec3(0.0);
instance uniform vec3 tint = vec3(1.0);
instance uniform vec3 voet = vec3(0.0);
instance uniform float cel = 0.0;
varying vec3 v_uit;
varying vec3 v_n;
varying vec4 v_k;
void vertex() {
	v_k = INSTANCE_CUSTOM;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec2 c = vec2(mod(cel, 2.0), floor(cel * 0.5));
	float lang = 1.0 - UV.y;
	UV = (c + UV * 0.992 + 0.004) * 0.5;
	float h = max(o.y - voet.y, 0.0);
	float vlaag = 0.6 + 0.4 * sin(TIME * 0.7 - dot(o.xz, vec2(0.05, 0.03)));
	VERTEX += wind * vlaag * vec3(sin(TIME * 1.1 + o.x * 0.35), 0.0, cos(TIME * 0.9 + o.z * 0.3)) * 0.006 * h;
	VERTEX += wind * vlaag * NORMAL * sin(TIME * (3.0 + v_k.x * 2.0) + v_k.x * 40.0) * 0.05 * lang;
	// bol per kroon en per takje: licht dat over dikke plukken blad valt in plaats van over losse kaartjes
	v_uit = normalize((VERTEX - kroon) * vec3(1.0, 0.85, 1.0));
	vec3 pluk = normalize(VERTEX - o + vec3(0.0, 0.05, 0.0));
	v_uit = normalize(v_uit * 0.9 + pluk * 0.45 + vec3(0.0, 0.22, 0.0));
	v_n = NORMAL;
}
void fragment() {
	if (modus == 0 && !IN_SHADOW_PASS && distance(CAMERA_POSITION_WORLD, u_oog) < 0.5 && bos_patroon(FRAGCOORD.xy) < bos_ver(voet)) {
		discard;
	}
	vec4 t = texture(t_tak, UV);
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 n = v_n * sign(dot(v_n, V) + 1e-4);
	n = normalize(v_uit + n * 0.35);
	float ao = mix(0.30, 1.0, smoothstep(0.30, 0.95, v_k.y)) * mix(0.72, 1.0, smoothstep(0.0, 0.6, v_k.z));
	vec3 c = t.rgb * tint * 0.70;
	c *= mix(vec3(0.84, 0.90, 0.86), vec3(1.14, 1.10, 0.94), fract(v_k.x * 7.3));
	c = mix(c, vec3(dot(c, vec3(0.45))) * vec3(1.9, 1.35, 0.42), natuur_goud * step(0.93, fract(v_k.x * 31.7)) * (modus == 0 ? 0.85 : 0.0));
	c *= modus == 0 ? mix(vec3(0.82, 0.80, 0.86), vec3(1.02, 0.88, 0.76), natuur_goud) : vec3(1.0);
	ALBEDO = c * mix(0.75, 1.0, ao);
	BACKLIGHT = c * vec3(0.95, 1.0, 0.45) * ao * 0.60;
	AO = ao;
	AO_LIGHT_AFFECT = 0.55;
	ROUGHNESS = 0.80;
	SPECULAR = 0.10;
	vec2 px = UV * vec2(textureSize(t_tak, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = clamp(t.a * (1.0 + lod * 0.32), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.40;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = px;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	if (modus == 1) {
		ALBEDO = c;
	} else if (modus == 2) {
		ALBEDO = vec3(NORMAL.xy * 0.5 + 0.5, clamp(v_k.y, 0.0, 1.0));
	}
}
