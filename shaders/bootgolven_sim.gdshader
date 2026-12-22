// Boat waves: linear water-wave field of moving pressure sources (Havelock / Cauchy-Poisson).
// Every texel sums, over the recent presses of all hull sources of all boats, -V dt * T(r, age), with T
// the tabulated impulse response from tools/build_wave_green.py. See scripts/render/boat_waves.gd.
// One texel per point of a square around the player (drawn water only; hulls feel scripts/physics/golf_sporen.gd).
shader_type canvas_item;
render_mode unshaded, blend_disabled;

const int SLOTS = 4;
const int SOURCES = 7;

uniform sampler2D u_green : filter_linear, repeat_disable;   // [tau][r]
uniform sampler2D u_track : filter_nearest, repeat_disable;  // x, z, press time, V*dt
uniform int u_per_slot = 700;                                // presses per slot (SOURCES * keep)
uniform float u_time = 0.0;
uniform vec4 u_dom = vec4(0.0, 0.0, 1.0, 0.0);               // origin x, origin z, size (m)
uniform vec4 u_tab = vec4(60.0, 20.0, 384.0, 256.0);         // r_max, tau_max, nr, nt
uniform float u_a = 0.45;                                    // source footprint radius A (m)
uniform float u_fade = 5.0;                                  // s, old presses are let go slowly
uniform float u_cmax = 4.43;                                 // m/s, fastest wave sqrt(g H)
uniform vec4 u_now[28];                                      // current sources per slot: x, z, V (m3)
uniform vec4 u_draw = vec4(1.0, 0.0, 0.0, 0.0);              // which slots take part
uniform vec4 u_kuil = vec4(0.0);                            // deepest trough a boat can make (m), 0 = no limit

void fragment() {
	vec2 p = u_dom.xy + UV * u_dom.z;
	float eta = 0.0;
	vec2 sc = (u_tab.zw - 1.0) / u_tab.zw;
	vec2 of = 0.5 / u_tab.zw;
	float k4 = 4.0 * u_a * u_a;
	for (int s = 0; s < SLOTS; s++) {
		if (u_draw[s] < 0.5) {
			continue;
		}
		float eta0 = eta;
		for (int i = s * u_per_slot; i < (s + 1) * u_per_slot; i++) {
			vec4 e = texelFetch(u_track, ivec2(i, 0), 0);
			float age = u_time - e.z;
			if (e.w <= 0.0 || age <= 0.0 || age >= u_tab.y) {
				continue;
			}
			float w = 1.0 - smoothstep(u_tab.y - u_fade, u_tab.y, age);
			float r = distance(p, e.xy);
			if (r >= u_tab.x || r > u_cmax * age + 6.0) {
				continue;
			}
			vec2 tuv = vec2(r / u_tab.x, age / u_tab.y) * sc + of;
			eta -= e.w * w * texture(u_green, tuv).r;
		}
		// A hull's press where it lies now, held forever, sinks the water by V G(r) with G the
		// source's Gaussian footprint. That part is the hull itself (it hides it), so leave it out:
		// only the waves remain.
		for (int j = s * SOURCES; j < (s + 1) * SOURCES; j++) {
			vec2 d = p - u_now[j].xy;
			eta += u_now[j].z * exp(-dot(d, d) / k4) / (3.14159265 * k4);
		}
		// Linear theory has no limit: a heavy hull would dig a hole deeper than its draught. The water
		// falls no further than the speed along the hull allows (Bernoulli).
		float own = eta - eta0;
		if (u_kuil[s] > 0.0 && own < 0.0) {
			eta = eta0 - u_kuil[s] * tanh(-own / u_kuil[s]);
		}
	}
	COLOR = vec4(eta, 0.0, 0.0, 1.0);
}
