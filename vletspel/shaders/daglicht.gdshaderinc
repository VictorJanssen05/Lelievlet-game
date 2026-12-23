// Linear radiance shared by the sky and the low-cost lake reflection.
uniform float u_cover = 0.35;
uniform int u_period = 1;
uniform vec3 u_horizon = vec3(0.94, 0.48, 0.25);

vec3 daylight(vec3 d, vec3 sun) {
	float y = clamp(d.y, 0.0, 1.0);
	float sd = clamp(dot(d, sun), 0.0, 1.0);
	vec3 zenith = mix(vec3(0.07, 0.24, 0.53), vec3(0.22, 0.32, 0.44), u_cover);
	vec3 glow = vec3(1.0, 0.86, 0.66);
	if (u_period == 1) {
		zenith = vec3(0.055, 0.118, 0.265);
		glow = vec3(1.95, 0.76, 0.23);
	} else if (u_period == 2) {
		zenith = vec3(0.016, 0.026, 0.102);
		glow = vec3(0.82, 0.16, 0.064);
	} else if (u_period == 3) {
		zenith = vec3(0.003, 0.007, 0.026);
		glow = vec3(0.07, 0.12, 0.24);
	}
	vec3 sky_light = mix(u_horizon, zenith, 1.0 - pow(1.0 - sqrt(y), 1.65));
	return sky_light + glow * (0.32 * pow(sd, 6.0)
		+ 0.58 * pow(sd, 55.0)) * (1.0 - 0.85 * u_cover);
}
