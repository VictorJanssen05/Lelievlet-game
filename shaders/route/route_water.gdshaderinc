// Waterkaart van de plas, en ten westen daarvan die van de vaarroute naar de Coolhaven (scripts/world/route/vaarroute.gd).
uniform sampler2D u_sdf : filter_linear, repeat_disable;
uniform vec4 u_sdf_xf = vec4(-1200.0, -1200.0, 2400.0, 0.0);
uniform sampler2D u_amp : filter_linear, repeat_disable;
uniform sampler2D u_sdf_route : filter_linear, repeat_disable;
uniform sampler2D u_amp_route : filter_linear, repeat_disable;
uniform vec4 u_sdf_route_xf = vec4(0.0);      // hoek en maat (m); maat 0: geen route
uniform vec4 u_amp_route_xf = vec4(0.0);

// Gebieden die buiten de kaart in open water overgaan (LakeData.ver_beeld), en land dat lager ligt dan het water ernaast.
uniform sampler2D u_sdf_ver : filter_linear, repeat_disable;
uniform float u_ver_half = 0.0;               // m, halve maat van die kaart; 0: er is geen water buiten de kaart
#include "res://shaders/route/droog.gdshaderinc"

bool op_route(vec2 p) {
	return u_sdf_route_xf.z > 0.0 && p.x < u_sdf_xf.x + 1.2;
}

vec2 lake_uv(vec2 p) {
	return clamp((p - u_sdf_xf.xy) / u_sdf_xf.z, vec2(0.001), vec2(0.999));
}

float lees_sdf(vec2 p) {
	if (op_route(p)) {
		vec2 uv = (p - u_sdf_route_xf.xy) / u_sdf_route_xf.zw;
		return clamp(uv, vec2(0.0), vec2(1.0)) == uv ? textureLod(u_sdf_route, uv, 0.0).r : 60.0;
	}
	if (u_ver_half > 0.0 && max(abs(p.x), abs(p.y)) > 1198.0) {
		return textureLod(u_sdf_ver, p / (2.0 * u_ver_half) + 0.5, 0.0).r;
	}
	return textureLod(u_sdf, lake_uv(p), 0.0).r;
}

vec4 lees_amp(vec2 p) {
	if (op_route(p)) {
		return textureLod(u_amp_route, (p - u_amp_route_xf.xy) / u_amp_route_xf.zw, 0.0);
	}
	return textureLod(u_amp, lake_uv(p), 0.0);
}

// Bij een sluis staat het water aan de andere kant hoger of lager: elk waterniveau heeft daar zijn eigen vlak (WaterSystem) en tekent
// alleen zijn eigen gebied: 0 plas, 1 Boezem, 2 Schie, 3 en 4 de kolken; -1 = alles. Zelfde grens als Vaarroute.gebied().
instance uniform int gebied = -1;
uniform vec4 u_sluis[2];         // deur a (xz), deur b (xz)
uniform vec2 u_sluis_half = vec2(2.0);

int route_gebied(vec2 p) {
	for (int i = 0; i < 2; i++) {
		vec2 ab = u_sluis[i].zw - u_sluis[i].xy;
		float lang = length(ab);
		vec2 r = ab / max(lang, 0.01);
		vec2 d = p - u_sluis[i].xy;
		float dwars = abs(dot(d, vec2(r.y, -r.x)));
		float langs = dot(d, r) - (i == 0 ? -1.0 : 1.0) * max(u_sluis_half[i] - dwars, 0.0) * 0.331;
		bool kolk = langs >= 0.0 && langs <= lang && dwars < u_sluis_half[i] + 0.6;
		if (i == 0) {
			if (langs >= 0.0) {
				return kolk ? 3 : 0;
			}
		} else if (langs > lang) {
			return 2;
		} else if (kolk) {
			return 4;
		}
	}
	return 1;
}

bool ander_water(vec2 p) {
	return gebied >= 0 && route_gebied(p) != gebied;
}
