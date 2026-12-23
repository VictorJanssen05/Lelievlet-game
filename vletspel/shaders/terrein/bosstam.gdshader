shader_type spatial;
// Stam en takken van de volledige bosbomen (BosDichtbij).
render_mode cull_disabled;
#include "res://shaders/terrein/bos_overgang.gdshaderinc"
uniform sampler2D t_kleur : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_normaal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float relief = 1.0;
instance uniform vec3 tint = vec3(1.5, 1.5, 1.42);
instance uniform vec3 voet = vec3(0.0);
varying float v_h;
void vertex() {
	v_h = VERTEX.y;
}
void fragment() {
	if (!IN_SHADOW_PASS && distance(CAMERA_POSITION_WORLD, u_oog) < 0.5 && bos_patroon(FRAGCOORD.xy) < bos_ver(voet)) {
		discard;
	}
	ALBEDO = texture(t_kleur, UV).rgb * tint;
	NORMAL_MAP = texture(t_normaal, UV).rgb;
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	// donker bij de grond, waar weinig licht komt
	AO = mix(0.55, 1.0, smoothstep(0.0, 2.5, v_h));
}
