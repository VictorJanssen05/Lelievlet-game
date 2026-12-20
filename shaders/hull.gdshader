shader_type spatial;
render_mode cull_disabled;

uniform float u_sheer[64];
uniform float u_rail[64];
uniform vec2 u_sx = vec2(-2.85, 0.1);
uniform vec3 u_red : source_color = vec3(0.36, 0.045, 0.075);
uniform vec3 u_yel : source_color = vec3(0.98, 0.72, 0.08);
uniform vec3 u_bei : source_color = vec3(0.56, 0.30, 0.12);
uniform float u_roughness = 0.10;
// Nieuw 3D-model: berghout en dolboord zijn echte onderdelen, dus geen geschilderde streep/rand; antifouling tot u_anti.
uniform bool u_bands = true;
uniform float u_anti = -0.062;

varying vec3 v_loc;

void vertex() {
	v_loc = VERTEX;
}

void fragment() {
	vec3 col = COLOR.rgb;
	float f = clamp((v_loc.x - u_sx.x) / max(u_sx.y, 1e-4), 0.0, 62.99);
	int i = int(f);
	float u = f - float(i);
	float ys = mix(u_sheer[i], u_sheer[i + 1], u);
	float yr = mix(u_rail[i], u_rail[i + 1], u);

	// Strakke hoogglans: egale kleuren zonder houtnerf, ruis of donkere banden.
	bool is_outer = (COLOR.r > 0.3 && COLOR.g < 0.08);
	float rough = 0.10;
	float metal = 0.0;
	float cc = 1.0;
	float cc_r = 0.04;

	if (is_outer) {
		vec3 c = u_red;
		float e = max(fwidth(v_loc.y) * 0.8, 0.003);
		float stripe_m = 1.0 - smoothstep(0.026 - e, 0.026 + e, abs(v_loc.y - yr));
		float rail_m = smoothstep(ys - 0.054 - e, ys - 0.054 + e, v_loc.y);
		float anti_m = 1.0 - smoothstep(u_anti - e, u_anti + e, v_loc.y);
		if (!u_bands) {
			stripe_m = 0.0;
			rail_m = 0.0;
		}
		c = mix(c, u_yel, stripe_m);
		c = mix(c, u_bei, rail_m);
		c = mix(c, vec3(0.015, 0.018, 0.028), anti_m);
		col = c;
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	CLEARCOAT = cc;
	CLEARCOAT_ROUGHNESS = cc_r;
}
