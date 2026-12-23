// Windgolven van de plas (scripts/core/golf_veld.gd): dezelfde som als EnvState._spec_deeltje. 48 golven, van lang naar kort.
// Een waterdeeltje dat in rust op p ligt, draait rondjes (Gerstner): scherpe toppen en vlakke dalen. Hoe hoog elke golf op
// een plek is, volgt uit de Hs (u_amp.b) en Tp (u_amp.a) van die plek. Naar golfsimulatie.html van Victor.
uniform bool u_spec_on = false;
uniform vec4 u_golf[48];      // kx, kz, w, fase
uniform vec3 u_golf2[48];     // uitwijking x en z per m hoogte, k
uniform sampler2D u_golf_tab : filter_linear, repeat_disable;   // 5 breed, een rij per Tp: 16 amplitudes bij Hs = 1 m; steilte, opzet, spreiding
uniform vec3 u_golf_tp = vec3(0.5, 1.5, 32.0);                  // Tp van de eerste en laatste rij, aantal rijen
uniform float u_kop = 10.0;   // zoveel keer de gewone spreiding moet een top steiler zijn om wit te worden
uniform vec4 u_rimpel[24];    // richting x, z, k, fase

// ver: afstand tot de camera; korte golven vervagen daar, tegen flikkeren.
// n: normaal. j: 1 = vlak water, 0 = een top die omslaat. spreid: hoeveel j hier gewoonlijk schommelt. top: kleur van de toppen.
vec3 plasgolf(vec2 p, vec2 hstp, float ver, out vec3 n, out float j, out float spreid, out float top) {
	n = vec3(0.0, 1.0, 0.0);
	j = 1.0;
	spreid = 0.0;
	top = 0.0;
	if (hstp.x <= 0.001) {
		return vec3(0.0);
	}
	float r = clamp((hstp.y - u_golf_tp.x) / (u_golf_tp.y - u_golf_tp.x), 0.0, 1.0);
	r = (r * (u_golf_tp.z - 1.0) + 0.5) / u_golf_tp.z;
	vec4 amp[4];
	for (int i = 0; i < 4; i++) {
		amp[i] = textureLod(u_golf_tab, vec2((float(i) + 0.5) / 5.0, r), 0.0) * hstp.x;
	}
	vec4 rest = textureLod(u_golf_tab, vec2(0.9, r), 0.0);
	float lam = min(1.0, 0.95 / (hstp.x * rest.x));
	spreid = lam * hstp.x * rest.z;
	vec3 d = vec3(0.0, lam * hstp.x * hstp.x * rest.y, 0.0);
	vec2 hg = vec2(0.0);
	float xx = 1.0;
	float zz = 1.0;
	float xz = 0.0;
	for (int i = 0; i < 48; i++) {
		vec4 g = u_golf[i];
		vec3 u = u_golf2[i];
		if (ver * u.z > 163.36) {      // verder dan 26 golflengtes: niet meer te zien
			break;
		}
		int f = i / 3;
		float a = amp[f >> 2][f & 3] * (1.0 - smoothstep(62.8, 163.36, ver * u.z));
		float ph = dot(g.xy, p) - g.z * u_time + g.w;
		float s = a * sin(ph);
		float c = a * cos(ph);
		vec2 q = lam * u.xy;
		d += vec3(-q.x * s, c, -q.y * s);
		hg -= s * g.xy;
		xx -= c * q.x * g.x;
		zz -= c * q.y * g.y;
		xz -= c * q.x * g.y;
		top += c * u.z;
	}
	n = cross(vec3(xz, hg.y, zz), vec3(xx, hg.x, xz));
	n /= max(n.y, 0.15);
	j = xx * zz - xz * xz;
	return d;
}

// Golfjes van 0,2 tot 3 m, alleen in het licht. Vlekken met meer en minder rimpels drijven met de wind mee.
vec2 rimpels(vec2 p, float ver) {
	vec2 drift = u_wind * u_wind_spd * 0.6 * u_time;
	float vlek = smoothstep(0.25, 0.8, 0.65 * vns((p - drift) * 0.045) + 0.35 * vns((p - drift) * 0.13));
	float rs = clamp(u_wind_spd / 7.0, 0.05, 1.0) * (0.35 + 0.65 * vlek);
	vec2 q = p + 1.5 * vec2(vns(p * 0.21), vns(p * 0.21 + 17.0)) - 0.75;
	vec4 m = vec4(vns(p * 0.09), vns(p * 0.14 + 9.3), vns(p * 0.20 + 21.7), vns(p * 0.28 + 40.3)) * 0.6 + 0.4;
	vec2 g = vec2(0.0);
	for (int i = 0; i < 24; i++) {
		vec4 r = u_rimpel[i];
		float vaag = 1.0 - smoothstep(250.0, 1000.0, ver * r.z);
		g += 0.06 * m[i & 3] * vaag * cos(r.z * dot(r.xy, q) - sqrt(9.81 * r.z) * u_time + r.w) * r.xy;
	}
	return g * rs;
}
