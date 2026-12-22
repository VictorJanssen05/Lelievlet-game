// Boat waves: linear water-wave field of moving pressure sources (Havelock / Cauchy-Poisson).
// Every texel sums, over the recent presses of all hull sources of all boats, -V dt * T(r, age), with T
// the tabulated impulse response from tools/build_wave_green.py. See scripts/render/boat_waves.gd.
// Field mode: one texel per point of a square around the player (drawn water).
// Points mode: texel i is the height at u_pts[i], where the player's hydrostatics samples the water.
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
uniform bool u_points_mode = false;
uniform vec2 u_pts[16];
uniform vec2 u_own_vel = vec2(0.0);                         // player velocity (m/s), points mode
uniform vec3 u_own_pose = vec3(0.0);                        // player hull x, z, heading now
uniform int u_keep = 100;                                    // presses per source

void fragment() {
	vec2 p;
	if (u_points_mode) {
		p = u_pts[clamp(int(FRAGCOORD.x), 0, 15)];
	} else {
		p = u_dom.xy + UV * u_dom.z;
	}
	float eta = 0.0;
	vec2 sc = (u_tab.zw - 1.0) / u_tab.zw;
	vec2 of = 0.5 / u_tab.zw;
	float k4 = 4.0 * u_a * u_a;
	for (int s = 0; s < SLOTS; s++) {
		if (u_draw[s] < 0.5) {
			continue;
		}
		// The player's hull feels only the UNSTEADY part of its own waves: its real presses minus the
		// presses it would have left sailing straight at its present velocity with its present
		// sources (the steady wave system, whose force is the wave resistance in the physics already).
		bool own_cut = u_points_mode && s == 0;
		float eta0 = eta;
		for (int i = s * u_per_slot; i < (s + 1) * u_per_slot; i++) {
			vec4 e = texelFetch(u_track, ivec2(i, 0), 0);
			float age = u_time - e.z;
			if (e.w <= 0.0 || age <= 0.0 || age >= u_tab.y) {
				continue;
			}
			float w = 1.0 - smoothstep(u_tab.y - u_fade, u_tab.y, age);
			if (own_cut) {
				// The same press carried along a straight course: same place on the hull, turned with the
				// heading since, at the present velocity.
				vec4 pt = texelFetch(u_track, ivec2(i % u_keep, 1), 0);
				float da = u_own_pose.z - pt.z;
				vec2 rel = e.xy - pt.xy;
				rel = vec2(rel.x * cos(da) - rel.y * sin(da), rel.x * sin(da) + rel.y * cos(da));
				float rs = distance(p, u_own_pose.xy + rel - u_own_vel * age);
				if (rs < u_tab.x && rs <= u_cmax * age + 6.0) {
					vec2 suv = vec2(rs / u_tab.x, age / u_tab.y) * sc + of;
					eta += e.w * w * texture(u_green, suv).r;
				}
			}
			float r = distance(p, e.xy);
			if (r >= u_tab.x || r > u_cmax * age + 6.0) {
				continue;
			}
			vec2 tuv = vec2(r / u_tab.x, age / u_tab.y) * sc + of;
			eta -= e.w * w * texture(u_green, tuv).r;
		}
		// A hull's press where it lies now, held forever, sinks the water by V G(r) with G the
		// source's Gaussian footprint. That part is the hull itself (it hides it), so leave it out:
		// only the waves remain. Not for the player's own hull in points mode (it cancels there).
		if (!own_cut) {
			for (int j = s * SOURCES; j < (s + 1) * SOURCES; j++) {
				vec2 d = p - u_now[j].xy;
				eta += u_now[j].z * exp(-dot(d, d) / k4) / (3.14159265 * k4);
			}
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
