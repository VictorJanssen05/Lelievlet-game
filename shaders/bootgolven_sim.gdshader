// Boat waves: linear water-wave field of moving pressure sources (Havelock / Cauchy-Poisson).
// Every texel sums, over all recent emissions of all hull sources, -V dt * T(r, age), with T the
// tabulated impulse response from tools/build_wave_green.py. See scripts/render/boat_waves.gd.
shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D u_green : filter_linear, repeat_disable;   // [tau][r]
uniform sampler2D u_track : filter_nearest, repeat_disable;  // x, z, emit time, V*dt
uniform int u_n = 0;
uniform float u_time = 0.0;
uniform vec4 u_dom = vec4(0.0, 0.0, 1.0, 0.0);               // origin x, origin z, size (m)
uniform vec4 u_tab = vec4(60.0, 20.0, 384.0, 256.0);         // r_max, tau_max, nr, nt
uniform float u_a = 0.45;                                    // source footprint radius A (m)
uniform float u_fade = 5.0;                                  // s, old presses are let go slowly
uniform float u_cmax = 4.43;                                 // m/s, fastest wave sqrt(g H)
uniform vec4 u_now[8];                                       // current sources: x, z, V (m3)
uniform int u_n_now = 0;

void fragment() {
	vec2 p = u_dom.xy + UV * u_dom.z;
	float eta = 0.0;
	vec2 sc = (u_tab.zw - 1.0) / u_tab.zw;
	vec2 of = 0.5 / u_tab.zw;
	for (int i = 0; i < u_n; i++) {
		vec4 e = texelFetch(u_track, ivec2(i, 0), 0);
		float age = u_time - e.z;
		if (e.w <= 0.0 || age <= 0.0 || age >= u_tab.y) {
			continue;
		}
		float r = distance(p, e.xy);
		if (r >= u_tab.x || r > u_cmax * age + 6.0) {
			continue;
		}
		float w = 1.0 - smoothstep(u_tab.y - u_fade, u_tab.y, age);
		vec2 tuv = vec2(r / u_tab.x, age / u_tab.y) * sc + of;
		eta -= e.w * w * texture(u_green, tuv).r;
	}
	// The pressure of the hull where it lies now, held forever, would sink the water by V G(r) with
	// G the source's own Gaussian footprint. That part sits under the hull (the hull hides it) and
	// spills a little outside it because one source is round, so leave it out: only the waves remain.
	float k4 = 4.0 * u_a * u_a;
	for (int j = 0; j < u_n_now; j++) {
		vec2 d = p - u_now[j].xy;
		eta += u_now[j].z * exp(-dot(d, d) / k4) / (3.14159265 * k4);
	}
	COLOR = vec4(eta, 0.0, 0.0, 1.0);
}
