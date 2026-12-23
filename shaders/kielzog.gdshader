// Hoogtekaart van de golven achter de boten rond de camera: per vakje het dichtstbijzijnde stuk baan van elke boot, en daar
// het patroon bij de vaart van toen. Dezelfde som als Kielzog.hoogte (scripts/physics/kielzog.gd).
shader_type canvas_item;
render_mode unshaded, blend_disabled;

const int BOTEN = 4;
const int PUNTEN = 100;
uniform sampler2DArray u_tabel : filter_linear, repeat_disable;
uniform vec3 u_rooster;    // eerste x (m), vakje (m), log(stap in vaart)
uniform vec4 u_dom;        // hoek x, z, maat (m)
uniform vec4 u_a[400];     // plek, vaarrichting
uniform vec4 u_b[400];     // vaart, leeftijd (s), sterkte, 0
uniform vec4 u_boot[4];    // aantal punten, eerste laag, aantal lagen, vaart van de eerste laag
uniform vec4 u_rond[4];    // cirkel om het hele kielzog

float laag(float i, vec2 p, float verhouding) {
	vec2 q = p * verhouding * verhouding;
	vec2 n = vec2(textureSize(u_tabel, 0).xy);
	vec2 c = vec2((q.x - u_rooster.x) / u_rooster.y, q.y / u_rooster.y);
	if (c.x < 0.0 || c.x > n.x - 1.0 || c.y > n.y - 1.0) {
		return 0.0;
	}
	return textureLod(u_tabel, vec3((c + 0.5) / n, i), 0.0).r;
}

float patroon(vec2 p, float v, vec4 boot) {
	float rand = smoothstep(-49.0, -38.0, p.x) * (1.0 - smoothstep(14.0, 19.5, p.y)) * smoothstep(0.65 * boot.w, 1.1 * boot.w, v);
	if (rand <= 0.0) {
		return 0.0;
	}
	float l = clamp(log(v / boot.w) / u_rooster.z, 0.0, boot.z - 1.001);
	float i = floor(l);
	return rand * mix(laag(boot.y + i, p, boot.w * exp(u_rooster.z * i) / v), laag(boot.y + i + 1.0, p, boot.w * exp(u_rooster.z * (i + 1.0)) / v), l - i);
}

void fragment() {
	vec2 p = u_dom.xy + UV * u_dom.z;
	float eta = 0.0;
	for (int s = 0; s < BOTEN; s++) {
		int begin = s * PUNTEN;
		int eind = begin + int(u_boot[s].x) - 1;
		if (eind <= begin || distance(p, u_rond[s].xy) > u_rond[s].z) {
			continue;
		}
		float dicht = 1e12;
		for (int i = begin; i < eind; i++) {
			vec2 q = p - u_a[i].xy;
			vec2 ab = u_a[i + 1].xy - u_a[i].xy;
			vec2 d = q - ab * clamp(dot(q, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
			dicht = min(dicht, dot(d, d));
		}
		dicht = sqrt(dicht);
		if (dicht > 19.5) {
			continue;
		}
		float grens = (dicht + 1.15) * (dicht + 1.15);
		float h = 0.0;
		float som = 1e-6;
		for (int i = begin; i < eind; i++) {
			vec2 q = p - u_a[i].xy;
			vec2 ab = u_a[i + 1].xy - u_a[i].xy;
			float f = clamp(dot(q, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
			vec2 d = q - ab * f;
			if (dot(d, d) > grens) {
				continue;
			}
			// naar lengte: een nieuw stuk begint bij nul en groeit, anders verspringt het patroon bij elk nieuw punt
			float w = exp(-4.0 * (length(d) - dicht)) * (length(ab) + 1e-4);
			vec2 r = normalize(mix(u_a[i].zw, u_a[i + 1].zw, f) + vec2(1e-6));
			vec4 b = mix(u_b[i], u_b[i + 1], f);
			h += w * b.z * patroon(vec2(dot(d, r) - b.x * b.y, abs(r.x * d.y - r.y * d.x)), b.x, u_boot[s]);
			som += w;
		}
		eta += h / som;
	}
	COLOR = vec4(eta, 0.0, 0.0, 1.0);
}
