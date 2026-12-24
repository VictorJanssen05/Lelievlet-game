shader_type spatial;
render_mode cull_back;

// Opaque marine enamel on steel. The pigment hides the conducting substrate.
uniform vec3 u_kleur : source_color = vec3(0.36, 0.045, 0.075);
uniform float u_ruwheid = 0.32;
uniform float u_lak = 0.36;
uniform float u_lak_ruwheid = 0.22;
uniform sampler2D u_huid : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 u_huid_schaal = vec2(5.5, 5.5);
uniform float u_huid_sterkte = 0.19;
uniform float u_anti = 0.019;
uniform float u_hoogte = 0.0;        // m, hoogte van het draaipunt in de boot (roer); 0 voor de romp zelf
uniform bool u_onder_zwart = false;    // vletten van de zeilschool: alleen de bovenste gang is gekleurd, onder het berghout zwart
uniform vec3 u_anti_kleur : source_color = vec3(0.015, 0.018, 0.028);
uniform float u_anti_ruwheid = 0.55;
uniform vec3 u_sun = vec3(0.0,1.0,0.0);
uniform vec3 u_sun_col = vec3(0.0);
uniform vec4 u_waves[8];
uniform vec3 u_waves2[8];
uniform float u_time = 0.0;
global uniform float waterpeil;      // m, het water waar je nu op vaart (WaterSystem); 0 op de plas
instance uniform float vuil : hint_range(0.0, 1.0) = 0.0;
varying float v_y;
varying float v_x;
varying vec3 world_p;

void vertex() {
	v_y = VERTEX.y + u_hoogte;
	v_x = VERTEX.x;
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_p.y -= waterpeil;
}

void fragment() {
	float e = max(fwidth(v_y) * 0.8, 0.002);
	float anti = 1.0 - smoothstep(u_anti - e, u_anti + e, v_y);
	// The imported hull supplies metre UVs but no tangents. Use the actual face.
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec2 ux = dFdx(UV), uy = dFdy(UV);
	vec3 a = cross(dy, NORMAL), b = cross(NORMAL, dx);
	vec3 t = a * ux.x + b * uy.x;
	vec3 v = a * ux.y + b * uy.y;
	float inv = inversesqrt(max(max(dot(t,t), dot(v,v)), 1e-20));
	vec2 skin = texture(u_huid, UV * u_huid_schaal).rg * 2.0 - 1.0;
	vec2 roller = texture(u_huid, UV * vec2(0.34,1.65)).rg * 2.0 - 1.0;
	vec2 plate = texture(u_huid, UV * vec2(0.046,0.11)).rg * 2.0 - 1.0;
	vec2 slope = skin * u_huid_sterkte + roller * 0.052 + plate * 0.034;
	NORMAL = normalize(NORMAL + (t * slope.x + v * slope.y) * inv);
	vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL,0.0)).xyz;
	// Approximate reflected sunlight on the topsides from the lake wave phases.
	float surface = 0.0;
	float focus = 0.0;
	for (int i=0; i<8; i++) {
		vec4 w = u_waves[i];
		float phase = w.z * dot(w.xy,world_p.xz) - u_waves2[i].x * u_time + u_waves2[i].z;
		surface += w.w * sin(phase);
		focus += w.w * w.z * cos(phase + w.z * world_p.y * 0.65);
	}
	float height = world_p.y - surface;
	float wet = 1.0 - smoothstep(0.008,0.105,height + 0.022 * roller.x);
	vec3 paint = mix(u_kleur, u_anti_kleur, anti);
	if (u_onder_zwart) {      // midden van het berghout van de vlet, op 4 mm na
		float hart = 0.1993 + v_x * (-0.0052 + v_x * (0.0377 + v_x * (0.0037 + v_x * 0.0012)));
		paint = mix(paint, u_anti_kleur, 1.0 - smoothstep(hart - e, hart + e, v_y));
	}
	// Use: a thin green waterline, dull film and run-off streaks under the gunwale. Washes off.
	float streep = texture(u_huid, UV * vec2(3.1,0.11)).r;
	float rand = (1.0 - smoothstep(0.03, 0.17 + 0.07 * roller.y, v_y)) * (1.0 - anti);
	float loop = smoothstep(0.50,0.72,streep) * smoothstep(0.10,0.42,v_y);
	float aanslag = vuil * clamp(0.18 + 0.62 * rand + 0.42 * loop, 0.0, 0.8);
	paint = mix(paint, mix(vec3(0.10,0.095,0.075), vec3(0.055,0.075,0.030), rand), aanslag);
	ALBEDO = paint * (1.0 - 0.13 * wet);
	ROUGHNESS = clamp(mix(u_ruwheid + 0.10*roller.x + 0.045*plate.y, u_anti_ruwheid, anti) * (1.0 - 0.44 * wet),0.12,0.72);
	ROUGHNESS = mix(ROUGHNESS, 0.78, aanslag);
	METALLIC = 0.0;
	CLEARCOAT = mix(mix(u_lak, 0.10, anti), 0.75, wet) * (1.0 - aanslag);
	CLEARCOAT_ROUGHNESS = mix(mix(u_lak_ruwheid, 0.39, anti), 0.11, wet);
	float incidence = max(dot(n,vec3(u_sun.x,-u_sun.y,u_sun.z)),0.0);
	float band = smoothstep(-0.02,0.04,height)*(1.0-smoothstep(0.09,0.54,height));
	float glints = smoothstep(0.018,0.14,focus);
	EMISSION = u_sun_col * (paint + vec3(0.036,0.046,0.049)) * incidence * band * glints * 0.68;
}
