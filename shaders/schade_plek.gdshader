shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never;

// Eén beschadigde plek op de vlet of op houtwerk, als dun vel eroverheen (scripts/gameplay/boot_schade.gd).
// u_a = schade, fijn, vuil, sop; u_b = nat, verf, vorm.
#include "res://shaders/schade_lak.gdshaderinc"
uniform sampler2D u_a : filter_linear, repeat_disable;
uniform sampler2D u_b : filter_linear, repeat_disable;
uniform vec3 u_grond = vec3(0.55, 0.56, 0.55);
uniform float u_gronden = 0.0;    // 1 = de kwast zet nu grondverf, geen lak
uniform vec3 u_kleur : source_color = vec3(0.36, 0.045, 0.075);
uniform float u_droog = 0.0;      // 0 = net gespoeld, 1 = droog
uniform float u_zaad = 0.0;
uniform float u_wijs = 0.0;       // 0..1, oplichten van de rand als je ernaar kijkt
uniform float u_gaaf = 0.0;       // 1 = opgedroogde verf, niet meer van de romp te onderscheiden
uniform float u_hout = 0.0;       // 1 = gelakt hout (nerf langs UV.x), 0 = geverfd staal
uniform float u_maat = 0.4;       // m, zijde van de plek

uniform float u_hitte = 0.0;      // 0..1, het staal gloeit van de gasbrander
uniform float u_ernst = 0.5;      // zie schade_lak.gdshaderinc

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + u_zaad) * 43758.5453); }
float ruis(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float bellen(vec2 p) {            // schuim: ronde belletjes
	vec2 i = floor(p), f = fract(p);
	float d = 1.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = vec2(hash(i + g), hash(i + g + 17.0));
		d = min(d, length(g + o - f));
	}
	return d;
}

void fragment() {
	vec4 a = texture(u_a, UV);
	vec3 b = texture(u_b, UV).rgb;
	vec2 m = UV * u_maat;                       // meters
	float rand = smoothstep(0.04, 0.30, b.z);
	float korrel = ruis(m * 900.0);
	float grof = ruis(m * vec2(60.0, 130.0));

	float ruw_k, metaal, dekt_k;
	vec3 kapot = lak_kapot(m, b.z, u_ernst, u_kleur, u_zaad, ruw_k, metaal, dekt_k);

	// geschuurd: doffe verf aan de rand, grondverf in het midden; krassen verdwijnen met fijner papier
	vec3 dof = mix(u_kleur * 0.80 + vec3(0.075), vec3(0.42, 0.42, 0.41), smoothstep(0.45, 0.95, b.z + 0.10 * (grof - 0.5)));
	float ruw = (1.0 - a.g);
	float kras = (ruis(m * vec2(70.0, mix(1300.0, 420.0, ruw))) - 0.5) * ruw;
	dof *= 1.0 + 0.9 * kras;
	// hout: vergrijsd onder de bladderende lak, licht als het kaal is; te grof papier geeft krassen dwars op de nerf
	float nerf = 0.65 * ruis(m * vec2(7.0, 260.0)) + 0.35 * ruis(m * vec2(22.0, 700.0));
	if (u_hout > 0.5) {
		float bladder = smoothstep(0.30, 0.42, b.z + 0.45 * (grof - 0.5));
		vec3 grijs = mix(vec3(0.33, 0.29, 0.24), vec3(0.13, 0.11, 0.09), smoothstep(0.35, 0.75, nerf));
		kapot = mix(mix(u_kleur * 0.55, vec3(0.62, 0.50, 0.34), 0.35), grijs, bladder);
		dof = mix(u_kleur * 0.85 + vec3(0.06), mix(u_kleur, vec3(0.80, 0.63, 0.41), 0.72), smoothstep(0.10, 0.45, b.z)) * mix(1.10, 0.78, nerf);
		vec2 s1 = vec2(m.x * 0.80 + m.y * 0.60, m.y * 0.80 - m.x * 0.60);
		vec2 s2 = vec2(m.x * 0.62 - m.y * 0.78, m.y * 0.62 + m.x * 0.78);
		float lijnen = max(smoothstep(0.66, 0.78, ruis(s1 * vec2(24.0, 520.0))), smoothstep(0.68, 0.80, ruis(s2 * vec2(30.0, 480.0) + 9.0)));
		dof = mix(dof, vec3(0.16, 0.09, 0.04), lijnen * smoothstep(0.28, 0.55, ruw) * 0.85);
	}
	vec3 c = mix(dof, kapot, smoothstep(0.05, 0.55, a.r));

	// schuurstof, schuim en water
	vec3 stof = mix(u_kleur, vec3(0.86, 0.80, 0.76), 0.72 - 0.2 * u_hout);
	c = mix(c, stof, a.b * (1.0 - a.r) * (0.30 + 0.34 * korrel));
	float bel = bellen(m * 150.0);
	float schuim = a.a * smoothstep(0.62, 0.30, bel + 0.30 * (1.0 - a.a) + 0.25 * grof);
	float nat = b.x * smoothstep(0.0, 0.25, 1.0 - u_droog * 1.25 + 0.30 * (ruis(m * 26.0) - 0.35));
	nat = max(nat, a.a * 0.8);
	c *= 1.0 - 0.42 * nat;
	c = mix(c, vec3(0.90, 0.95, 0.95), schuim * 0.85);

	// nieuwe verf: eerst banen van de kwast, dan dicht en nat glanzend
	float baan = ruis(m * vec2(14.0, 330.0));
	float dekt = smoothstep(0.10, 0.75, b.y + 0.35 * (baan - 0.5));
	c = mix(c, mix(u_kleur * mix(1.0, mix(1.12, 0.82, nerf), u_hout), u_grond, u_gronden), dekt);

	float r = mix(0.86, ruw_k, a.r);
	r = mix(r, 0.10, nat * (1.0 - schuim));
	r = mix(r, mix(0.12, 0.34, u_gaaf), dekt);
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = 0.5;
	METALLIC = metaal * smoothstep(0.05, 0.55, a.r) * (1.0 - dekt);
	CLEARCOAT = max(dekt * 0.7, nat * 0.5);
	CLEARCOAT_ROUGHNESS = 0.10;
	float lijn = smoothstep(0.02, 0.08, b.z) * (1.0 - smoothstep(0.10, 0.22, b.z));
	float gloei = smoothstep(0.25, 1.0, u_hitte) * smoothstep(0.35, 0.95, b.z + 0.25 * (grof - 0.5));
	EMISSION = vec3(1.0, 0.85, 0.45) * lijn * u_wijs * 0.8 + mix(vec3(0.55, 0.02, 0.0), vec3(0.95, 0.17, 0.015), gloei) * gloei * 0.75;
	ALPHA = max(mix(rand, dekt_k, a.r), lijn * u_wijs * 0.7) * (1.0 - u_gaaf);
}
