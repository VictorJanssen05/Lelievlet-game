// Gaten in de verre grond: waar RouteLader een echt vak heeft neergezet, en op het water van de vaarroute.
uniform sampler2D t_route_vak : filter_nearest, repeat_disable;      // 1 = vak geladen
uniform vec4 u_route_vak = vec4(0.0);                                 // hoek en maat van die kaart (m); maat 0: geen route
uniform sampler2D t_route_sdf : filter_linear, repeat_disable;
uniform vec4 u_route_sdf = vec4(0.0);

// Open water buiten de kaart (LakeData.ver_beeld)
uniform sampler2D t_ver : filter_linear, repeat_disable;
uniform float u_ver = 0.0;

bool route_gat(vec2 p) {
	if (u_ver > 0.0) {
		return max(abs(p.x), abs(p.y)) < 4490.0 && textureLod(t_ver, p / (2.0 * u_ver) + 0.5, 0.0).r < 0.0;
	}
	if (u_route_vak.z <= 0.0 || p.x > -1200.0) {
		return false;
	}
	vec2 a = (p - u_route_vak.xy) / u_route_vak.zw;
	if (clamp(a, vec2(0.0), vec2(1.0)) == a && textureLod(t_route_vak, a, 0.0).r > 0.5) {
		return true;
	}
	vec2 b = (p - u_route_sdf.xy) / u_route_sdf.zw;
	return clamp(b, vec2(0.0), vec2(1.0)) == b && textureLod(t_route_sdf, b, 0.0).r < 0.0;
}
