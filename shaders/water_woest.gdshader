shader_type spatial;
// Woeste golven (instelling "Soort golven" > Woest): grote rollende deining, schuimkoppen als kantwerk.
// Alleen in gebruik als je alleen vaart; "Echt" gebruikt shaders/water.gdshader, ongewijzigd.
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
varying vec3 sun_part;

uniform float u_time = 0.0;
uniform vec4 u_waves[8];
uniform vec3 u_waves2[8];
uniform vec3 u_inner = vec3(0.0, 0.0, 150.0);
uniform float u_outer = 0.0;
#include "res://shaders/route/route_water.gdshaderinc"
uniform sampler2D u_refl : source_color, filter_linear, repeat_disable;
uniform bool u_has_refl = false;
uniform vec3 u_sun = vec3(-0.47, 0.45, 0.76);
uniform vec3 u_sun_col = vec3(1.0, 0.9, 0.75);
uniform vec2 u_wind = vec2(0.707, -0.707);
uniform float u_wind_spd = 6.2;
uniform int u_detail = 2;   // Schuim en golfdetail: 0 Laag, 1 Normaal, 2 Hoog, 3 Ultra
uniform float u_woest = 0.0;   // 0 = echt, 0.5 = flink, 1 = woeste storm
uniform vec4 u_wake[20];
uniform vec4 u_boat = vec4(0.0);
uniform float u_boat_bob = 0.0;
// open rompen: geen meerwater binnenin een lelievlet
uniform sampler2D u_hull_w : filter_linear, repeat_disable;
uniform vec4 u_hull_box = vec4(-2.9, -0.36, 5.8, 1.08);
uniform bool u_hull_on = false;
uniform int u_hull_n = 0;
uniform vec4 u_hull_pos[32];
uniform vec4 u_hull_inv[96];
// the tug Thor has its own hull shape (u_hull_pos[i].w = 1; thor_builder.gd)
// the lelieschouw (w = 2)
uniform sampler2D u_schouw_w : filter_linear, repeat_disable;
uniform vec4 u_schouw_box = vec4(0.0, 0.0, 1.0, 1.0);
uniform sampler2D u_thor_w : filter_linear, repeat_disable;
uniform vec4 u_thor_box = vec4(0.0, 0.0, 1.0, 1.0);
// motorboot Baldur (w = 3)
uniform sampler2D u_baldur_w : filter_linear, repeat_disable;
uniform vec4 u_baldur_box = vec4(0.0, 0.0, 1.0, 1.0);

varying vec3 v_world;
varying vec2 v_rest;
varying vec3 v_normal;
varying float v_crest;
varying float v_sdf;
varying float v_boat_h;
varying vec2 v_amp;
varying float v_shore;

float hsh(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vns(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hsh(i);
	float b = hsh(i + vec2(1.0, 0.0));
	float c = hsh(i + vec2(0.0, 1.0));
	float d = hsh(i + vec2(1.0, 1.0));
	return a + (b - a) * u.x + (c - a) * u.y + (a - b - c + d) * u.x * u.y;
}

// value noise met analytische gradiënt (dn/dx, dn/dy) in één opzoekslag
vec3 vns_d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = hsh(i);
	float b = hsh(i + vec2(1.0, 0.0));
	float c = hsh(i + vec2(0.0, 1.0));
	float d = hsh(i + vec2(1.0, 1.0));
	float k1 = b - a;
	float k2 = c - a;
	float k3 = a - b - c + d;
	return vec3(a + k1 * u.x + k2 * u.y + k3 * u.x * u.y, du * vec2(k1 + k3 * u.y, k2 + k3 * u.x));
}

// gradiënt van een geroteerd en geschaald ruisoctaaf in windcoördinaten
vec2 oct_grad(vec2 wp2, vec2 schaal, float ca, float sa, vec2 verschuif) {
	vec2 r = vec2(ca * wp2.x - sa * wp2.y, sa * wp2.x + ca * wp2.y);
	vec2 g = vns_d(r * schaal + verschuif).yz;
	return vec2(ca * g.x + sa * g.y, -sa * g.x + ca * g.y);
}

// celruis (Voronoi): x = afstand tot de rand tussen twee cellen (F2 - F1); klein = op een schuimdraad
float cel_rand(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 h = vec2(hsh(i + o), hsh(i + o + vec2(17.3, 41.9)));
			vec2 d = o + 0.15 + h * 0.7 - f;
			float dd = dot(d, d);
			if (dd < f1) {
				f2 = f1;
				f1 = dd;
			} else if (dd < f2) {
				f2 = dd;
			}
		}
	}
	return sqrt(f2) - sqrt(f1);
}

#include "res://shaders/bootgolven.gdshaderinc"

// Boat waves from linear water-wave theory (scripts/render/boat_waves.gd), not a drawn shape.
float boat_h(vec2 p) {
	return bw_h(p) + bw_remote(p).x;
}

float gust(vec2 p) {
	vec2 q = (p - u_wind * u_wind_spd * 0.85 * u_time) / 120.0 + vec2(u_time * 0.004, -u_time * 0.003);
	vec2 wq = vec2(vns(q * 0.6 + vec2(3.1, 1.7)), vns(q * 0.6 + vec2(7.7, 4.2))) - 0.5;
	q += wq * 1.4;
	float v = 0.55 * vns(q) + 0.3 * vns(q * 2.07 + vec2(5.3, 2.9)) + 0.15 * vns(q * 4.3 + vec2(9.1, 6.4));
	float g = 1.0 + (v - 0.5) * 1.25 * min(1.0, u_wind_spd / 3.0);
	return clamp(g * v_amp.g, 0.3, 1.8);
}

vec2 wind_at(vec2 p) {
	vec2 q = (p - u_wind * u_wind_spd * 0.6 * u_time) / 420.0 + vec2(11.3, 5.1);
	float off = (vns(q) - 0.5) * 0.42;
	float a = atan(u_wind.y, u_wind.x) + off;
	return vec2(cos(a), sin(a));
}

#include "res://shaders/daglicht.gdshaderinc"

vec3 sample_fallback_sky(vec3 d) {
	return daylight(d, normalize(u_sun));
}


void vertex() {
	vec3 p0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 p = p0;
	vec3 cam_pos = CAMERA_POSITION_WORLD;
	float edge = max(abs(p0.x - u_inner.x), abs(p0.z - u_inner.y));
	float fade = u_outer > 0.5 ? 0.0 : 1.0 - smoothstep(0.62 * u_inner.z, 0.94 * u_inner.z, edge);
	float sdf = lees_sdf(p0.xz);
	vec2 amp = lees_amp(p0.xz).rg;
	float shore = clamp(-sdf / 14.0, 0.15, 1.0) * max(amp.r, 0.15);
	float dist = length(p0.xz - cam_pos.xz);

	vec3 disp = vec3(0.0);
	vec3 n = vec3(0.0, 1.0, 0.0);
	if (fade > 0.0) {
		for (int i = 0; i < 8; i++) {
			vec4 W = u_waves[i];
			float L = 6.2831853 / max(W.z, 0.01);
			float a = W.w * shore * fade * (1.0 - smoothstep(L * 10.0, L * 26.0, dist));
			float q = min(u_waves2[i].y, 1.0);
			float ph = W.z * (W.x * p0.x + W.y * p0.z) - u_waves2[i].x * u_time + u_waves2[i].z;
			float c = cos(ph);
			float s = sin(ph);
			disp += vec3(q * a * W.x * c, a * s, q * a * W.y * c);
		}
	}
	p += disp;
	float bh = 0.0;
	if (u_outer < 0.5) {
		bh = boat_h(p.xz);
		p.y += bh;
	}

	v_world = p;
	v_rest = p0.xz;
	v_normal = n;
	v_crest = max(bh, 0.0) * 1.6;
	v_sdf = sdf;
	v_boat_h = bh;
	v_amp = amp;
	v_shore = shore;

	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

void fragment() {
	// land: het polderland achter de dijk ligt lager dan de plas en hoort droog te blijven
	if (lees_sdf(v_world.xz) > 25.0 || ander_water(v_world.xz)) {
		discard;
	}
	if (u_outer > 0.5 && max(abs(v_world.x - u_inner.x), abs(v_world.z - u_inner.y)) < u_inner.z * 0.96) {
		discard;
	}
	if (u_hull_on) {
		for (int i = 0; i < u_hull_n; i++) {
			vec2 hd = v_world.xz - u_hull_pos[i].xz;
			bool baldur = u_hull_pos[i].w > 2.5;
			bool schouw = u_hull_pos[i].w > 1.5 && !baldur;
			bool thor = u_hull_pos[i].w > 0.5 && !schouw && !baldur;
			if (dot(hd, hd) > (thor ? 20.0 : 11.0)) {
				continue;
			}
			vec4 wp4 = vec4(v_world, 1.0);
			vec3 lp = vec3(dot(u_hull_inv[i * 3], wp4), dot(u_hull_inv[i * 3 + 1], wp4), dot(u_hull_inv[i * 3 + 2], wp4));
			vec4 hbox = baldur ? u_baldur_box : thor ? u_thor_box : (schouw ? u_schouw_box : u_hull_box);
			vec2 huv = (lp.xy - hbox.xy) / hbox.zw;
			if (huv.x > 0.0 && huv.x < 1.0 && huv.y > 0.0 && huv.y < 1.0 && abs(lp.z) < (baldur ? textureLod(u_baldur_w, huv, 0.0).r : thor ? textureLod(u_thor_w, huv, 0.0).r : (schouw ? textureLod(u_schouw_w, huv, 0.0).r : textureLod(u_hull_w, huv, 0.0).r) - 0.004)) {
				discard;
			}
		}
	}
	vec3 cam_pos = CAMERA_POSITION_WORLD;
	vec3 V = normalize(cam_pos - v_world);
	float dist = length(cam_pos - v_world);
	vec2 wp = v_world.xz;
	vec2 wave_p = u_outer < 0.5 ? v_rest : wp;

	// exacte Gerstner-normaal en golfhoogte op onverplaatste coördinaten
	// detailniveau: hoe ver de fijne golven, rimpels en schuimdraden reiken
	float det_ver = u_detail == 0 ? 70.0 : (u_detail == 1 ? 110.0 : (u_detail == 2 ? 160.0 : 220.0));
	float det_f = u_detail == 0 ? 0.45 : (u_detail == 1 ? 0.75 : (u_detail == 2 ? 1.0 : 1.5));
	vec3 remote_wave = bw_remote(v_world.xz);
	float arms = bw_arms(v_world.xz);
	vec2 bwg = bw_grad(v_world.xz) + remote_wave.yz;
	float ship_h = bw_h(v_world.xz) + remote_wave.x;
	vec2 wave_light = bw_optics(ship_h, bwg, dist);
	vec3 wave_n = vec3(-bwg.x, 0.0, -bwg.y);
	float crest_px = 0.0;
	float sum_ka = 0.0;
	float wave_y = 0.0;
	float sum_a = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 W = u_waves[i];
		float L = 6.2831853 / max(W.z, 0.01);
		float a = W.w * v_shore * (1.0 - smoothstep(L * det_ver * 0.25, L * det_ver, dist));
		float q = min(u_waves2[i].y, 1.0);
		float ph = W.z * (W.x * wave_p.x + W.y * wave_p.y) - u_waves2[i].x * u_time + u_waves2[i].z;
		float c = cos(ph);
		float s = sin(ph);
		wave_n -= vec3(W.x * W.z * a * c, q * W.z * a * s, W.y * W.z * a * c);
		crest_px += W.z * a * s;
		sum_ka += W.z * a;
		wave_y += a * s;
		sum_a += a;
	}
	float cr_s = crest_px / max(sum_ka, 1e-4);
	float cr_h = wave_y / max(sum_a, 1e-4);
	float cr = mix(cr_s, max(cr_s, cr_h * 1.15), u_woest);
	float crest_all = v_crest + crest_px;

	float g = gust(wp);
	float wind_f = clamp(u_wind_spd / 7.0, 0.15, 1.6);
	float storm_f = smoothstep(5.5, 11.2, u_wind_spd) * u_woest;

	vec2 wl = wind_at(wp);
	vec2 perp = vec2(-wl.y, wl.x);
	vec2 wp2 = vec2(dot(wp, wl), dot(wp, perp));

	// meerschalige, geroteerde chop en rimpels zonder herhalende strepen
	float streak = 0.78 + 0.44 * vns(vec2(wp2.x / 90.0 - u_time * 0.05, wp2.y / 7.0));
	float gust_rough = smoothstep(0.35, 1.05, g) * (0.65 + 0.85 * smoothstep(0.95, 1.35, g)) * streak;
	float detail = (1.0 - smoothstep(40.0, 620.0, dist)) * wind_f * gust_rough;
	float spd_adv = 0.25 + 0.14 * min(u_wind_spd, 12.0);
	vec2 cg = oct_grad(wp2, vec2(0.18, 0.09), 0.996, 0.087, vec2(-u_time * spd_adv * 0.45, 2.3)) * mix(0.05, 0.20, u_woest);
	cg += oct_grad(wp2, vec2(0.38, 0.21), 0.914, -0.407, vec2(-u_time * spd_adv * 0.62, -4.1)) * mix(0.07, 0.19, u_woest);
	if (u_detail >= 1 && dist < 180.0 * det_f) {
		float f1 = 1.0 - smoothstep(70.0 * det_f, 180.0 * det_f, dist);
		cg += oct_grad(wp2, vec2(0.92, 0.50), 0.839, 0.545, vec2(-u_time * spd_adv * 0.85, 7.7)) * (mix(0.08, 0.13, u_woest) * f1);
	}
	if (u_detail >= 2 && dist < 90.0 * det_f) {
		float f2 = 1.0 - smoothstep(30.0 * det_f, 90.0 * det_f, dist);
		cg += oct_grad(wp2, vec2(2.15, 1.30), 0.682, -0.731, vec2(-u_time * spd_adv * 1.15, -11.3)) * (mix(0.06, 0.09, u_woest) * f2);
	}
	vec2 rp = (wl * cg.x + perp * cg.y) * detail;

	// kielzog en boeggolf
	float foam_w = 0.0;
	float wake_n = 0.0;
	float spd = u_boat.w;
	if (length(wp - u_boat.xy) < 80.0) {
		for (int i = 0; i < 19; i++) {
			vec4 a = u_wake[i];
			vec4 b = u_wake[i + 1];
			if (a.w <= 0.0 || b.w <= 0.0) {
				continue;
			}
			vec2 ab = b.xy - a.xy;
			float l2 = dot(ab, ab) + 1e-4;
			float tt = clamp(dot(wp - a.xy, ab) / l2, 0.0, 1.0);
			float age = mix(a.z, b.z, tt);
			float w = mix(0.55, 0.16, u_boat.z) + age * 0.3;
			float dd = length(wp - (a.xy + ab * tt));
			float st = mix(a.w, b.w, tt) * exp(-age * 0.22);
			wake_n = max(wake_n, st * exp(-dd * dd / (w * w)));
		}
		// White water only where the computed boat wave breaks: a wave breaks when it gets too steep
		// (slope ~0.44 at the limit). At lelievlet speeds that is at most right at the bow. Behind the
		// boat the wake stays glassy: the stirred water damps the small wind ripples (wake_n, below).
		// The height field stops at 30 degrees (0.58), so only its steepest crests turn white, with a ragged edge.
		float rafels = 0.6 * vns(wp * 5.0) + 0.4 * vns(wp * 14.0 + 7.0);
		float bow = smoothstep(0.40, 0.62, length(bwg) + 0.30 * (rafels - 0.5)) * smoothstep(0.0, 0.05, ship_h);
		// RIB propeller aeration follows actual submerged thrust along the old track.
		foam_w = max(bow * 0.58, u_boat.z * wake_n * 0.88);
		vec2 wg = vns_d(wp * 2.6 - wl * u_time * 1.4).yz * 0.28 + vns_d(wp * 5.8 + vec2(u_time * 1.1, -u_time * 0.9)).yz * 0.16;
		rp += wg * bow * 1.3;
	}

	// Capillary ripples become smoother along the bow shoulders and
	// catch the sky. Modulate with measured wave fronts and moving wind.
	float shoulder = 0.0;
	if (arms > 0.001) {
		float grain = vns(wp * 6.8 - wl * u_time * 0.75);
		shoulder = arms * (0.52 + 0.48 * wave_light.x)
			* (0.42 + 0.76 * smoothstep(0.22, 0.77, grain));
	}
	rp *= 1.0 - 0.37 * max(wave_light.x, shoulder);
	vec3 N = normalize(v_normal + wave_n + vec3(-rp.x, 0.0, -rp.y) * (1.0 - 0.7 * wake_n));
	float ndv = max(dot(N, V), 0.0);
	float fres = 0.025 + 0.975 * pow(max(1.0 - ndv, 0.0), 4.6);
	vec3 R = reflect(-V, N);

	vec3 refl;
	if (u_has_refl) {
		float dist_damp = 1.0 - smoothstep(30.0, 520.0, dist);
		vec2 ruv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + vec2(-N.x, N.z) * (0.030 * dist_damp + 0.005);
		refl = texture(u_refl, clamp(ruv, vec2(0.002), vec2(0.998))).rgb * mix(0.84, 0.64, storm_f);
	} else {
		refl = sample_fallback_sky(R) * mix(0.72, 0.56, storm_f);
	}

	// waterkleur: diep blauwgroene dalen, ondiep smaragd en woeste stormtint
	float shallow_f = smoothstep(-14.0, -0.4, v_sdf);
	vec3 deep_real = vec3(0.011, 0.044, 0.051);
	vec3 deep_valh = mix(vec3(0.006, 0.038, 0.048), vec3(0.011, 0.028, 0.036), storm_f);
	vec3 deep_col = mix(deep_real, deep_valh, u_woest);
	vec3 shal_col = mix(vec3(0.043, 0.096, 0.074), vec3(0.018, 0.090, 0.078), storm_f);
	vec3 body = mix(deep_col, shal_col, shallow_f * mix(0.90, 0.55, u_woest));
	vec3 sun_n = normalize(u_sun);
	float sun_up = max(sun_n.y, 0.12);
	body *= mix(0.62 + 1.40 * sun_up, 0.72 + 0.90 * sun_up, storm_f);

	// subsurface scattering: turquoise licht door dunne golftoppen
	float sss_back = pow(max(dot(-V, normalize(sun_n - N * 0.45)), 0.0), 2.6);
	float crest_real = clamp(crest_all * 2.8, 0.0, 1.0);
	float crest_valh = smoothstep(0.08, 0.85, cr_h) * (0.45 + 0.55 * smoothstep(-0.1, 0.6, cr_s));
	float crest_sss = mix(crest_real, crest_valh, u_woest);
	vec3 sss_col = mix(vec3(0.034, 0.12, 0.115), vec3(0.022, 0.28, 0.24), u_woest);
	float sss_view = mix(0.35 + 0.85 * sss_back, 0.55 + 0.65 * sss_back + 0.40 * (1.0 - ndv), u_woest);
	body += sss_col * (crest_sss * sss_view + sss_back * 0.12 * (1.0 - ndv));

	float refl_w = mix(0.88, 0.54 - 0.12 * storm_f, u_woest);
	vec3 illumination = vec3(1.0);
	if (u_period == 1) { illumination = vec3(1.16, 0.84, 0.71); }
	if (u_period == 2) { illumination = vec3(0.34, 0.31, 0.49); }
	if (u_period == 3) { illumination = vec3(0.06, 0.09, 0.18); }
	body *= illumination * (1.0 - 0.24 * u_cover);
	vec3 col = mix(body, refl, fres * refl_w);

	// More sky on the wind-smoothed facets and transmitted light on
	// positive ridges. Negative ridges shade the water between them.
	col += wave_light.y * (0.17 * col + illumination * vec3(0.009, 0.020, 0.021));
	col += shoulder * illumination * vec3(0.037, 0.061, 0.060);
	col = mix(col, refl, (0.045 * wave_light.x + 0.43 * shoulder) * (1.0 - fres));
	float sd = max(dot(R, sun_n), 0.0);
	float sun_d = mix(1.0, 0.35, storm_f);
	vec3 glitter = u_sun_col * sun_d * (pow(sd, 950.0) * 5.2 + pow(sd, 85.0) * 0.28 + pow(sd, 18.0) * 0.06);

	// donkere windvlagen behouden en bij storm licht vergrijzen
	float far_f = 1.0 - smoothstep(250.0, 1400.0, dist);
	col *= mix(1.0, 0.54, smoothstep(1.04, 1.38, g) * far_f);
	col = mix(col, col * 1.16 + illumination * vec3(0.022, 0.014, 0.010), (1.0 - smoothstep(0.6, 0.92, g)) * far_f * (1.0 - 0.5 * storm_f));
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	col = mix(col, vec3(lum) * vec3(0.76, 0.90, 0.95), 0.26 * storm_f);

	// Schuim als kantwerk: celruis die aan het water vastzit (rustpositie), dekking uit de golfvorm
	vec2 warp_uv = wp * 0.055 - wl * (u_time * 0.015);
	vec2 warp = vec2(vns(warp_uv + vec2(4.1, 1.3)), vns(warp_uv + vec2(8.7, 5.2))) - 0.5;
	vec2 wp_w = wp + warp * 11.0;
	float patch_mask = smoothstep(0.25, 0.75,
		0.62 * vns(wp_w * 0.085 - wl * (u_time * 0.025))
		+ 0.38 * vns(wp_w * 0.21 + vec2(3.7, 9.2)));
	float gust_boost = mix(0.85, 1.45, smoothstep(0.95, 1.38, g));

	// textuur: 2 lagen schuimdraden (cellen ~1,1 m en ~0,4 m), iets uitgerekt met de wind mee
	float ff = 1.0 - smoothstep(35.0 * det_f, 140.0 * det_f, dist);   // fijne structuur alleen dichtbij
	float tex = 0.5;
	float lace = 0.5;
	if (ff > 0.0) {
		vec2 fp = wave_p + warp * 1.6 - wl * (u_time * 0.25);
		vec2 fa = vec2(dot(fp, wl) * 0.62, dot(fp, perp));     // langs de wind uitgerekt
		float c1 = u_detail >= 1 ? cel_rand(fa * 0.9) : 1.0;      // Laag: geen draden, alleen vlekken
		float c2 = u_detail >= 2 ? cel_rand(fa * 2.4 + vec2(7.1, 3.3) + warp * 0.8) : 1.0;   // tweede laag vanaf Hoog
		float vul = vns(fp * 1.3 + vec2(2.0, 5.0)) * 0.6 + vns(fp * 3.7 + vec2(9.0, 1.0)) * 0.4;   // zachte vulling
		float dikte = mix(0.12, 0.42, vns(fp * 0.45 + vec2(3.0, 8.0)));   // draden nu eens dun, dan dik
		float draad = max(1.0 - smoothstep(0.0, dikte, c1), (1.0 - smoothstep(0.0, dikte * 0.7, c2)) * 0.75);
		float t_near = u_detail >= 1 ? clamp(draad * 0.6 + vul * 0.55, 0.0, 1.0) : vul * 0.9;
		tex = mix(0.5, t_near, ff);
		lace = mix(0.5, vul, ff);
	}

	float shore_foam = smoothstep(-3.6, -0.25, v_sdf) * smoothstep(0.42, 0.74, lace + 0.14 * sin(u_time * 1.5 + v_sdf * 2.2));

	// dekking: kern op de top en voorkant, spoor dat achter de top vervaagt
	float front_f = clamp(dot(wave_n.xz, wl) * 1.9, 0.0, 1.0);
	float back_f = clamp(-dot(wave_n.xz, wl) * 1.5, 0.0, 1.0);
	float kern = smoothstep(mix(0.55, 0.30, u_woest), mix(0.95, 0.75, u_woest), cr + front_f * 0.35);
	float spoor = smoothstep(-0.25, 0.55, cr_h) * back_f * mix(0.25, 0.6, u_woest);
	float wind_cap = smoothstep(mix(7.0, 2.5, u_woest), mix(11.5, 7.5, u_woest), u_wind_spd);
	float cap_dist = 1.0 - smoothstep(mix(150.0, 300.0, u_woest), mix(450.0, 950.0, u_woest), dist);
	float dekking = clamp((kern + spoor) * (0.35 + 0.85 * patch_mask) * gust_boost, 0.0, 1.0) * wind_cap * cap_dist;
	dekking *= mix(0.45, 1.0, u_woest);                       // echte golven: alleen losse draadjes
	// drempel op de textuur: veel dekking = dicht wit, weinig = alleen de draden; randen blijven rafelig
	float whitecap = smoothstep(1.0 - dekking, 1.2 - dekking, tex + dekking * 0.6);
	whitecap = mix(dekking * 0.55, whitecap, ff);              // ver weg: zachte waas zonder flikkeren

	float wake_dek = clamp(foam_w * 1.3, 0.0, 1.0);
	float wake_foam = smoothstep(1.02 - wake_dek, 1.18 - wake_dek, tex + wake_dek * 0.35) * step(0.02, foam_w);
	float foam = clamp(max(max(shore_foam * 0.42, wake_foam), whitecap), 0.0, 0.92);

	// turquoise gloed en lichte schaduw vlak onder het schuim
	float onder = max(dekking, wake_dek) * (1.0 - foam);
	col += vec3(0.02, 0.20, 0.19) * onder * 0.55 * (0.4 + 0.6 * u_woest);
	col *= 1.0 - 0.12 * smoothstep(0.1, 0.6, onder);

	vec3 f_shad = mix(vec3(0.34, 0.38, 0.48), vec3(0.28, 0.42, 0.48), u_woest);
	vec3 f_lit = mix(vec3(0.93, 0.94, 0.91), vec3(0.93, 0.97, 0.98), u_woest);
	vec3 foam_col = mix(f_shad, f_lit, 0.45 + 0.55 * max(dot(N, sun_n), 0.0));
	col = mix(col, foam_col * illumination, foam);

	// Sky reflection stays visible in shade. Only direct sun and glitter use the shadow map.
	float direct_share = (u_period == 3 ? 0.05 : 0.21) * (1.0 - 0.78 * u_cover);
	sun_part = col * direct_share + glitter * (1.0 - foam);
	EMISSION = col * (1.0 - direct_share);
	ALBEDO = vec3(1.0);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += sun_part * ATTENUATION;
	}
}
