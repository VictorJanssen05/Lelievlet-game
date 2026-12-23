shader_type canvas_item;
render_mode blend_mul, unshaded;
// Tekent het schroefwater van alle boten van bovenaf (scripts/render/schroefwater.gd). Elke boot heeft een lint van
// waterpakketjes: plek en tijd waarop de schroef ze wegsloeg. Hier rekenen we uit waar ze nu zijn en hoe breed.
// De kaart begint wit en elk lint vermenigvuldigt: r = 1 - wit schuim, g = 1 - glad gewoeld water, b = 1 - kolken.
uniform sampler2D u_spoor : filter_nearest, repeat_disable;   // per boot 2 rijen: (x, z, tijd, wit) en (straal x, straal z, meters, glad)
uniform vec4 u_boot[8];                      // schroefmaat, halve breedte bij de schroef, bubbeltijd, s tot het bovenkomt
uniform float u_romp[8];                     // halve breedte van de boot: achteruit komt het schuim langs beide kanten naar voren
uniform vec4 u_dom = vec4(0.0, 0.0, 1.0, 1.0); // hoek x, hoek z, grootte (m), beeldpunten
uniform float u_nu = 0.0;
uniform float u_duur = 15.0;

varying flat int v_boot;
varying vec4 v_a;     // dwars (-1..1), meters, leeftijd, halve breedte
varying vec2 v_kracht;

const int N = 128;

// Een straal in stilstaand water remt af door het water dat hij meesleurt: v = v0 x0 / x, dus x groeit met de wortel van t.
float gereisd(float v0, float d, float t) {
	float x0 = 6.2 * d;
	return sqrt(2.0 * x0 * v0 * t + x0 * x0) - x0;
}

vec2 plek(int i, int boot) {
	i = clamp(i, 0, N - 1);
	vec4 p = texelFetch(u_spoor, ivec2(i, boot * 2), 0);
	vec2 j = texelFetch(u_spoor, ivec2(i, boot * 2 + 1), 0).xy;
	float v0 = length(j);
	if (v0 < 0.01) {
		return p.xy;
	}
	return p.xy + j / v0 * gereisd(v0, u_boot[boot].x, clamp(u_nu - p.z, 0.0, u_duur));
}

void vertex() {
	v_boot = int(VERTEX.x + 0.5);
	vec4 maat = u_boot[v_boot];
	int i = min(int(UV.x), N - 2);
	float f = UV.x - float(i);
	vec2 p0 = plek(i - 1, v_boot);
	vec2 p1 = plek(i, v_boot);
	vec2 p2 = plek(i + 1, v_boot);
	vec2 p3 = plek(i + 2, v_boot);
	// vloeiende kromme door de pakketjes (Catmull-Rom): ook in een krappe bocht geen knikken
	vec2 p = 0.5 * (2.0 * p1 + (p2 - p0) * f + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f * f + (3.0 * p1 - p0 - 3.0 * p2 + p3) * f * f * f);
	vec2 r = 0.5 * ((p2 - p0) + 2.0 * (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f + 3.0 * (3.0 * p1 - p0 - 3.0 * p2 + p3) * f * f);
	vec4 a1 = texelFetch(u_spoor, ivec2(i, v_boot * 2), 0);
	vec4 a2 = texelFetch(u_spoor, ivec2(i + 1, v_boot * 2), 0);
	vec4 b1 = texelFetch(u_spoor, ivec2(i, v_boot * 2 + 1), 0);
	vec4 b2 = texelFetch(u_spoor, ivec2(i + 1, v_boot * 2 + 1), 0);
	vec4 b = mix(b1, b2, f);
	float oud = clamp(u_nu - mix(a1.z, a2.z, f), 0.0, u_duur);
	float v0 = length(b.xy);
	float weg = gereisd(v0, maat.x, oud);
	// glad boven de 2: weggeslagen terwijl de schroef achteruit draaide
	float terug = mix(step(1.5, b1.w), step(1.5, b2.w), f);
	float sterk = mix(b1.w - 2.0 * step(1.5, b1.w), b2.w - 2.0 * step(1.5, b2.w), f);
	float half_b = maat.y + 0.12 * weg + 0.23 * sqrt(oud) + terug * u_romp[v_boot] * smoothstep(0.0, 0.5, oud);
	if (length(r) < 1e-4) {
		r = v0 > 0.01 ? b.xy : vec2(1.0, 0.0);
	}
	r = normalize(r);
	v_a = vec4(UV.y, b.z, oud, half_b);
	v_kracht = vec2(mix(a1.w, a2.w, f), sterk);
	if (a2.z < -1e5 || a1.z < -1e5) {     // nog leeg vakje
		half_b = 0.0;
		v_kracht = vec2(0.0);
	}
	p += vec2(-r.y, r.x) * UV.y * half_b * 1.25;
	VERTEX = (p - u_dom.xy) / u_dom.z * u_dom.w;
}

float hsh(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float ruis(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hsh(i), hsh(i + vec2(1.0, 0.0)), u.x), mix(hsh(i + vec2(0.0, 1.0)), hsh(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	float oud = v_a.z;
	vec4 maat = u_boot[v_boot];
	// meters langs en dwars op het lint: het patroon hoort bij het water en stroomt dus mee
	vec2 q = vec2(v_a.y, v_a.x * v_a.w) + float(v_boot) * 37.0;
	vec2 wervel = vec2(ruis(q * 1.1 + vec2(0.0, oud * 0.35)), ruis(q * 1.1 + vec2(19.0, -oud * 0.35))) - 0.5;
	float grof = ruis(q * 1.5 + wervel * 1.8);
	float wolk = 0.62 * grof + 0.38 * ruis(q * 3.4 - wervel * 2.6 + oud * 0.5);
	float c = abs(v_a.x) * 1.25 + (wervel.x * 0.75 + (wolk - 0.5) * 0.5) * smoothstep(0.0, 1.2, oud);   // rafelige wervelrand
	float vorm = 1.0 - smoothstep(0.35, 1.0, c);
	// in oud schroefwater drijft het schuim naar de randen en blijft het midden glad
	float rand = smoothstep(0.25, 0.65, c) * (1.0 - smoothstep(0.7, 1.05, c));
	float verdeling = mix(vorm, 0.35 * vorm + 0.8 * rand, smoothstep(1.0, 0.8 * maat.z, oud) * 0.75);
	float boven = smoothstep(0.0, max(maat.w, 0.02), oud);
	float einde = 1.0 - smoothstep(0.7 * u_duur, u_duur, oud);
	float wit = v_kracht.x * boven * exp(-oud / maat.z) * verdeling * (0.34 + 0.95 * wolk);
	float zacht = 1.0 - smoothstep(0.3, 1.2, abs(v_a.x) * 1.25);
	float glad = v_kracht.y * exp(-oud * 0.13) * zacht;
	float kolk = v_kracht.y * boven * exp(-oud * 0.55) * vorm * wolk * 1.6;
	COLOR = vec4(1.0 - clamp(vec3(wit, glad, kolk) * einde, 0.0, 1.0), 1.0);
}
