shader_type spatial;
render_mode cull_disabled;
// Gebouwblokken van Stad (scripts/world/stad.gd). CUSTOM0 = gevelkleur (rgb) en hoogte/200 (a).
// Vlakke normalen per driehoek uit de afgeleiden: de mesh deelt zijn hoekpunten tussen dak en muren.

varying vec3 v_kleur;
varying float v_hoog;
varying vec3 v_wereld;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	v_kleur = CUSTOM0.rgb;
	v_hoog = CUSTOM0.a * 200.0;
	v_wereld = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VERTEX) > 0.0) {
		n = -n;
	}
	NORMAL = n;
	vec3 nw = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	vec3 c = v_kleur;
	float rough = 0.85;
	float spec = 0.3;
	if (abs(nw.y) > 0.7) {
		// plat dak: donker grind/bitumen
		c = mix(vec3(0.20, 0.20, 0.21), c, 0.25);
	} else {
		// ramen: verdiepingen van 3 m, vakken langs de gevel
		float langs = dot(v_wereld.xz, normalize(vec2(-nw.z, nw.x)));
		float verd = fract(v_wereld.y / 3.0);
		float vak = fract(langs / (v_hoog > 40.0 ? 1.8 : 2.6));
		float raam = step(0.28, verd) * step(verd, 0.82) * step(0.18, vak) * step(vak, 0.82);
		raam *= step(0.6, v_wereld.y);   // niet onder het maaiveld
		float glas = smoothstep(30.0, 60.0, v_hoog);
		vec3 ruit = vec3(0.16, 0.20, 0.25) + 0.05 * hash(floor(vec2(langs / 2.6, v_wereld.y / 3.0)));
		c = mix(c, ruit, raam * mix(0.75, 0.9, glas));
		rough = mix(0.85, 0.25, raam);
		spec = mix(0.3, 0.6, raam);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
