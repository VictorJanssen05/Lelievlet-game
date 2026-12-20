shader_type spatial;
render_mode cull_disabled;
uniform sampler2D t_col : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_nrm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_lek : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D t_ruis : repeat_enable, filter_linear_mipmap;
uniform bool met_tex = true;
uniform bool met_arm = true;
uniform float maat = 2.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float ruw = 1.0;
uniform float nrm = 1.0;
uniform float vuil_onder = 0.0;
uniform float vuil_boven = 0.0;
uniform float top_y = 2.9;
uniform float spec = 0.5;
uniform bool per_stuk = false;
uniform bool fijn = true;      // normalmap en vuil (uit op Laag)
global uniform mat4 terrein_inv;
global uniform mat4 terrein_mat;
varying vec3 w;
varying vec3 wn;
varying float stuk;
vec3 nrm_uit(vec4 t) {   // normalmap met alleen x en y (RGTC)
	vec2 q = t.xy * 2.0 - 1.0;
	return vec3(q, sqrt(max(1.0 - dot(q, q), 0.0)));
}

void vertex() {
	w = (terrein_inv * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(terrein_inv) * (MODEL_NORMAL_MATRIX * NORMAL));
	stuk = fract(sin(dot(floor(MODEL_MATRIX[3].xz * 20.0), vec2(12.9898, 78.233))) * 43758.5453);
}
void fragment() {
	vec3 n = normalize(wn);
	if (!FRONT_FACING) { n = -n; }
	vec3 T; vec3 B; vec2 uv;
	if (abs(n.y) > 0.75) { T = vec3(1,0,0); B = vec3(0,0,-1); uv = w.xz; }
	else if (abs(n.x) > abs(n.z)) { T = vec3(0,0,1); B = vec3(0,1,0); uv = vec2(w.z, -w.y); }
	else { T = vec3(1,0,0); B = vec3(0,1,0); uv = vec2(w.x, -w.y); }
	vec2 u = uv / maat + (per_stuk ? vec2(stuk * 7.3, stuk * 3.1) : vec2(0.0));
	vec3 c = tint; float r = ruw; float ao = 1.0;
	if (met_tex) {
		c *= texture(t_col, u).rgb;
		if (met_arm) { vec3 a = texture(t_arm, u).rgb; ao = a.r; r = clamp(a.g * ruw, 0.05, 1.0); }
		if (fijn) {
			vec3 m = nrm_uit(texture(t_nrm, u));
			n = normalize(T * m.x * nrm + B * m.y * nrm + n * m.z);
		}
	}
	float g1 = texture(t_ruis, uv * 0.13).r;
	float g2 = texture(t_ruis, uv * 0.9 + 0.3).r;
	c *= 0.86 + 0.28 * g1;
	if (per_stuk) { c *= mix(vec3(0.80,0.79,0.76), vec3(1.14,1.13,1.10), stuk); }
	if (per_stuk) { c = mix(c, vec3(0.055, 0.06, 0.03), smoothstep(0.56, 0.74, g1 * 0.55 + g2 * 0.45) * 0.6); }
	if (per_stuk) { c *= mix(0.28, 1.0, smoothstep(0.85, 0.97, abs(normalize(wn).y))); }
	float o = vuil_onder * smoothstep(0.75, 0.0, w.y + (g2 - 0.5) * 0.6);
	c = mix(c, c * vec3(0.46, 0.45, 0.33), o);
	float l = texture(t_lek, vec2(uv.x * 0.23, 1.0 - clamp((top_y - w.y) / 2.6, 0.0, 1.0))).r;
	c *= 1.0 - vuil_boven * l * step(w.y, top_y);
	ALBEDO = c; ROUGHNESS = mix(r, 0.95, o); SPECULAR = spec; AO = ao;
	NORMAL = normalize((VIEW_MATRIX * terrein_mat * vec4(n, 0.0)).xyz);
}
