shader_type spatial;
// Grond van de echte plas: hoogte uit de AHN, soort ondergrond uit de BGT (0,5 m), verre kleur uit de luchtfoto. Zie Omgeving.
uniform sampler2D t_fijn : filter_linear, repeat_disable;      // 1201 punten, elke 2 m
global uniform float waterpeil;      // m, het water waar je nu op vaart (WaterSystem); 0 op de plas
global uniform float natuur_goud;      // 1 = golden hour (Daylight)
uniform bool u_strook = false;                                   // strook langs de beschoeiing op eigen hoogte (Walkant)
uniform bool u_vak = false;                                      // één vak van de vaarroute (RouteLader): alleen t_fijn, met deze hoek en maat
uniform vec2 u_hoek = vec2(-1200.0);
uniform float u_maat = 2400.0;
uniform float u_dek = -100.0;                                    // m, een plat wegdek op deze hoogte in plaats van de grond (Langepadbrug)
uniform vec4 u_dek_as = vec4(0.0);                               // richting van de weg, midden langs die richting, halve lengte van het water eronder
#include "res://shaders/route/route_gat.gdshaderinc"
#include "res://shaders/route/droog.gdshaderinc"
uniform sampler2D t_grof : filter_linear, repeat_disable;      // 401 punten, elke 10 m
uniform sampler2D t_soort : filter_nearest, repeat_disable;
uniform sampler2D t_kleur : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray t_lagen : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray t_lagen_n : filter_linear_mipmap, repeat_enable;

// gras, bosgrond, planten, asfalt, klinkers, stoep, fietspad, pad, zand, erf, parkeren, ballast, sportveld, sloot, plein, vloer
const vec3 KLEUR[16] = {vec3(0.115, 0.170, 0.040), vec3(0.074, 0.080, 0.032), vec3(0.080, 0.115, 0.030), vec3(0.090, 0.090, 0.095), vec3(0.190, 0.120, 0.095),
	vec3(0.300, 0.280, 0.250), vec3(0.230, 0.075, 0.055), vec3(0.300, 0.230, 0.140), vec3(0.560, 0.450, 0.290), vec3(0.121, 0.156, 0.044),
	vec3(0.160, 0.115, 0.100), vec3(0.160, 0.140, 0.120), vec3(0.060, 0.170, 0.050), vec3(0.012, 0.020, 0.018), vec3(0.260, 0.245, 0.215), vec3(0.200, 0.180, 0.160)};
const float LAAG[16] = {9.0, 6.0, 6.0, 3.0, 4.0, 5.0, 3.0, 8.0, 7.0, 9.0, 4.0, 8.0, 9.0, -1.0, 5.0, 5.0};
const float MAAT[16] = {2.0, 2.0, 1.4, 3.0, 2.0, 2.4, 3.0, 2.0, 2.0, 2.2, 2.0, 2.0, 3.0, 1.0, 2.4, 3.0};

varying vec3 v_wereld;

float hoogte(vec2 p) {
	if (u_vak) {
		return textureLod(t_fijn, ((p - u_hoek) / 2.0 + 0.5) / (u_maat / 2.0 + 1.0), 0.0).r;
	}
	if (max(abs(p.x), abs(p.y)) < 1199.9) {
		return textureLod(t_fijn, ((p + 1200.0) / 2.0 + 0.5) / 1201.0, 0.0).r;
	}
	return textureLod(t_grof, ((p + 2000.0) / 10.0 + 0.5) / 401.0, 0.0).r;
}

float ruis(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 q = fract(vec4(i, i + 1.0) * 0.1031);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.9, 78.2)), dot(i + vec2(1, 0), vec2(12.9, 78.2)), dot(i + vec2(0, 1), vec2(12.9, 78.2)), dot(i + 1.0, vec2(12.9, 78.2)))) * 4375.85);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// y = -1 op de rok; niet voor de spiegelcamera onder water, die zag de rokken als donkere strepen in de plas
	VERTEX.y = hoogte(w.xz) + (CAMERA_POSITION_WORLD.y > waterpeil ? VERTEX.y * 1.5 : 0.0);
	if (u_dek > -50.0) {
		VERTEX.y = u_dek;
	}
	if (u_strook) {
		VERTEX.y = w.y;
	}
	v_wereld = vec3(w.x, VERTEX.y, w.z);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 p = v_wereld.xz;
	float ver = length(VERTEX);
	bool binnen = u_vak || max(abs(p.x), abs(p.y)) < 1199.0;
	if ((!binnen && route_gat(p)) || (!u_vak && droog(p))) {
		discard;
	}
	vec2 pk = p;      // waar we op de kaart kijken wat voor ondergrond het is
	if (u_dek > -50.0) {
		// onder de brug staat er water op de kaart: trek de weg aan beide kanten door tot het midden
		float d = dot(p, u_dek_as.xy) - u_dek_as.z;
		float t = 1.0 - abs(d) / u_dek_as.w;
		if (t > 0.0) {
			pk += (u_dek_as.xy * t * u_dek_as.w + vec2(u_dek_as.y, -u_dek_as.x) * 0.35 * t) * (d < 0.0 ? -1.0 : 1.0);
		}
	}
	float e = binnen ? 2.0 : 10.0;
	vec3 n = normalize(vec3(hoogte(p - vec2(e, 0)) - hoogte(p + vec2(e, 0)), 2.0 * e, hoogte(p - vec2(0, e)) - hoogte(p + vec2(0, e))));
	if (u_strook) {
		n = vec3(0.0, 1.0, 0.0);
	}
	vec3 c = vec3(0.10, 0.12, 0.06) * (0.7 + 0.6 * ruis(p * 0.02));
	float ruw = 0.92;
	if (binnen) {
		vec3 foto = texture(t_kleur, (pk - u_hoek) / u_maat).rgb;
		float dichtbij = 1.0 - smoothstep(40.0, 170.0, ver);
		c = foto * (0.85 + 0.3 * ruis(p * 0.11));
		if (dichtbij > 0.0) {
			// randen tussen soorten ondergrond: de zestien vakjes eromheen stemmen mee, dan worden de trapjes van 0,5 m vloeiend
			vec2 q = (pk - u_hoek) * 2.0 - 0.5;
			ivec2 i = ivec2(floor(q));
			vec2 f = fract(q);
			float stem[16] = {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0};
			for (int y = -1; y < 3; y++) {
				for (int x = -1; x < 3; x++) {
					vec2 o = vec2(float(x), float(y)) - f;
					stem[min(int(texelFetch(t_soort, clamp(i + ivec2(x, y), ivec2(0), ivec2(int(u_maat) * 2 - 1)), 0).r * 255.0 + 0.5), 15)] += exp(-dot(o, o) * 0.9);
				}
			}
			if (u_strook) {
				stem[13] = 0.0;      // de kaart begint hier al met water, maar de strook is land
			}
			int s = 0;
			int s2 = 0;
			float w1 = -1.0;
			float w2 = -1.0;
			for (int x = 0; x < 16; x++) {
				if (stem[x] > w1) {
					w2 = w1; s2 = s; w1 = stem[x]; s = x;
				} else if (stem[x] > w2) {
					w2 = stem[x]; s2 = x;
				}
			}
			float rand = w2 <= 0.0 ? 1.0 : (w1 - w2) / (w1 + w2);      // 0 op de grens
			vec3 k = mix(mix(KLEUR[s], KLEUR[s2], 0.5), KLEUR[s], smoothstep(0.0, 0.1, rand));
			// stoeprand waar de stoep aan de rijbaan grenst
			bool weg = s == 3 || s2 == 3 || s == 4 || s2 == 4 || s == 10 || s2 == 10;
			bool stoep = s == 5 || s2 == 5;
			if (weg && stoep) {
				k = mix(k, vec3(0.34, 0.33, 0.31), 0.8 * (1.0 - smoothstep(0.16, 0.24, rand)));
			}
			if (LAAG[s] >= 0.0) {
				vec2 uv = p / MAAT[s];
				vec2 dx = dFdx(p) / MAAT[s];
				vec2 dy = dFdy(p) / MAAT[s];
				k *= textureGrad(t_lagen, vec3(uv, LAAG[s]), dx, dy).rgb * 2.2;
				vec3 nm = textureGrad(t_lagen_n, vec3(uv, LAAG[s]), dx, dy).rgb * 2.0 - 1.0;
				n = normalize(n + vec3(nm.x, 0.0, -nm.y) * 0.6 * dichtbij);
			} else {
				ruw = mix(ruw, 0.2, dichtbij);      // een poeltje: donker water, geen witte spiegel
			}
			k *= 0.8 + 0.4 * ruis(p * 0.35);
			if (s == 1 || s == 2) {
				// klimop, mos en jong groen over het blad op de bosgrond
				float groen = smoothstep(0.30, 0.62, 0.6 * ruis(p * 0.9) + 0.4 * ruis(p * 3.1 + 7.0));
				k = mix(k, vec3(0.062, 0.118, 0.026) * (0.65 + 0.7 * ruis(p * 6.0)), groen * 0.8);
			}
			// een beetje van de echte kleurverschillen uit de lucht
			k = mix(k, foto, 0.12);
			if (s < 3 || s == 9) {
				k *= mix(vec3(1.0), vec3(1.02, 1.04, 1.10), natuur_goud);
			}
			c = mix(c, k, dichtbij);
		}
	}
	// natte rand langs het water
	float nat = 1.0 - smoothstep(0.0, 0.2, v_wereld.y - waterpeil);
	nat *= binnen ? 1.0 - smoothstep(-0.6, -0.2, waterpeil - v_wereld.y - 0.4) : 0.0;
	nat *= u_strook ? 0.0 : 1.0;
	c = mix(c, c * vec3(0.45, 0.42, 0.38), nat * 0.7);
	ALBEDO = c;
	ROUGHNESS = mix(ruw, 0.6, nat * 0.7);
	SPECULAR = mix(0.06, 0.5, max(nat * 0.3, 0.25 * (1.0 - smoothstep(0.1, 0.5, ruw))));
	if (u_dek > -50.0) {
		n = vec3(0.0, 1.0, 0.0);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
