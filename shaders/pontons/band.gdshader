shader_type spatial;
// Autoband als stootkussen (model en texturen: old_tyre van Poly Haven): de wang is geverfd in de kleur van de instantie, het
// loopvlak blijft zwart rubber. De as van de band ligt langs lokale z.
uniform sampler2D t_kleur : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D t_arm : filter_linear_mipmap;
uniform sampler2D t_nor : hint_normal, filter_linear_mipmap;
uniform sampler2D t_ruis : repeat_enable, filter_linear_mipmap;
varying vec3 w;
varying vec3 n;
varying float eigen;

void vertex() {
	w = VERTEX;
	n = NORMAL;
	eigen = float(INSTANCE_ID) * 0.37;
}

void fragment() {
	vec3 rubber = texture(t_kleur, UV).rgb;
	vec3 arm = texture(t_arm, UV).rgb;
	float vlek = texture(t_ruis, w.xy * 1.7 + eigen).r;
	float wang = smoothstep(0.45, 0.65, abs(n.z)) * smoothstep(0.30, 0.42, vlek + 0.08);
	ALBEDO = mix(rubber, COLOR.rgb * mix(0.6, 1.05, vlek) * mix(0.7, 1.0, arm.r), wang);
	AO = arm.r;
	ROUGHNESS = mix(arm.g, 0.6, wang);
	NORMAL_MAP = texture(t_nor, UV).rgb;
	SPECULAR = 0.3;
}
