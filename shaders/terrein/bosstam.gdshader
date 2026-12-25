shader_type spatial;
// Stam en takken van de volledige bosbomen (BosDichtbij).
render_mode cull_disabled;
#include "res://shaders/terrein/bos_overgang.gdshaderinc"
#include "res://shaders/terrein/bos_wind.gdshaderinc"
uniform sampler2D t_kleur : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_normaal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float relief = 1.0;
varying flat vec3 v_voet;      // waar de boom staat
varying float v_h;
void vertex() {
	v_voet = MODEL_MATRIX[3].xyz;
	v_h = VERTEX.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w += bos_buig(v_voet.xz, max(w.y - v_voet.y, 0.0));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
void fragment() {
	if (!IN_SHADOW_PASS && distance(CAMERA_POSITION_WORLD, u_oog) < 0.5 && bos_patroon(FRAGCOORD.xy) < bos_ver(v_voet)) {
		discard;
	}
	ALBEDO = texture(t_kleur, UV).rgb * COLOR.rgb;
	NORMAL_MAP = texture(t_normaal, UV).rgb;
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	// donker bij de grond, waar weinig licht komt
	AO = mix(0.55, 1.0, smoothstep(0.0, 2.5, v_h));
}
