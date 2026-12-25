// Bomen en struiken buigen mee met de echte wind; voor de volledige boom (stam en blad) en het fotokaartje hetzelfde.
// natuur_wind: xy = richting (x, z), z = kracht (1 = 8 m/s), w = tempo, telt op (WorldBuilder.update_world)
global uniform vec4 natuur_wind;

// 0..1: windvlagen die over het bos trekken
float bos_vlaag(vec2 p) {
	float d = dot(p, natuur_wind.xy);
	float z = dot(p, vec2(-natuur_wind.y, natuur_wind.x));
	float t = natuur_wind.w;
	return clamp(0.5 + 0.32 * sin(t * 0.9 - d * 0.055 + sin(z * 0.03 + t * 0.21)) + 0.22 * sin(t * 1.7 - d * 0.11 + z * 0.05), 0.0, 1.0);
}

// hoeveel een punt op hoogte h (m) van de boom met zijn voet op p opzij gaat
vec3 bos_buig(vec2 p, float h) {
	float v = bos_vlaag(p);
	float eigen = dot(p, vec2(0.37, 0.53));
	float mee = natuur_wind.z * (0.25 + 0.85 * v + 0.22 * sin(natuur_wind.w * 1.9 + eigen));
	float zij = natuur_wind.z * 0.28 * sin(natuur_wind.w * 1.35 + eigen * 1.7);
	vec2 o = (natuur_wind.xy * mee + vec2(-natuur_wind.y, natuur_wind.x) * zij) * h * h / (h + 9.0) * 0.034;
	return vec3(o.x, 0.0, o.y);
}

// Loof in de zon is iets doffer groen dan de foto van een los blad.
vec3 blad_kleur(vec3 c) {
	return mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.92) * vec3(0.82, 0.84, 0.80);
}
