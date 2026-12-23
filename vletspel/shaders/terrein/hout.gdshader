shader_type spatial;
render_mode cull_disabled;
// Geschilderd hout. UV = (meters langs de nerf, meters dwars op de nerf), UV2.x = eigen getal per stuk hout.
uniform sampler2D t_ruis : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.6, 0.1, 0.1);
uniform vec3 kaal : source_color = vec3(0.42, 0.33, 0.26);  // hout onder afgesleten verf
uniform float ruw = 0.72;
uniform float nerf = 1.0;      // diepte van de nerf
uniform float slijt = 0.35;    // hoeveel verf eraf is
uniform float plank = 0.0;     // breedte van de delen (0 = uit een stuk)
uniform float naad = 1.0;      // diepte van de naden
uniform float vuil_onder = 0.5;
varying vec3 w;
varying float water_y;

float nerf_h(vec2 p, float id) {
	float a = texture(t_ruis, vec2(p.x * 0.16 + id * 5.3, p.y * 3.1 + id * 2.7)).r;
	float b = texture(t_ruis, vec2(p.x * 0.55 + id * 1.9, p.y * 13.0 + a * 0.35)).r;
	return a * 0.45 + b * 0.55;
}

void vertex() { w = VERTEX; water_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }

void fragment() {
	vec2 p = UV;
	float id = UV2.x;
	float rand_ = 0.0; float helling = 0.0;
	if (plank > 0.0) {
		float q = p.y / plank;
		id += floor(q) * 0.371;
		float f = (fract(q) - 0.5) * plank;
		float aa = fwidth(p.y);
		float tot = plank * 0.5 - abs(f);
		rand_ = (1.0 - smoothstep(0.0015, 0.0045 + aa, tot)) * naad * min(1.0, 0.006 / max(aa, 1e-5));
		helling = -sign(f) * (1.0 - smoothstep(0.002, 0.009 + aa, tot)) * naad;
	}
	float ver = length(VERTEX);
	float dichtbij = 1.0 - smoothstep(4.0, 14.0, ver);
	float e = 0.0016;
	float h0 = nerf_h(p, id);
	float h1 = nerf_h(p + vec2(0.0, e), id);
	float dy = (h1 - h0) / e * 0.0042 * nerf * dichtbij;
	float groot = texture(t_ruis, w.xy * 0.21 + w.z * 0.17 + id).r;
	float klein = texture(t_ruis, w.zy * 1.3 + w.x * 0.9 + id * 3.0).r;

	vec3 c = tint * mix(0.90, 1.08, groot) * mix(0.90, 1.08, fract(sin(id * 91.7) * 437.5));
	c *= mix(1.0, mix(0.84, 1.07, smoothstep(0.32, 0.66, h0)), 0.55 + 0.45 * dichtbij);
	// barstjes in de verf langs de nerf
	float barst = smoothstep(0.375, 0.325, h0) * smoothstep(0.42, 0.62, klein);
	c *= 1.0 - 0.30 * barst * nerf;
	// afgesleten plekken, vooral laag bij de grond
	float laag = smoothstep(0.9, 0.0, w.y);
	float weg = smoothstep(0.84 - slijt * 0.20 - laag * 0.12, 0.90 - laag * 0.10, klein * 0.55 + h0 * 0.50 + groot * 0.12) * slijt;
	c = mix(c, kaal, clamp(weg, 0.0, 0.85));
	c = mix(c, c * vec3(0.50, 0.47, 0.38), vuil_onder * smoothstep(0.55, 0.0, w.y + (klein - 0.5) * 0.5));
	c *= 1.0 - 0.72 * rand_;
	float wet = 1.0 - smoothstep(0.025, 0.19, water_y + 0.17 * (klein - 0.5));
	ALBEDO = c * mix(vec3(1.0), vec3(0.46, 0.61, 0.51), wet);
	ROUGHNESS = clamp(ruw + (h0 - 0.5) * 0.25 + weg * 0.25, 0.3, 1.0) * (1.0 - 0.56 * wet);
	SPECULAR = 0.32 + 0.16 * wet;
	AO = 1.0 - 0.6 * rand_; AO_LIGHT_AFFECT = 0.4;

	// dwarsrichting van de nerf in beeldruimte, uit de UV afgeleid
	vec3 dpx = dFdx(VERTEX); vec3 dpy = dFdy(VERTEX);
	vec2 dux = dFdx(UV); vec2 duy = dFdy(UV);
	vec3 dwars = dpy * dux.x - dpx * duy.x;
	float det = dux.x * duy.y - dux.y * duy.x;
	dwars *= sign(det);
	float l = length(dwars);
	if (l > 1e-12) {
		dwars /= l;
		NORMAL = normalize(NORMAL - dwars * (dy + helling * 0.55));
	}
}
