shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never;

// "Whaly" met het golfje eronder, zoals achter op de romp: een zwarte sticker met schrammen erin.
uniform sampler2D u_letters : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 u_kleur : source_color = vec3(0.035, 0.035, 0.05);

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 q = UV;
	// de letters lopen in een boogje omhoog
	float boog = 0.10 * sin((q.x - 0.15) * 4.2);
	vec2 l = vec2(q.x, (q.y + boog - 0.02) / 0.86);
	float a = l.x < 0.0 || l.x > 1.0 || l.y < 0.0 || l.y > 1.0 ? 0.0 : smoothstep(0.30, 0.62, texture(u_letters, l).r);
	float golf = 0.90 - 0.10 * sin((q.x - 0.15) * 4.2);
	float e = fwidth(q.y) + 0.002;
	float streep = (1.0 - smoothstep(0.018, 0.018 + e, abs(q.y - golf))) * step(0.06, q.x) * step(q.x, 0.97) * step(0.24, fract(q.x * 13.0));
	a = max(a, streep);
	a *= 1.0 - 0.8 * step(0.86, h21(floor(vec2(q.x * 26.0 + q.y * 3.0, q.y * 60.0))));
	if (a < 0.02) {
		discard;
	}
	ALBEDO = u_kleur;
	ROUGHNESS = 0.42;
	ALPHA = a;
}
