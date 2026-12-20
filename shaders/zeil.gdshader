shader_type spatial;
render_mode cull_back;

// Dacron zeil (grootzeil en fok). Gedeeld materiaal: res://materials/zeil.tres; per zeil zet de
// bouwer u_albedo (kleur, banen, tape, ogen, lelie, nummer) en u_dikte (1 = enkel doek, lager =
// dubbele lagen: naden, zomen, latzakken, hoekversterkingen, tape; 0 = rvs oog).
uniform sampler2D u_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D u_dikte : hint_default_white, filter_linear_mipmap;
// Weefstructuur: OpenGL normal map (Fabric019 NormalGL / rough_linen nor_gl) en optionele roughness map
uniform sampler2D u_weving : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_ruw : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec2 u_weving_schaal = vec2(90.0, 90.0);   // herhalingen per UV (UV 1 = ~4,6 m)
uniform float u_weving_sterkte = 0.35;
uniform float u_ruwheid = 0.62;
uniform float u_rim = 0.22;
uniform float u_rim_tint = 0.5;
// Zon door het doek (BACKLIGHT werkt alleen op directe lichten, zoals de zon)
uniform vec3 u_doorlicht : source_color = vec3(1.0, 0.957, 0.863);
uniform float u_doorlicht_sterkte = 0.45;
uniform float u_naad_relief = 0.5;
uniform float u_heatmap_blend = 0.0;

void fragment() {
	vec3 tex = texture(u_albedo, UV).rgb;
	float d = texture(u_dikte, UV).r;
	// Reliëf van naden en tape uit de dikte (dubbel doek staat iets op), plus de weving
	vec2 e = vec2(1.0 / 1024.0, 0.0);
	float ddx = texture(u_dikte, UV + e.xy).r - texture(u_dikte, UV - e.xy).r;
	float ddy = texture(u_dikte, UV + e.yx).r - texture(u_dikte, UV - e.yx).r;
	vec2 wuv = UV * u_weving_schaal;
	vec3 w = texture(u_weving, wuv).rgb * 2.0 - 1.0;
	// weving uitfaden als hij kleiner wordt dan een paar pixels (anders moiré op afstand)
	float wfade = 1.0 - smoothstep(0.08, 0.35, length(fwidth(wuv)));
	vec3 n = normalize(vec3(w.xy * u_weving_sterkte * wfade + vec2(ddx, ddy) * u_naad_relief, 1.0));
	NORMAL_MAP = n * 0.5 + 0.5;

	vec3 base = mix(tex, mix(tex * 0.28, COLOR.rgb, 0.86), u_heatmap_blend);
	ALBEDO = base;
	ROUGHNESS = clamp(u_ruwheid * texture(u_ruw, UV * u_weving_schaal).r, 0.05, 1.0);
	METALLIC = 0.0;
	RIM = u_rim;
	RIM_TINT = u_rim_tint;

	// Doorlicht: het licht neemt de kleur van het doek aan; dubbele lagen (naden, tape, latzakken,
	// versterkingen) houden veel meer tegen, dus die tekenen donker af tegen de zon.
	float hel = max(max(base.r, base.g), max(base.b, 0.05));
	float door = d * d;
	BACKLIGHT = u_doorlicht * u_doorlicht_sterkte * (base / hel) * door * (1.0 - u_heatmap_blend);
	EMISSION = COLOR.rgb * (0.22 * u_heatmap_blend);
}
