shader_type spatial;
// Grond van het terrein in een keer: betontegels in halfsteensverband (60 x 40 cm) met voegen, mos en eigen kleur per
// tegel, en de aarde onder het gras waar het masker wit is. Op Laag (spriet = 0) is dat meteen groen gras.
uniform sampler2D t_tegel : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_tegel_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_gras : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_gras_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_mask : repeat_disable, filter_linear;
uniform sampler2D t_ruis : repeat_enable, filter_linear_mipmap;
uniform vec4 gebied;
uniform float spriet = 1.0;
uniform float gras_ver = 45.0;
uniform bool fijn = true;
global uniform mat4 terrein_inv;
global uniform mat4 terrein_mat;
varying vec3 w;

vec3 nrm_uit(vec4 t) {   // normalmap met alleen x en y (RGTC)
	vec2 q = t.xy * 2.0 - 1.0;
	return vec3(q, sqrt(max(1.0 - dot(q, q), 0.0)));
}

void vertex() { w = (terrein_inv * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = w.xz;
	float ver = length(VERTEX);
	// ---- tegels
	const vec2 T = vec2(0.6, 0.4);
	float rij = floor(p.y / T.y);
	vec2 q = vec2(p.x + 0.3 * mod(rij, 2.0), p.y) / T;
	vec2 id = floor(q);
	vec2 f = (fract(q) - 0.5) * T;
	float h = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
	float h2 = fract(h * 91.73);
	vec2 rand_ = T * 0.5 - abs(f);
	float aa = max(fwidth(p.x), fwidth(p.y));
	float r = min(rand_.x, rand_.y);
	float voeg = 1.0 - smoothstep(0.003, 0.006 + aa, r);
	voeg *= min(1.0, 0.012 / max(aa, 1e-5));
	vec2 u = p / 2.6 + vec2(h * 7.3, h2 * 3.1);
	vec2 dx = dFdx(p) / 2.6; vec2 dy = dFdy(p) / 2.6;
	vec3 tc = textureGrad(t_tegel, u, dx, dy).rgb * vec3(0.86, 0.85, 0.82);
	float g1 = texture(t_ruis, p * 0.13).r;
	float g2 = texture(t_ruis, p * 0.9 + 0.3).r;
	tc *= (0.86 + 0.28 * g1) * mix(vec3(0.80, 0.79, 0.76), vec3(1.14, 1.13, 1.10), h);
	tc = mix(tc, vec3(0.055, 0.06, 0.03), smoothstep(0.56, 0.74, g1 * 0.55 + g2 * 0.45) * 0.55);
	tc = mix(tc, vec3(0.045, 0.048, 0.028) * (0.7 + g2), voeg * 0.92);
	vec3 n = vec3(0.0, 1.0, 0.0);
	if (fijn) {
		vec3 m = nrm_uit(textureGrad(t_tegel_n, u, dx, dy));
		float dicht = 1.0 - smoothstep(6.0, 22.0, ver);
		// afgeschuinde rand en elke tegel een tikje scheef
		vec2 schuin = vec2(rand_.x < rand_.y ? sign(f.x) : 0.0, rand_.x < rand_.y ? 0.0 : sign(f.y)) * (1.0 - smoothstep(0.004, 0.013 + aa, r));
		vec2 scheef = (vec2(h, h2) - 0.5) * 0.035;
		n = normalize(vec3((m.x * 0.6 + schuin.x * 0.7) * dicht + scheef.x, 1.0, (-m.y * 0.6 + schuin.y * 0.7) * dicht + scheef.y));
	}
	// ---- aarde / gras
	float mask = texture(t_mask, (p - gebied.xy) / gebied.zw).r;
	float gg = smoothstep(0.35, 0.60, mask);
	vec3 bc = texture(t_gras, p * 0.55).rgb;
	vec3 groen = mix(vec3(0.060, 0.118, 0.020), vec3(0.125, 0.172, 0.036), g1) * (0.55 + 0.9 * bc.g) * mix(0.85, 1.15, g2);
	vec3 aarde = mix(bc * vec3(0.13, 0.21, 0.06), groen, smoothstep(gras_ver * 0.12, gras_ver * 0.8, ver) * 0.9 + 0.1);
	vec3 gc = mix(groen, aarde, spriet);
	vec3 gn = vec3(0.0, 1.0, 0.0);
	if (fijn) {
		vec3 m = nrm_uit(texture(t_gras_n, p * 0.55));
		gn = normalize(vec3(m.x, m.z, -m.y));
	}
	ALBEDO = mix(tc, gc, gg);
	n = normalize(mix(n, gn, gg));
	ROUGHNESS = mix(0.86, 0.95, gg);
	SPECULAR = 0.25;
	AO = 1.0 - 0.5 * voeg * (1.0 - gg);
	NORMAL = normalize((VIEW_MATRIX * terrein_mat * vec4(n, 0.0)).xyz);
}
