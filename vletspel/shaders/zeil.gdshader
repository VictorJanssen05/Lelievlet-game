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
uniform float u_weving_sterkte = 0.46;
uniform float u_ruwheid = 0.62;
uniform float u_rim = 0.14;
uniform float u_rim_tint = 0.5;
// Zon door het doek (BACKLIGHT werkt alleen op directe lichten, zoals de zon)
uniform vec3 u_doorlicht : source_color = vec3(1.0, 0.957, 0.863);
uniform float u_doorlicht_sterkte = 0.29;
uniform float u_naad_relief = 0.36;
uniform float u_heatmap_blend = 0.0;

void fragment() {
	vec3 tex = texture(u_albedo, UV).rgb;
	float d = texture(u_dikte, UV).r;
	// Reliëf van naden en tape uit de dikte (dubbel doek staat iets op), plus de weving
	vec2 e = vec2(1.0 / float(textureSize(u_dikte, 0).x), 0.0);
	float ddx = texture(u_dikte, UV + e.xy).r - texture(u_dikte, UV - e.xy).r;
	float ddy = texture(u_dikte, UV + e.yx).r - texture(u_dikte, UV - e.yx).r;
	vec2 wuv = UV * u_weving_schaal;
	vec3 w = texture(u_weving, wuv).rgb * 2.0 - 1.0;
	// weving uitfaden als hij kleiner wordt dan een paar pixels (anders moiré op afstand)
	float wfade = 1.0 - smoothstep(0.08, 0.35, length(fwidth(wuv)));
	// Small bias folds near stitched panels, in cloth space so the highlights
	// travel with the sail. Do not displace vertices or the pressure overlay.
	vec2 phase = UV * vec2(186.0, 254.0) + 4.0 * sin(UV.yx * vec2(17.0, 12.0));
	vec2 visible_fold = 1.0 - smoothstep(vec2(0.55), vec2(2.8), fwidth(phase));
	vec2 wrinkle = sin(phase) * visible_fold * (0.024 + 0.075 * (1.0 - d)) * smoothstep(0.05, 0.34, d);
	// FSI cloth meshes have no fixed tangent frame. Derive warp and weft
	// from the *deformed* triangle, including mirrored UVs on the back.
	vec3 dp1 = dFdx(VERTEX), dp2 = dFdy(VERTEX);
	vec2 uv1 = dFdx(UV), uv2 = dFdy(UV);
	vec3 a = cross(dp2, NORMAL), b = cross(NORMAL, dp1);
	vec3 warp = a * uv1.x + b * uv2.x;
	vec3 weft = a * uv1.y + b * uv2.y;
	float inv = inversesqrt(max(max(dot(warp, warp), dot(weft, weft)), 1e-20));
	// Warp tension and small puckers where overlapping panels are sewn.
	float seam = clamp(length(vec2(ddx, ddy)), 0.0, 1.0);
	vec2 pull = UV * vec2(472.0, 351.0) + 2.2 * sin(UV.yx * 41.0);
	vec2 supported = 1.0 - smoothstep(vec2(0.7), vec2(2.7), fwidth(pull));
	vec2 stitch = sin(pull) * supported * (0.014 + 0.068 * seam);
	vec2 slope = stitch + wrinkle + w.xy * u_weving_sterkte * wfade + vec2(ddx, ddy) * u_naad_relief;
	NORMAL = normalize(NORMAL + (warp * slope.x + weft * slope.y) * inv * (1.0 - u_heatmap_blend));

	vec3 base = mix(tex, mix(tex * 0.28, COLOR.rgb, 0.86), u_heatmap_blend);
	float eye = 1.0 - smoothstep(0.01, 0.18, d);
	ALBEDO = base * (1.0 - 0.055 * (1.0 - d) * (1.0 - u_heatmap_blend));
	float cloth = u_ruwheid * texture(u_ruw, wuv).r + wfade * (0.11 * abs(w.x) - 0.07 * abs(w.y));
	ROUGHNESS = clamp(cloth + 0.09 * (1.0 - d) + 0.04 * (1.0 - wfade), 0.32, 0.92);
	SPECULAR = 0.32;
	METALLIC = eye * (1.0 - u_heatmap_blend);
	ROUGHNESS = mix(ROUGHNESS, 0.28, METALLIC);
	RIM = u_rim * d;
	RIM_TINT = u_rim_tint;

	// Doorlicht: het licht neemt de kleur van het doek aan; dubbele lagen (naden, tape, latzakken,
	// versterkingen) houden veel meer tegen, dus die tekenen donker af tegen de zon.
	float hel = max(max(base.r, base.g), max(base.b, 0.05));
	float door = d * d * mix(0.48, 1.0, d);
	BACKLIGHT = u_doorlicht * u_doorlicht_sterkte * (base / hel) * door * (1.0 - u_heatmap_blend);
	EMISSION = COLOR.rgb * (0.22 * u_heatmap_blend);
}
