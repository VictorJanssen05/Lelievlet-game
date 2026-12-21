// Linear radiance shared by the sky and the low-cost lake reflection.
uniform float u_cover = 0.35;

vec3 horizon_light() {
	return mix(vec3(0.69, 0.80, 0.87), vec3(0.50, 0.58, 0.65), u_cover);
}

vec3 daylight(vec3 d, vec3 sun) {
	float y = clamp(d.y, 0.0, 1.0);
	float sd = clamp(dot(d, sun), 0.0, 1.0);
	vec3 zenith = mix(vec3(0.07, 0.24, 0.53), vec3(0.22, 0.32, 0.44), u_cover);
	vec3 sky_light = mix(horizon_light(), zenith, 1.0 - pow(1.0 - sqrt(y), 1.65));
	return sky_light + vec3(1.0, 0.86, 0.66) * (0.32 * pow(sd, 6.0)
		+ 0.58 * pow(sd, 55.0)) * (1.0 - 0.85 * u_cover);
}
