shader_type spatial;
render_mode cull_disabled;
// Wand van een ponton: verf en roest uit gescande texturen (Poly Haven, zie assets/pontons/LICENTIES.md), van drie kanten
// geprojecteerd, met een natte, groene rand bij de waterlijn. Lokale coördinaten, y = 0 is het water.
uniform vec3 verf : source_color = vec3(0.12, 0.13, 0.13);
uniform float roestig = 0.0;           // 0 = gaaf (kunststof), 1 = bijna alle verf eraf
uniform float ruw = 0.5;
uniform float metaal = 0.0;
uniform sampler2D t_ruis : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_roest : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_roest_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_verf : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 w;
varying vec3 n;

void vertex() { w = VERTEX; n = abs(NORMAL); }

vec3 drie(sampler2D t, float s) {
	vec3 g = n * n;
	g /= g.x + g.y + g.z;
	return texture(t, w.zy * s).rgb * g.x + texture(t, w.xz * s).rgb * g.y + texture(t, w.xy * s).rgb * g.z;
}

void fragment() {
	float groot = drie(t_ruis, 0.17).r;
	float klein = drie(t_ruis, 1.1).r;
	float streep = texture(t_ruis, vec2((w.x + w.z) * 1.7, w.y * 0.12)).r;      // afdruipende roest
	float plek = smoothstep(0.86 - roestig * 0.62, 0.94 - roestig * 0.50, groot * 0.55 + klein * 0.30 + streep * 0.25) * step(0.001, roestig);
	vec3 slijt = pow(drie(t_verf, 0.6), vec3(2.2));      // alle texturen gaan door drie(), dus zelf van sRGB naar lineair
	vec3 c = verf * clamp(dot(slijt, vec3(0.30, 0.59, 0.11)) / 0.052, 0.45, 2.2);
	c = mix(c, pow(drie(t_roest, 0.55), vec3(2.2)) * 1.25, plek);
	float nat = 1.0 - smoothstep(0.02, 0.16, w.y + 0.10 * (klein - 0.5));
	float alg = 1.0 - smoothstep(-0.02, 0.10, w.y + 0.12 * (groot - 0.5));
	c = mix(c, vec3(0.035, 0.055, 0.022), alg * 0.75);
	ALBEDO = c * mix(1.0, 0.6, nat);
	METALLIC = metaal * (1.0 - plek);
	ROUGHNESS = mix(mix(ruw, drie(t_roest_arm, 0.55).g, plek), 0.18, nat * 0.8);
	SPECULAR = 0.45;
}
