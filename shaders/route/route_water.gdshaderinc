// Waterkaart van de plas, en ten westen daarvan die van de vaarroute naar de Coolhaven (scripts/world/route/vaarroute.gd).
uniform sampler2D u_sdf : filter_linear, repeat_disable;
uniform vec4 u_sdf_xf = vec4(-1200.0, -1200.0, 2400.0, 0.0);
uniform sampler2D u_amp : filter_linear, repeat_disable;
uniform sampler2D u_sdf_route : filter_linear, repeat_disable;
uniform sampler2D u_amp_route : filter_linear, repeat_disable;
uniform vec4 u_sdf_route_xf = vec4(0.0);      // hoek en maat (m); maat 0: geen route
uniform vec4 u_amp_route_xf = vec4(0.0);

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
	return textureLod(u_sdf, lake_uv(p), 0.0).r;
}

vec4 lees_amp(vec2 p) {
	if (op_route(p)) {
		return textureLod(u_amp_route, (p - u_amp_route_xf.xy) / u_amp_route_xf.zw, 0.0);
	}
	return textureLod(u_amp, lake_uv(p), 0.0);
}
