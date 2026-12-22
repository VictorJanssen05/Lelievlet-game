shader_type spatial;
render_mode cull_disabled;
// Boten in de jachthavens (HavenBoten): één mesh per soort, in een MultiMesh. UV.x = nummer van het onderdeel,
// COLOR = rompkleur, INSTANCE_CUSTOM.rgb = dekzeil, INSTANCE_CUSTOM.a = fase van het deinen (kleiner dan 0: aan land).
varying flat int deel;
varying flat vec3 romp;
varying flat vec3 doek;
varying vec3 pl;

void vertex() {
	deel = int(UV.x + 0.5);
	romp = COLOR.rgb;
	doek = INSTANCE_CUSTOM.rgb;
	pl = VERTEX;
	if (INSTANCE_CUSTOM.a >= 0.0) {
		float f = INSTANCE_CUSTOM.a * 6.2832;
		float rol = 0.012 * sin(TIME * 1.35 + f) + 0.006 * sin(TIME * 2.1 + f * 3.0);
		VERTEX.yz = vec2(VERTEX.y + VERTEX.z * rol, VERTEX.z - VERTEX.y * rol);
		VERTEX.y += 0.018 * sin(TIME * 1.05 + f * 2.0);
	}
}

float ruis(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7)), dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(i + vec2(1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void fragment() {
	vec3 k = vec3(0.80, 0.80, 0.76);
	float ruw = 0.28;
	float lak = 0.5;
	float metaal = 0.0;
	float vlek = ruis(pl.xz * 2.3 + pl.y * 3.1);
	if (deel == 0) {
		k = romp;
		float vuil = smoothstep(0.30, 0.02, pl.y);
		k *= 1.0 - 0.28 * vuil * (0.5 + 0.5 * vlek);
		float w = max(fwidth(pl.y), 0.004);
		k = mix(vec3(0.025, 0.04, 0.09), k, smoothstep(0.05 - w, 0.05 + w, pl.y));
		k = mix(k, vec3(0.02, 0.04, 0.12), smoothstep(0.09 - w, 0.09 + w, pl.y) * (1.0 - smoothstep(0.13 - w, 0.13 + w, pl.y)));
	} else if (deel == 1) {
		k *= 0.90 + 0.12 * vlek;
	} else if (deel == 2) {
		k = doek * (0.84 + 0.22 * vlek);
		ruw = 0.88;
		lak = 0.0;
	} else if (deel == 3) {
		k = vec3(0.018, 0.024, 0.028);
		ruw = 0.06;
	} else if (deel == 4) {
		float plank = smoothstep(0.0, 0.12, abs(fract(pl.z * 11.0) - 0.5));
		k = vec3(0.30, 0.17, 0.08) * (0.65 + 0.35 * plank) * (0.85 + 0.3 * vlek);
		ruw = 0.7;
		lak = 0.1;
	} else if (deel == 5) {
		k = vec3(0.025);
		ruw = 0.6;
		lak = 0.1;
	} else if (deel == 6) {
		k = vec3(0.62, 0.63, 0.64);
		metaal = 0.75;
		ruw = 0.36;
		lak = 0.0;
	} else if (deel == 7) {
		k = vec3(0.05, 0.13, 0.42);
		ruw = 0.5;
	} else if (deel == 8) {
		k = vec3(0.12, 0.09, 0.07);
		ruw = 0.95;
		lak = 0.0;
	}
	ALBEDO = k;
	ROUGHNESS = ruw;
	METALLIC = metaal;
	CLEARCOAT = lak;
	CLEARCOAT_ROUGHNESS = 0.12;
}
