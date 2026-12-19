shader_type spatial;
render_mode cull_disabled;

uniform float u_sheer[64];
uniform float u_rail[64];
uniform vec2 u_sx = vec2(-2.85, 0.1);
uniform vec3 u_red : source_color = vec3(0.40, 0.11, 0.14);
uniform vec3 u_yel : source_color = vec3(0.88, 0.66, 0.10);
uniform vec3 u_bei : source_color = vec3(0.74, 0.52, 0.29);
uniform float u_roughness = 0.5;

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
	// Outer hull vertices carry wine-red vertex color (high R, very low G)
	if (COLOR.r > 0.08 && COLOR.g < 0.03) {
		vec3 c = u_red;
		float e = max(fwidth(v_loc.y) * 0.8, 0.003);
		c = mix(c, u_yel, 1.0 - smoothstep(0.024 - e, 0.024 + e, abs(v_loc.y - yr)));
		c = mix(c, u_bei, smoothstep(ys - 0.052 - e, ys - 0.052 + e, v_loc.y));
		c = mix(vec3(0.012, 0.012, 0.014), c, smoothstep(-0.062 - e, -0.062 + e, v_loc.y));
		col = c;
	}
	ALBEDO = col;
	ROUGHNESS = u_roughness;
	METALLIC = 0.0;
}
