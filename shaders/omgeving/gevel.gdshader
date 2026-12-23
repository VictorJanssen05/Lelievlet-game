shader_type spatial;
render_mode cull_back;
// Gevels en daken van de echte gebouwen (tools/omgeving/maak_gebouwen.py).
// UV: meters langs de gevel en boven de straat; op daken meters langs en tegen de helling op. UV2: muur = breedte en goothoogte; dak = schuin (0/1) en hoogte.
// CUSTOM0: kleur, a = dak. CUSTOM1: toeval per pand, bouwlagen, stijl * 16 + 8 bij een plat dak, bewoond.
uniform sampler2DArray t_lagen : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray t_lagen_n : filter_linear_mipmap, repeat_enable;
uniform float u_avond = 0.0;       // 0 = dag, 1 = nacht: hoeveel lampen er aan zijn

varying flat vec3 v_kleur;
varying flat vec4 v_pand;           // toeval, lagen, stijl, plat
varying flat vec2 v_maat;
varying flat float v_dak;
varying flat float v_bewoond;
varying vec3 v_n;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// hoeveel van een pixel (w breed) binnen [-half, half] ligt: scherp dichtbij, rustig in de verte
float binnen(float x, float halve, float w) {
	return clamp((halve - abs(x)) / w + 0.5, 0.0, 1.0) * min(1.0, 2.0 * halve / w + 0.0001 + step(w, 2.0 * halve));
}

float gladruis(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	v_kleur = pow(CUSTOM0.rgb, vec3(2.2));
	v_dak = CUSTOM0.a;
	float s = floor(CUSTOM1.b * 255.0 + 0.5);
	v_pand = vec4(CUSTOM1.r, floor(CUSTOM1.g * 255.0 + 0.5), floor(s / 16.0), step(8.0, mod(s, 16.0)));
	v_bewoond = CUSTOM1.a;
	v_maat = UV2;
	v_n = NORMAL;
}

void fragment() {
	vec3 n = normalize(v_n);
	vec3 c = v_kleur;
	float ruw = 0.88;
	float spec = 0.35;
	vec3 licht = vec3(0.0);
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), n) + vec3(1e-5, 0.0, 0.0));
	vec3 b = cross(n, t);
	vec2 w = max(fwidth(UV), vec2(1e-4));
	float dicht = 1.0 - smoothstep(0.05, 0.35, max(w.x, w.y));
	if (v_dak > 0.5) {
		bool schuin = v_maat.x > 0.5;
		float laag = schuin ? (v_kleur.r > v_kleur.b * 1.5 ? 1.0 : 2.0) : 8.0;
		float maat = schuin ? 2.2 : 3.0;
		vec3 q = texture(t_lagen, vec3(UV / maat, laag)).rgb * 2.2;
		c *= mix(vec3(1.0), q, 0.85);
		c *= 0.85 + 0.3 * hash(floor(UV * 0.8) + v_pand.x * 71.0) * dicht;
		if (dicht > 0.0) {
			vec3 nm = texture(t_lagen_n, vec3(UV / maat, laag)).rgb * 2.0 - 1.0;
			n = normalize(n + (t * nm.x + b * nm.y) * 0.8 * dicht);
		}
		ruw = schuin ? 0.7 : 0.95;
	} else {
		int stijl = int(v_pand.z);
		float br = v_maat.x;
		float goot = v_maat.y;
		// steen, pleister, hout of plaat
		float laag = stijl == 5 ? 11.0 : (stijl == 6 || stijl == 7 || stijl == 4 ? 10.0 : 0.0);
		bool kapel = v_bewoond > 0.3 && v_bewoond < 0.7;
		if (kapel) {
			laag = 10.0;
		}
		vec2 uvs = UV / (laag == 0.0 ? 1.05 : 2.0);
		vec3 q = texture(t_lagen, vec3(uvs, laag)).rgb * 2.2;
		c *= mix(vec3(1.0), q, laag == 0.0 ? 0.9 : 0.5);
		vec3 nm = texture(t_lagen_n, vec3(uvs, laag)).rgb * 2.0 - 1.0;
		n = normalize(n + (t * nm.x + b * nm.y) * 0.7 * dicht);
		// regenstrepen en opspattend vuil
		c *= 0.86 + 0.14 * smoothstep(0.0, 1.2, UV.y);
		c *= 0.93 + 0.14 * hash(vec2(floor(UV.x * 2.5), v_pand.x * 37.0)) * dicht;

		if (v_bewoond > 0.3 && br > (kapel ? 1.2 : 1.7) && goot > (kapel ? 0.8 : 2.0)) {
			float lagen = max(1.0, floor(goot / (stijl == 0 ? 3.2 : 2.85) + 0.35));
			float vh = goot / lagen;
			// maten van een raam per bouwtijd: vak, breedte, hoogte, borstwering
			vec4 m = stijl == 0 ? vec4(1.75, 1.02, 1.95, 0.62) : stijl == 1 ? vec4(2.7, 2.05, 1.45, 0.85) : stijl == 2 ? vec4(2.4, 1.45, 1.35, 0.9)
				: stijl == 3 ? vec4(2.9, 2.0, 2.15, 0.25) : stijl == 4 ? vec4(3.1, 2.3, 1.5, 0.85) : vec4(1.6, 1.46, vh - 0.42, 0.24);
			if (kapel) {
				lagen = 1.0;
				vh = goot;
				m = vec4(1.5, 1.35, goot - 0.42, 0.22);
			}
			float vakken = max(1.0, floor((br - 0.5) / m.x + 0.3));
			float vb = (br - 0.4) / vakken;
			m.y = min(m.y, vb - 0.35);
			m.z = min(m.z, vh - m.w - (kapel ? 0.12 : 0.25));
			vec2 vak = vec2(floor((UV.x - 0.2) / vb), floor(UV.y / vh));
			float eigen = hash(vak + vec2(v_pand.x * 251.0, floor(br * 7.0)));
			float blind = (kapel ? 0.0 : 1.0) * step(5.0, br) * step(hash(vec2(floor(br * 13.0), v_pand.x * 91.0)), stijl <= 2 ? 0.22 : 0.0);
			float mag = step(0.0, vak.x) * step(vak.x, vakken - 0.5) * step(vak.y, lagen - 0.5) * step(0.0, UV.y) * (1.0 - blind);
			vec2 r = vec2(UV.x - 0.2 - (vak.x + 0.5) * vb, UV.y - vak.y * vh - m.w - m.z * 0.5);
			bool deur = !kapel && vak.y < 0.5 && stijl < 4 && hash(vec2(vak.x, v_pand.x * 311.0)) < (stijl == 0 ? 0.3 : 0.2) && br > 3.0;
			vec3 deurkleur = vec3(0.02);
			if (deur) {
				float dk = hash(vec2(v_pand.x * 17.0, vak.x));
				deurkleur = dk < 0.3 ? vec3(0.012, 0.05, 0.03) : dk < 0.55 ? vec3(0.015, 0.03, 0.09) : dk < 0.75 ? vec3(0.13, 0.015, 0.012) : vec3(0.28, 0.27, 0.24);
				m.y = min(m.y, 1.05);
				m.z = min(2.45, vh - 0.3);
				r.y = UV.y - m.z * 0.5;
			}
			float ver = smoothstep(0.45, 1.1, max(w.x / vb, w.y / vh));       // te ver om losse ramen te zien
			float kozijn = binnen(r.x, m.y * 0.5, w.x) * binnen(r.y, m.z * 0.5, w.y) * mag;
			float dik = stijl == 7 ? 0.035 : 0.075;
			float ruit = binnen(r.x, m.y * 0.5 - dik, w.x) * binnen(r.y, m.z * 0.5 - dik, w.y) * mag;
			// roeden: hoog bovenlicht bij oude huizen, een stijl in brede ramen
			if (stijl == 0) {
				ruit *= 1.0 - binnen(r.y - m.z * 0.24, 0.035, w.y);
			} else if (m.y > 1.6) {
				ruit *= 1.0 - binnen(r.x - m.y * (eigen < 0.5 ? 0.18 : -0.18), 0.035, w.x);
			}
			// latei boven en dorpel onder het raam
			if (stijl <= 2 && !kapel) {
				float latei = binnen(r.x, m.y * 0.5 + 0.1, w.x) * binnen(r.y - m.z * 0.5 - 0.09, 0.09, w.y) * mag;
				float dorpel = deur ? 0.0 : binnen(r.x, m.y * 0.5 + 0.06, w.x) * binnen(r.y + m.z * 0.5 + 0.045, 0.045, w.y) * mag;
				c = mix(c, stijl == 0 ? vec3(0.42, 0.39, 0.33) : c * 0.75, latei * 0.8 * (1.0 - ver));
				c = mix(c, vec3(0.38, 0.37, 0.34), dorpel * (1.0 - ver));
			}
			vec3 hout = stijl == 7 ? vec3(0.10, 0.11, 0.12) : (hash(vec2(v_pand.x * 53.0, 2.0)) < 0.78 || stijl == 0 ? vec3(0.62, 0.61, 0.57) : vec3(0.05, 0.055, 0.06));
			if (deur) {
				float paneel = binnen(r.x, m.y * 0.5 - 0.09, w.x) * binnen(r.y + 0.18, m.z * 0.5 - 0.24, w.y) * mag;
				c = mix(c, hout, kozijn * (1.0 - ver));
				c = mix(c, deurkleur, paneel * (1.0 - ver));
				float boven = binnen(r.x, m.y * 0.5 - 0.09, w.x) * binnen(r.y - m.z * 0.5 + 0.22, 0.13, w.y) * mag;
				ruit = boven;
			} else {
				c = mix(c, hout, kozijn * (1.0 - ver));
			}
			// glas: donkere kamer met gordijn of vitrage, bovenaan schaduw van de neg
			float gordijn = eigen < 0.45 ? smoothstep(0.32, 0.36, abs(r.x) / m.y) : (eigen < 0.62 ? 1.0 : 0.0);
			vec3 kamer = mix(vec3(0.018, 0.021, 0.024), vec3(0.24, 0.23, 0.20), gordijn * (eigen < 0.62 && eigen >= 0.45 ? 0.45 : 0.55));
			if (stijl == 7) {
				kamer = vec3(0.03, 0.04, 0.05);
			}
			kamer *= mix(1.0, 0.45, smoothstep(m.z * 0.5 - 0.35, m.z * 0.5 - 0.08, r.y));
			float deel = mix(ruit, clamp(m.y * m.z / (vb * vh), 0.0, 0.8) * mag, ver);
			c = mix(c, kamer, deel);
			ruw = mix(ruw, 0.09, deel);
			spec = mix(spec, 0.75, deel);
			n = normalize(mix(n, normalize(v_n), deel));
			// 's avonds: niet overal thuis, warm en verschillend per kamer
			float aan = step(hash(vak * 1.7 + v_pand.x * 97.0), (stijl == 7 || stijl == 4 ? 0.42 : 0.36));
			aan = mix(aan, 0.36, ver);
			vec3 lamp = mix(vec3(1.0, 0.56, 0.22), vec3(1.0, 0.80, 0.55), hash(vak + 7.0 + v_pand.x * 13.0));
			licht = lamp * deel * aan * u_avond * (0.55 + 0.6 * eigen);
			// balkons bij flats: een licht hek voor de onderste meter van het vak
			if ((stijl == 1 || stijl == 4) && goot > 8.5 && vak.y > 0.5 && mag > 0.5 && mod(vak.x + floor(v_pand.x * 7.0), 2.0) < 0.5 && blind < 0.5) {
				float hek = binnen(UV.y - vak.y * vh - 0.5, 0.5, w.y) * binnen(r.x, vb * 0.46, w.x) * (1.0 - ver * 0.6);
				float spijl = mix(step(0.5, fract(UV.x * 9.0)), 0.5, smoothstep(0.03, 0.08, w.x));
				vec3 paneel = v_pand.x < 0.5 ? vec3(0.50, 0.50, 0.47) : vec3(0.30, 0.33, 0.35);
				c = mix(c, paneel * (v_pand.x < 0.5 ? 1.0 : 0.6 + 0.4 * spijl), hek * 0.92);
				ruw = mix(ruw, 0.7, hek);
				licht *= 1.0 - hek;
				float schaduw = binnen(UV.y - (vak.y + 1.0) * vh + 0.18, 0.18, w.y) * binnen(r.x, vb * 0.46, w.x);
				c *= 1.0 - 0.45 * schaduw * (1.0 - ver);
			}
		}
		// daklijst of goot
		if (stijl <= 3 && goot > 2.0 && br > 1.0 && !kapel) {
			float lijst = binnen(UV.y - goot + 0.11, 0.11, w.y);
			c = mix(c, vec3(0.55, 0.54, 0.50), lijst * (stijl == 3 ? 0.25 : 0.85));
		}
		c = mix(c, vec3(0.10, 0.09, 0.085), (kapel ? 0.0 : 1.0) * (1.0 - smoothstep(0.28, 0.34, UV.y)) * step(0.0, UV.y) * 0.6);
	}
	// echte baksteentinten, vuil en schaduw onder de goot
	float grof = gladruis(UV * 0.55 + v_pand.x * 90.0);
	float fijn_r = gladruis(UV * vec2(2.6, 1.7) + v_pand.x * 37.0);
	if (v_dak < 0.5) {
		float goot2 = v_maat.y;
		float muur = 1.0 - smoothstep(0.2, 0.5, ruw < 0.5 ? 1.0 : 0.0);
		if (v_kleur.r > v_kleur.b * 1.35) {
			// halfsteensverband: elke steen een eigen tint, een paar donker gebakken
			vec2 st = UV / vec2(0.215, 0.0625);
			st.x += 0.5 * mod(floor(st.y), 2.0);
			float hs = hash(floor(st) + v_pand.x * 17.0);
			float los = 1.0 - smoothstep(0.03, 0.12, max(w.x, w.y));
			vec3 oud = vec3(dot(c, vec3(0.35, 0.45, 0.20)));
			vec3 bak = mix(c, oud * vec3(1.55, 0.98, 0.72), 0.55);
			bak *= mix(1.0, mix(0.72, 1.22, hs), los * 0.8);
			bak = mix(bak, bak * vec3(0.55, 0.52, 0.58), step(0.90, hs) * los * 0.8);
			bak *= mix(0.80, 1.16, grof) * mix(0.90, 1.08, fijn_r);
			c = mix(c, bak, muur);
		} else {
			c *= mix(1.0, mix(0.86, 1.07, grof), muur);
		}
		c *= mix(1.0, 0.60, smoothstep(goot2 - 0.75, goot2 - 0.05, UV.y) * muur * step(2.0, goot2));
		float nat2 = 1.0 - smoothstep(0.0, 1.1, UV.y + 0.5 * fijn_r);
		c = mix(c, c * vec3(0.52, 0.58, 0.42), nat2 * 0.75 * muur);
	} else {
		// dak: pannen niet allemaal even oud, mos in de lage hoeken
		vec2 pan = floor(UV / vec2(0.22, 0.30));
		float los = 1.0 - smoothstep(0.05, 0.25, max(w.x, w.y));
		c = mix(c, vec3(dot(c, vec3(0.4, 0.4, 0.2))) * vec3(1.35, 0.95, 0.78), 0.40);
		c *= mix(1.0, mix(0.72, 1.18, hash(pan + v_pand.x * 7.0)), los * 0.7) * mix(0.74, 1.12, grof);
		c = mix(c, vec3(0.075, 0.090, 0.030), smoothstep(0.58, 0.85, grof * 0.6 + fijn_r * 0.4) * 0.55);
	}
	ALBEDO = c;
	ROUGHNESS = ruw;
	SPECULAR = spec;
	EMISSION = licht * mix(1.6, 0.5, smoothstep(400.0, 2500.0, length(VERTEX)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
