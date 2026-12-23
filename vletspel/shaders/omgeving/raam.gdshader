shader_type spatial;
render_mode cull_back;
// Kozijnen, ruiten en deuren van de huizen langs het water (scripts/world/omgeving/sier.gd).
// UV = waar het punt aan vastzit (deel van breedte en hoogte), VERTEX.xy = meters daarvandaan. INSTANCE_CUSTOM = breedte, hoogte, toeval, soort.
uniform float u_avond = 0.0;

varying flat vec3 v_kleur;
varying flat vec4 v_raam;
varying flat float v_deel;
varying vec2 v_p;        // plek op het raam in meters, midden = 0
varying vec3 v_oog;      // kijkrichting in de assen van het raam

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float in_vak(vec2 p, vec2 h, vec2 w) {
	vec2 a = clamp((h - abs(p)) / w + 0.5, 0.0, 1.0);
	return a.x * a.y;
}

void vertex() {
	v_raam = INSTANCE_CUSTOM;
	v_kleur = pow(COLOR.rgb, vec3(2.2));
	v_deel = UV2.x;
	VERTEX.xy += UV * v_raam.xy;
	v_p = VERTEX.xy;
	vec3 oog = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	v_oog = VERTEX - oog;
}

void fragment() {
	int deel = int(v_deel + 0.5);
	int soort = int(v_raam.w + 0.5);
	bool is_deur = soort == 3;
	vec3 lak = is_deur ? vec3(0.62, 0.61, 0.56) : v_kleur;
	float glas = deel == 1 ? 1.0 : 0.0;
	vec3 c = lak * (0.93 + 0.1 * hash(floor(v_p * 3.0) + v_raam.z * 31.0));
	float ruw = 0.45;
	vec3 licht = vec3(0.0);
	vec2 maat = v_raam.xy * 0.5;
	if (deel == 2) {
		c = vec3(0.36, 0.35, 0.32);
		ruw = 0.85;
	} else if (deel == 3) {
		c = v_kleur;
		ruw = 0.3;
	} else if (deel == 4) {          // veraf: kozijn en ruit in één vlak
		vec2 w = max(fwidth(v_p), vec2(1e-4));
		glas = in_vak(v_p, maat - 0.075, w);
		if (soort == 0) {
			glas *= 1.0 - clamp((0.04 - abs(v_p.y - 0.4 * maat.y)) / w.y + 0.5, 0.0, 1.0);
		} else if (soort == 1 || soort == 4) {
			glas *= 1.0 - clamp((0.05 - abs(v_p.x - (soort == 1 ? 0.4 * maat.x : 0.0))) / w.x + 0.5, 0.0, 1.0);
		} else if (is_deur) {
			float paneel = step(v_p.y, 0.6 * maat.y);
			c = mix(c, v_kleur, glas * paneel);
			glas *= 1.0 - paneel;
		}
	}
	if (glas > 0.0) {
		// kamer achter het glas: zijwanden, vloer, plafond en achterwand verschuiven echt mee als je langs vaart
		vec3 r = normalize(v_oog);
		vec3 ruimte = vec3(maat.x + 0.8, maat.y + 0.5, 3.2);
		vec3 p = vec3(v_p, 0.0);
		vec3 rr = vec3(abs(r.x) < 1e-3 ? 1e-3 : r.x, abs(r.y) < 1e-3 ? 1e-3 : r.y, min(r.z, -1e-3));
		vec3 ts = vec3((sign(rr.x) * ruimte.x - p.x) / rr.x, (sign(rr.y) * ruimte.y - p.y) / rr.y, -ruimte.z / rr.z);
		float tt = min(ts.x, min(ts.y, ts.z));
		vec3 h = p + rr * tt;
		float t1 = hash(vec2(v_raam.z * 91.0, 3.0));
		vec3 muur = mix(vec3(0.30, 0.27, 0.22), vec3(0.20, 0.23, 0.24), t1);
		vec3 kamer = tt == ts.y ? (rr.y < 0.0 ? vec3(0.13, 0.08, 0.05) : vec3(0.42)) : muur;
		if (tt == ts.z) {        // kast of schilderij aan de achterwand
			kamer = mix(kamer, vec3(0.07, 0.05, 0.04) + 0.1 * t1, step(h.y, -0.1) * step(abs(h.x - (t1 - 0.5)), 0.7));
			kamer = mix(kamer, vec3(0.10, 0.16, 0.2) * (0.5 + t1), step(abs(h.y - 0.5), 0.28) * step(abs(h.x + 0.4 - t1), 0.38));
		}
		float dag = 0.10 + 0.22 * exp(h.z * 0.9);
		// gordijnen, vitrage of rolgordijn
		float g = hash(vec2(v_raam.z * 57.0, 9.0));
		float stof = g < 0.5 ? smoothstep(0.62, 0.66, abs(v_p.x) / maat.x) : g < 0.68 ? 0.75 : g < 0.8 ? step(maat.y * (0.9 - g), v_p.y) : 0.0;
		float plooi = 0.75 + 0.25 * sin(v_p.x * 48.0);
		vec3 stofkleur = mix(vec3(0.42, 0.40, 0.35), hash(vec2(v_raam.z * 13.0, 5.0)) < 0.3 ? vec3(0.24, 0.12, 0.09) : vec3(0.36, 0.37, 0.36), 0.6) * plooi;
		vec3 binnen = mix(kamer * dag, stofkleur * 0.55, stof);
		binnen *= mix(1.0, 0.45, smoothstep(maat.y - 0.35, maat.y - 0.08, v_p.y));
		c = mix(c, binnen, glas);
		ruw = mix(ruw, 0.04, glas);
		float aan = step(hash(vec2(v_raam.z * 211.0, 1.0)), 0.42);
		vec3 lamp = mix(vec3(1.0, 0.58, 0.26), vec3(1.0, 0.80, 0.56), t1);
		licht = lamp * glas * aan * u_avond * mix(kamer * 3.2 + 0.12, stofkleur * 1.7, stof);
	}
	ALBEDO = c;
	ROUGHNESS = ruw;
	SPECULAR = mix(0.4, 0.8, glas);
	EMISSION = licht * 1.3;
}
