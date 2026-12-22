// Hoe beschadigde lak eruitziet, voor de plek waar je aan klust (schade_plek) en voor alle andere boten (schade_vel).
float hash_z(vec2 p, float zaad) { return fract(sin(dot(p, vec2(127.1, 311.7)) + zaad) * 43758.5453); }
float ruis_z(vec2 p, float zaad) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_z(i, zaad), hash_z(i + vec2(1.0, 0.0), zaad), f.x), mix(hash_z(i + vec2(0.0, 1.0), zaad), hash_z(i + vec2(1.0, 1.0), zaad), f.x), f.y);
}

// m = plek in meters, v = hoe erg dit punt is (0..1), ernst: < 0,35 alleen de lak, < 0,7 tot op de grondverf, daarboven blank staal
vec3 lak_kapot(vec2 m, float v, float ernst, vec3 lak, float zaad, out float ruw, out float metaal, out float dekt) {
	float grof = ruis_z(m * vec2(60.0, 130.0), zaad);
	float streep = ruis_z(m * vec2(28.0, 620.0), zaad);
	float schram = smoothstep(0.62, 0.80, streep);
	vec3 grond = mix(vec3(0.38, 0.39, 0.39), vec3(0.24, 0.23, 0.22), grof);
	vec3 diep = mix(grond, vec3(0.085, 0.060, 0.045), schram * 0.85);
	float bladder = smoothstep(0.30, 0.42, v + 0.45 * (grof - 0.5));
	diep = mix(mix(lak * 0.45, vec3(0.50, 0.46, 0.40), 0.18 + 0.4 * schram), diep, bladder);
	// ondiep: doffe, lichtere streken in de lak zelf
	vec3 ondiep = mix(lak * 0.82, lak * 0.55 + vec3(0.17), smoothstep(0.35, 0.75, streep));
	float d = smoothstep(0.22, 0.46, ernst);
	vec3 c = mix(ondiep, diep, d);
	// blank staal in het hart van een diepe plek, met een bruin randje
	float staal = smoothstep(0.62, 0.80, ernst) * smoothstep(0.50, 0.66, v + 0.30 * (grof - 0.5));
	float rand = staal * (1.0 - smoothstep(0.66, 0.86, v + 0.30 * (grof - 0.5)));
	c = mix(c, mix(vec3(0.46, 0.47, 0.49), vec3(0.30, 0.30, 0.31), streep), staal);
	c = mix(c, vec3(0.20, 0.10, 0.05), rand * 0.55);
	metaal = staal * (1.0 - rand) * 0.75;
	ruw = mix(mix(0.70, 0.93, d), 0.42 + 0.25 * streep, staal);
	dekt = mix(0.80 * smoothstep(0.10, 0.60, v), smoothstep(0.04, 0.30, v), d);
	return c;
}
