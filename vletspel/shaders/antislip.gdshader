shader_type spatial;
render_mode cull_back;

// Antislipverf: matte dekverf met zandkorrels erin. Langs de rand van het dek blijft een strook gladde, glanzende verf.
uniform vec3 u_kleur : source_color = vec3(0.90, 0.87, 0.75);
uniform sampler2D u_korrel : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_vlek : filter_linear_mipmap, repeat_enable;
uniform sampler2D u_rand : hint_default_white, filter_linear, repeat_disable;      // afstand tot de rand, 1 = 255 mm
uniform vec4 u_vak = vec4(0.0, 0.0, 1.0, 1.0);      // x0, z0, lengte, breedte van u_rand in de boot (m)
uniform float u_strook = 0.045;      // m, breedte van de gladde strook
varying vec3 v_p;

void vertex() {
	v_p = VERTEX;
}

void fragment() {
	float d = texture(u_rand, (v_p.xz - u_vak.xy) / u_vak.zw).r * 0.255;
	float e = max(fwidth(d), 0.0015);
	float ruw = smoothstep(u_strook - e, u_strook + e, d);
	// twee lagen door elkaar gedraaid, zodat je geen tegels ziet
	vec2 a = texture(u_korrel, v_p.xz * 3.1).rg * 2.0 - 1.0;
	vec2 b = texture(u_korrel, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * v_p.xz * 1.9).rg * 2.0 - 1.0;
	vec2 k = (a + b * 0.8) * ruw;
	vec3 helling = (VIEW_MATRIX * MODEL_MATRIX * vec4(k.x, 0.0, k.y, 0.0)).xyz;
	NORMAL = normalize(NORMAL + helling * 0.55);
	float vlek = texture(u_vlek, v_p.xz * 0.31).r - 0.5;
	// tussen de korrels blijft wat vuil zitten: iets donkerder dan de gladde verf ernaast
	float dal = clamp(dot(k, k) * 0.9, 0.0, 1.0);
	ALBEDO = u_kleur * mix(1.0, 0.80 - 0.16 * dal + 0.14 * vlek, ruw);
	ROUGHNESS = mix(0.35, 0.86, ruw);
	SPECULAR = mix(0.5, 0.30, ruw);
	CLEARCOAT = 0.8 * (1.0 - ruw);
	CLEARCOAT_ROUGHNESS = 0.1;
}
