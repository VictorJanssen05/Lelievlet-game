shader_type spatial;
render_mode cull_disabled;

uniform vec2 u_eyes[3];
uniform float u_eye_radius = 0.0065;
uniform bool u_plate = false;
uniform bool u_drill = true;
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

uniform sampler2D u_huid : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying float world_y;
global uniform float waterpeil;      // m, het water waar je nu op vaart (WaterSystem); 0 op de plas
varying vec3 v_loc;

void vertex() {
	v_loc = VERTEX;
	world_y = (MODEL_MATRIX * vec4(VERTEX,1.0)).y - waterpeil;
}

void fragment() {
	vec3 col = COLOR.rgb;
	float f = clamp((v_loc.x - u_sx.x) / max(u_sx.y, 1e-4), 0.0, 62.99);
	int i = int(f);
	float u = f - float(i);
	float ys = mix(u_sheer[i], u_sheer[i + 1], u);
	float yr = mix(u_rail[i], u_rail[i + 1], u);

	// Older hull mesh: use model coordinates because this mesh has no UVs.
	bool is_outer = (COLOR.r > 0.3 && COLOR.g < 0.08);
	float rough = u_roughness;
	float metal = 0.0;
	float cc = 0.16;
	float cc_r = 0.30;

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
		vec2 uv_m = vec2(v_loc.x + v_loc.z * 0.41, v_loc.y);
		vec2 mill = texture(u_huid, uv_m * vec2(0.34,1.65)).rg * 2.0 - 1.0;
		vec2 peel = texture(u_huid, uv_m * 5.5).rg * 2.0 - 1.0;
		float wet = 1.0 - smoothstep(0.008,0.105,world_y);
		col *= 1.0 - 0.13 * wet;
		rough = mix(0.32 + 0.10 * mill.x, 0.55, anti_m) * (1.0 - 0.44 * wet);
		cc = mix(0.36, 0.75, wet);
		cc_r = mix(0.22, 0.11, wet);
		vec2 slope = mill * 0.052 + peel * 0.19;
		vec3 tilt = mat3(VIEW_MATRIX * MODEL_MATRIX) * vec3(slope, slope.x * 0.41);
		NORMAL = normalize(NORMAL + tilt);
	}

	bool plate = u_plate || (v_loc.x > 2.58 && v_loc.x < 2.82 && abs(v_loc.z) < 0.019 && v_loc.y > 0.733);
	if (plate) {
		if (u_drill) {
			for (int j=0; j<3; j++) {
				if (distance(v_loc.xy, u_eyes[j]) < u_eye_radius) { discard; }
			}
		}
		col = u_bei;
		rough = 0.36;
		cc = 0.24;
		cc_r = 0.21;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	CLEARCOAT = cc;
	CLEARCOAT_ROUGHNESS = cc_r;
}
