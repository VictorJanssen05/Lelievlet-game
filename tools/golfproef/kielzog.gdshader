// Hoogtekaart van het kielzog: per vakje het dichtstbijzijnde stuk spoor, en daar het patroon van eigengolf.m bij de vaart
// van toen. Zie kielzog.gd.
shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D u_tabel : filter_linear, repeat_disable;
uniform vec3 u_n;          // aantal x, y, lagen
uniform vec4 u_schaal;     // eerste x, vakje (m), laagste vaart, log(stap)
uniform vec4 u_dom;        // hoek x, z, maat (m)
uniform vec4 u_a[110];      // plek, richting
uniform vec4 u_b[110];      // vaart, leeftijd (s), sterkte, 1 = begin van een nieuw stuk
uniform int u_aantal = 0;
uniform bool u_varend = false;

float laag(float i, vec2 p, float v) {
	float vi = u_schaal.z * exp(u_schaal.w * i);
	// golflengtes gaan met het kwadraat van de vaart: rek de laag uit tot precies deze vaart
	vec2 q = p * (vi * vi) / (v * v);
	vec2 c = vec2((q.x - u_schaal.x) / u_schaal.y, q.y / u_schaal.y);
	if (c.x < 0.0 || c.x > u_n.x - 1.0 || c.y > u_n.y - 1.0) {
		return 0.0;
	}
	return textureLod(u_tabel, vec2(c.x + 0.5, i * u_n.y + c.y + 0.5) / vec2(u_n.x, u_n.y * u_n.z), 0.0).r;
}

float patroon(vec2 p, float v) {
	float l = clamp(log(max(v, 0.1) / u_schaal.z) / u_schaal.w, 0.0, u_n.z - 1.001);
	float i = floor(l);
	float rand = smoothstep(-58.0, -42.0, p.x) * (1.0 - smoothstep(16.0, 22.0, p.y)) * smoothstep(0.8, 1.4, v);
	return mix(laag(i, p, v), laag(i + 1.0, p, v), l - i) * rand;
}

// afstand tot stuk i, en hoe ver op dat stuk
vec2 bij(int i, vec2 p) {
	vec2 a = u_a[i].xy;
	vec2 ab = u_a[i + 1].xy - a;
	float f = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
	return vec2(length(p - a - ab * f), f);
}

void fragment() {
	vec2 p = u_dom.xy + UV * u_dom.z;
	float h = 0.0;
	if (u_aantal > 1) {
		float dichtst = 1e6;
		for (int i = 0; i < u_aantal - 1; i++) {
			if (u_b[i].w < 0.5) {
				dichtst = min(dichtst, bij(i, p).x);
			}
		}
		float som = 0.0;
		for (int i = 0; i < u_aantal - 1; i++) {
			if (u_b[i].w > 0.5) {
				continue;
			}
			vec2 d = bij(i, p);
			float w = exp(-4.0 * (d.x - dichtst));
			if (w < 0.01) {
				continue;
			}
			// naar lengte: een nieuw stuk begint bij nul en groeit, anders verspringt het patroon bij elk nieuw punt
			w *= length(u_a[i + 1].xy - u_a[i].xy) + 1e-4;
			vec4 a = mix(u_a[i], u_a[i + 1], d.y);
			vec4 b = mix(u_b[i], u_b[i + 1], d.y);
			vec2 r = normalize(a.zw + vec2(1e-5));
			vec2 q = p - a.xy;
			float voor = dot(q, r);
			float x = voor - b.x * b.y;      // plek in het patroon: het vaart door zoals de boot toen voer
			float sterk = b.z;
			bool kop = i == 0 || u_b[i - 1].w > 0.5;
			if (kop && d.y <= 0.0 && !(i == 0 && u_varend)) {
				// voorbij de plek waar de boot stopte: golven komen daar met de halve vaart
				float ver = 0.5 * b.x * b.y;
				sterk *= 1.0 - smoothstep(0.5 * ver, ver + 0.01, voor);
			}
			if (d.y >= 1.0 && (u_b[i + 1].w > 0.5 || i == u_aantal - 2)) {
				sterk *= 1.0 - smoothstep(0.0, 5.0, -voor);
			}
			h += w * sterk * patroon(vec2(x, abs(r.x * q.y - r.y * q.x)), b.x);
			som += w;
		}
		h /= max(som, 1e-4);
	}
	COLOR = vec4(h, 0.0, 0.0, 1.0);
}
