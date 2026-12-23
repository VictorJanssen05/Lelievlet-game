// Proef (tools/golfproef): kopie van shaders/water.gdshader met de golven, rimpels en schuimkoppen uit golfsimulatie.html.
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
varying vec3 sun_part;

uniform float u_time = 0.0;
// Gerstner-golven, van lang naar kort (golf_nieuw.gd, zelfde som als water_height)
uniform vec4 u_ng[48];      // kx, kz, w, fase
uniform vec4 u_ng2[48];     // hoogte (m), uitwijking x en z (m), k
uniform float u_op = 0.0;
uniform float u_jd = -1.0;  // onder deze waarde slaat een top om
uniform vec4 u_rim[24];     // richting x, z, k, fase
varying vec2 v_rust;        // plek van het waterdeeltje zonder golven
uniform vec3 u_inner = vec3(0.0, 0.0, 150.0);
uniform float u_outer = 0.0;
#include "res://shaders/route/route_water.gdshaderinc"
uniform sampler2D u_refl : source_color, filter_linear, repeat_disable;
uniform bool u_has_refl = false;
uniform vec3 u_sun = vec3(-0.47, 0.45, 0.76);
uniform vec3 u_sun_col = vec3(1.0, 0.9, 0.75);
uniform vec2 u_wind = vec2(0.707, -0.707);
uniform float u_wind_spd = 6.2;
uniform vec4 u_wake[32];     // x, z, age (s), strength; strength < 0 = not used
uniform vec4 u_boat = vec4(0.0);
uniform float u_boat_bob = 0.0;
// open hulls: no lake inside any lelievlet (half-width of the hull skin per boat-local x, y; hull_interior.gd)
uniform sampler2D u_hull_w : filter_linear, repeat_disable;
uniform vec4 u_hull_box = vec4(-2.9, -0.36, 5.8, 1.08);
uniform bool u_hull_on = false;
// the lelievletten near the camera (water_system.gd): world centre, and 3 rows of world -> boat local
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
varying vec3 v_normal;
varying float v_crest;
varying float v_sdf;
varying float v_boat_h;
varying vec2 v_amp;


float hsh(vec2 p) {   // zonder sin(): die gaf door afronding harde blokken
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

// Verplaatsing van het waterdeeltje dat in rust op p ligt; n = normaal, j = 1 vlak tot 0 omslaand, top = kleur van de toppen.
vec3 nieuwe_golf(vec2 p, float ver, out vec3 n, out float j, out float top) {
	vec3 d = vec3(0.0, u_op, 0.0);
	vec2 hg = vec2(0.0);
	float xx = 1.0;
	float zz = 1.0;
	float xz = 0.0;
	top = 0.0;
	for (int i = 0; i < 48; i++) {
		vec4 a = u_ng[i];
		vec4 b = u_ng2[i];
		if (ver * b.w > 163.36) {      // verder dan 26 golflengtes: niet meer te zien
			break;
		}
		float vaag = 1.0 - smoothstep(62.8, 163.36, ver * b.w);
		float ph = dot(a.xy, p) - a.z * u_time + a.w;
		float s = sin(ph) * vaag;
		float c = cos(ph) * vaag;
		d += vec3(-b.y * s, b.x * c, -b.z * s);
		hg -= b.x * s * a.xy;
		xx -= c * b.y * a.x;
		zz -= c * b.z * a.y;
		xz -= c * b.y * a.y;
		top += b.x * c * b.w;
	}
	n = cross(vec3(xz, hg.y, zz), vec3(xx, hg.x, xz));
	n /= max(n.y, 0.15);
	j = xx * zz - xz * xz;
	return d;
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
	// Wind shelter per pixel from the lake's fetch map (not the per-vertex v_amp: the outer water mesh has
	// huge triangles, so a varying gave a square around the camera with jagged edges).
	float shelter = lees_amp(p).g;
	return clamp(g * shelter, 0.3, 1.8);
}

vec2 wind_at(vec2 p) {
	vec2 q = (p - u_wind * u_wind_spd * 0.6 * u_time) / 420.0 + vec2(11.3, 5.1);
	float off = (vns(q) - 0.5) * 0.42;
	float a = atan(u_wind.y, u_wind.x) + off;
	return vec2(cos(a), sin(a));
}

vec2 ripple(vec2 p, float t, float ang) {      // extra gerimpeld water bij de boeg
	vec2 d = vec2(0.0);
	for (int i = 0; i < 6; i++) {
		float fi = float(i);
		float a = ang + (fi - 2.5) * 0.16 + sin(fi * 12.9) * 0.1;
		vec2 dir = vec2(cos(a), sin(a));
		float k = 6.2831853 / (0.32 + fi * 0.21);
		d += dir * cos(k * dot(dir, p) - sqrt(9.81 * k) * t + fi * 1.7) * 0.05;
	}
	return d;
}

// Golfjes van 0,2 tot 3 m, alleen in het licht. Vlekken met meer en minder rimpels drijven met de wind mee.
vec2 rimpels(vec2 p, float ver) {
	vec2 drift = u_wind * u_wind_spd * 0.6 * u_time;
	float vlek = smoothstep(0.25, 0.8, 0.65 * vns((p - drift) * 0.045) + 0.35 * vns((p - drift) * 0.13));
	float rs = clamp(u_wind_spd / 7.0, 0.05, 1.0) * (0.35 + 0.65 * vlek);
	vec2 q = p + 1.5 * vec2(vns(p * 0.21), vns(p * 0.21 + 17.0)) - 0.75;
	vec4 m = vec4(vns(p * 0.09), vns(p * 0.14 + 9.3), vns(p * 0.20 + 21.7), vns(p * 0.28 + 40.3)) * 0.6 + 0.4;
	vec2 g = vec2(0.0);
	for (int i = 0; i < 24; i++) {
		vec4 r = u_rim[i];
		float vaag = 1.0 - smoothstep(250.0, 1000.0, ver * r.z);
		g += 0.06 * m[i & 3] * vaag * cos(r.z * dot(r.xy, q) - sqrt(9.81 * r.z) * u_time + r.w) * r.xy;
	}
	return g * rs;
}

#include "res://shaders/daglicht.gdshaderinc"

vec3 sample_fallback_sky(vec3 d) {
	return daylight(d, normalize(u_sun));
}


void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 cam_pos = CAMERA_POSITION_WORLD;
	float edge = max(abs(p.x - u_inner.x), abs(p.z - u_inner.y));
	float fade = u_outer > 0.5 ? 0.0 : 1.0 - smoothstep(0.62 * u_inner.z, 0.94 * u_inner.z, edge);
	float sdf = lees_sdf(p.xz);
	vec4 amp4 = lees_amp(p.xz);
	vec2 amp = amp4.rg;
	float shore = clamp(-sdf / 14.0, 0.15, 1.0) * max(amp.r, 0.15);
	float dist = length(p.xz - cam_pos.xz);

	vec3 disp = vec3(0.0);
	vec3 n = vec3(0.0, 1.0, 0.0);
	float crest = 0.0;
	v_rust = p.xz;
	if (fade > 0.0) {
		float j;
		disp = nieuwe_golf(p.xz, max(dist, 0.001), n, j, crest) * fade;
	}
	p += disp;
	float bh = 0.0;

	if (u_outer < 0.5) {
		bh = boat_h(p.xz);
		p.y += bh;
	}

	v_world = p;
	v_normal = n;
	v_crest = crest + max(bh, 0.0) * 1.6;
	v_sdf = sdf;
	v_boat_h = bh;
	v_amp = amp;

	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

// Per-pixel lake data and wave normal. The outer water mesh has triangles of tens of metres, so the
// per-vertex varyings (sdf, shelter, Gerstner normal) were smeared there and the near-camera square
// looked different from the rest of the lake. Same waves as the vertex stage, without its edge fade.
vec4 wave_normal_px(vec2 p, float dist, out float j) {
	vec3 n;
	float top;
	nieuwe_golf(p, max(dist, 0.001), n, j, top);
	return vec4(n, top);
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
			if (dot(hd, hd) > (thor ? 20.0 : 11.0)) {   // the hull reaches 3.1 m (schouw) from its centre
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
	float sdf_px = lees_sdf(v_world.xz);
	float omslag;
	vec4 wn = wave_normal_px(v_rust, length(v_world.xz - cam_pos.xz), omslag);
	vec3 remote_wave = bw_remote(v_world.xz);
	float arms = bw_arms(v_world.xz);
	vec2 bwg = bw_grad(v_world.xz) + remote_wave.yz;
	float ship_h = bw_h(v_world.xz) + remote_wave.x;
	vec2 wave_light = bw_optics(ship_h, bwg, dist);
	vec3 n_px = wn.xyz + vec3(-bwg.x, 0.0, -bwg.y);
	float crest_px = wn.w + max(v_boat_h, 0.0) * 1.6;
	float g = gust(v_world.xz);

	vec2 wl = wind_at(v_world.xz);
	float wa = atan(wl.y, wl.x);
	float detail = 1.0 - smoothstep(60.0, 420.0, dist);
	vec2 rp = rimpels(v_world.xz, dist);
	float foam_w = 0.0;
	float wake_n = 0.0;
	vec2 wp = v_world.xz;
	float spd = u_boat.w;
	if (length(wp - u_boat.xy) < 80.0) {
		for (int i = 0; i < 31; i++) {
			vec4 a = u_wake[i];
			vec4 b = u_wake[i + 1];
			if (b.w < 0.0) {
				break;
			}
			vec2 ab = b.xy - a.xy;
			float l2 = dot(ab, ab) + 1e-4;
			float tt = clamp(dot(wp - a.xy, ab) / l2, 0.0, 1.0);
			float age = mix(a.z, b.z, tt);
			float w = mix(0.55, 0.16, u_boat.z) + age * 0.3;
			float dd = length(wp - (a.xy + ab * tt));
			float st = mix(a.w, b.w, tt) * exp(-age * 0.22) * (1.0 - smoothstep(4.0, 5.6, age));   // gone before the last point drops off
			wake_n = max(wake_n, st * exp(-dd * dd / (w * w)));
		}
		// White water only where the computed boat wave breaks: a wave breaks when it gets too steep
		// (slope ~0.44 at the limit). At lelievlet speeds that is at most right at the bow. Behind the
		// boat the wake stays glassy: the stirred water damps the small wind ripples (wake_n, below).
		float bow = smoothstep(0.24, 0.40, length(bwg)) * smoothstep(0.0, 0.05, ship_h);
		// RIB propeller aeration follows actual submerged thrust along the old track.
		foam_w = max(bow * 0.58, u_boat.z * wake_n * 0.88);
		if (bow > 0.0) {
			rp += ripple(wp * 2.2, u_time * 1.5, wa) * bow * 1.4;
		}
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
	vec3 N = normalize(n_px + vec3(-rp.x, 0.0, -rp.y) * (detail * (1.0 - 0.7 * wake_n) + foam_w * 0.65));
	float ndv = max(dot(N, V), 0.0);
	float fres = 0.025 + 0.975 * pow(1.0 - ndv, 4.6);
	vec3 R = reflect(-V, N);

	vec3 refl;
	if (u_has_refl) {
		float dist_damp = 1.0 - smoothstep(30.0, 520.0, dist);
		vec2 ruv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + vec2(-N.x, N.z) * (0.030 * dist_damp + 0.005);
		refl = texture(u_refl, clamp(ruv, vec2(0.002), vec2(0.998))).rgb * 0.84;
	} else {
		refl = sample_fallback_sky(R) * 0.72;
	}

	// Beer-Lambert depth absorption: open lake to silty shallows
	float shallow_f = smoothstep(-14.0, -0.4, sdf_px);
	vec3 body = mix(vec3(0.011, 0.044, 0.051), vec3(0.043, 0.096, 0.074), shallow_f * 0.90);
	vec3 sun_n = normalize(u_sun);
	float sun_up = max(sun_n.y, 0.12);
	body *= 0.62 + 1.40 * sun_up;
	// Subsurface emerald-turquoise scattering through thin backlit wave crests
	float sss_back = pow(max(dot(-V, sun_n - N * 0.45), 0.0), 3.0);
	float crest_f = clamp(crest_px * 2.8, 0.0, 1.0);
	body += vec3(0.034, 0.12, 0.115) * (crest_f * (0.35 + 0.85 * sss_back) + sss_back * 0.14 * (1.0 - ndv));

	vec3 illumination = vec3(1.0);
	if (u_period == 1) { illumination = vec3(1.16, 0.84, 0.71); }
	if (u_period == 2) { illumination = vec3(0.34, 0.31, 0.49); }
	if (u_period == 3) { illumination = vec3(0.06, 0.09, 0.18); }
	body *= illumination * (1.0 - 0.24 * u_cover);
	vec3 col = mix(body, refl, fres * 0.88);
	// More sky on the wind-smoothed facets and transmitted light on
	// positive ridges. Negative ridges shade the water between them.
	col += wave_light.y * (0.17 * col + illumination * vec3(0.009, 0.020, 0.021));
	col += shoulder * illumination * vec3(0.037, 0.061, 0.060);
	col = mix(col, refl, (0.045 * wave_light.x + 0.43 * shoulder) * (1.0 - fres));
	float sd = max(dot(R, sun_n), 0.0);
	// Crisp sparkling solar glitter path across capillary ripples
	vec3 glitter = u_sun_col * (pow(sd, 950.0) * 5.8 + pow(sd, 85.0) * 0.30 + pow(sd, 18.0) * 0.07);

	float far_f = 1.0 - smoothstep(250.0, 1400.0, dist);
	// Rich dark indigo wind-gust patches ("vlagen") vs warm shimmering lulls
	col *= mix(1.0, 0.54, smoothstep(1.04, 1.38, g) * far_f);
	col = mix(col, col * 1.16 + illumination * vec3(0.022, 0.014, 0.010), (1.0 - smoothstep(0.6, 0.92, g)) * far_f);

	// Multi-scale lacy foam filaments for wake, bow wave, shoreline surf & strong-wind whitecaps
	float fn1 = vns(wp * 1.45 + vec2(u_time * 0.32, -u_time * 0.12));
	float fn2 = vns(wp * 4.2 - vec2(u_time * 0.24, u_time * 0.31));
	float fn3 = vns(wp * 9.5 + vec2(u_time * 0.45, u_time * 0.2));
	float lace = fn1 * 0.55 + fn2 * 0.30 + fn3 * 0.15;
	float shore_foam = smoothstep(-3.6, -0.25, sdf_px) * smoothstep(0.42, 0.74, lace + 0.14 * sin(u_time * 1.5 + sdf_px * 2.2));
	// rafelige kopjes: de rand volgt fijne ruis, en de schuimsliert ligt langs de top (dwars op de wind)
	float sliert = vns(vec2(dot(wp, wl) * 7.0, dot(wp, vec2(-wl.y, wl.x)) * 2.2));
	float rafel = 0.45 * sliert + 0.30 * fn2 + 0.25 * vns(wp * 19.0);
	float whitecap = smoothstep(0.05, -0.05, omslag - u_jd + (rafel - 0.40) * 0.22) * smoothstep(0.28, 0.60, rafel) * 0.8 * step(0.0, u_jd);
	float wake_foam = foam_w * smoothstep(0.26, 0.62, lace + foam_w * 0.22);
	float foam = clamp(max(max(shore_foam * 0.42, wake_foam), whitecap), 0.0, 0.88);
	// Warm golden-lit foam crest with cool indigo shadow depth
	vec3 foam_col = mix(vec3(0.34, 0.38, 0.48), vec3(0.93, 0.94, 0.91), 0.45 + 0.55 * max(dot(N, sun_n), 0.0));
	col = mix(col, foam_col * illumination, foam);

	// Nevel komt van de Environment (zelfde als voor bomen en boten), zodat water en oever op elke afstand bij elkaar passen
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
