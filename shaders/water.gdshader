shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform float u_time = 0.0;
uniform vec4 u_waves[8];
uniform vec3 u_waves2[8];
uniform vec3 u_inner = vec3(0.0, 0.0, 150.0);
uniform float u_outer = 0.0;
uniform sampler2D u_sdf : filter_linear, repeat_disable;
uniform vec4 u_sdf_xf = vec4(-1200.0, -1200.0, 2400.0, 0.0);
uniform sampler2D u_amp : filter_linear, repeat_disable;
uniform sampler2D u_refl : source_color, filter_linear, repeat_disable;
uniform bool u_has_refl = false;
uniform vec3 u_sun = vec3(-0.47, 0.45, 0.76);
uniform vec3 u_sun_col = vec3(1.0, 0.9, 0.75);
uniform vec2 u_wind = vec2(0.707, -0.707);
uniform float u_wind_spd = 6.2;
uniform vec4 u_wake[20];
uniform vec4 u_boat = vec4(0.0);
uniform vec2 u_boat_dir = vec2(1.0, 0.0);
uniform float u_boat_bob = 0.0;
uniform vec3 u_fog_col = vec3(0.70, 0.77, 0.83);
uniform float u_fog_density = 0.0003;
// open hulls: no lake inside any lelievlet (half-width of the hull skin per boat-local x, y; hull_interior.gd)
uniform sampler2D u_hull_w : filter_linear, repeat_disable;
uniform vec4 u_hull_box = vec4(-2.9, -0.36, 5.8, 1.08);
uniform bool u_hull_on = false;
// the lelievletten near the camera (water_system.gd): world centre, and 3 rows of world -> boat local
uniform int u_hull_n = 0;
uniform vec4 u_hull_pos[32];
uniform vec4 u_hull_inv[96];

varying vec3 v_world;
varying vec3 v_normal;
varying float v_crest;
varying float v_sdf;
varying float v_boat_h;
varying vec2 v_amp;
varying vec2 v_boatn;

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

float boat_h(vec2 p) {
	vec2 rel = p - u_boat.xy;
	float r2 = dot(rel, rel);
	if (r2 > 2500.0) {
		return 0.0;
	}
	float lx = dot(rel, u_boat_dir);
	float lz = dot(rel, vec2(-u_boat_dir.y, u_boat_dir.x));
	float alz = abs(lz);
	float v = u_boat.w;
	float sp = clamp(v / 2.6, 0.0, 1.3);
	float s2 = sp * sp;
	float bow = exp(-pow((lx - 2.0) / 0.8, 2.0) - pow((alz - 0.72) / 0.5, 2.0));
	float mid = exp(-pow(lx / 1.4, 2.0) - pow((alz - 1.05) / 0.75, 2.0));
	float stern = exp(-pow((lx + 2.9) / 1.0, 2.0) - pow(alz / 0.9, 2.0));
	float h = s2 * (0.15 * bow - 0.08 * mid + 0.07 * stern);
	float xb = -lx - 2.4;
	if (xb > 0.0) {
		float arm = alz - xb * 0.36;
		h += s2 * 0.07 * exp(-arm * arm / (0.25 + xb * 0.05)) * cos(arm * 5.0) * exp(-xb / 16.0);
		float lam = max(0.5, 0.64 * v * v);
		h += s2 * 0.045 * sin(xb * 6.2831853 / lam) * (1.0 - smoothstep(xb * 0.2, xb * 0.36 + 0.3, alz)) * exp(-xb / 11.0);
	}
	float r = sqrt(r2);
	h += u_boat_bob * 0.06 * sin(r * 3.2 - u_time * 6.5) * exp(-r / 6.0) * smoothstep(1.3, 2.6, r);
	return h;
}

float gust(vec2 p) {
	vec2 q = (p - u_wind * u_wind_spd * 0.85 * u_time) / 120.0 + vec2(u_time * 0.004, -u_time * 0.003);
	vec2 wq = vec2(vns(q * 0.6 + vec2(3.1, 1.7)), vns(q * 0.6 + vec2(7.7, 4.2))) - 0.5;
	q += wq * 1.4;
	float v = 0.55 * vns(q) + 0.3 * vns(q * 2.07 + vec2(5.3, 2.9)) + 0.15 * vns(q * 4.3 + vec2(9.1, 6.4));
	float g = 1.0 + (v - 0.5) * 1.25 * min(1.0, u_wind_spd / 3.0);
	// Wind shelter per pixel from the lake's fetch map (not the per-vertex v_amp: the outer water mesh has
	// huge triangles, so a varying gave a square around the camera with jagged edges).
	vec2 uv = clamp((p - u_sdf_xf.xy) / u_sdf_xf.z, vec2(0.001), vec2(0.999));
	float shelter = textureLod(u_amp, uv, 0.0).g;
	return clamp(g * shelter, 0.3, 1.8);
}

vec2 wind_at(vec2 p) {
	vec2 q = (p - u_wind * u_wind_spd * 0.6 * u_time) / 420.0 + vec2(11.3, 5.1);
	float off = (vns(q) - 0.5) * 0.42;
	float a = atan(u_wind.y, u_wind.x) + off;
	return vec2(cos(a), sin(a));
}

vec2 ripple(vec2 p, float t, float ang) {
	vec2 d = vec2(0.0);
	for (int i = 0; i < 6; i++) {
		float fi = float(i);
		float a = ang + (fi - 2.5) * 0.16 + sin(fi * 12.9) * 0.1;
		vec2 dir = vec2(cos(a), sin(a));
		float L = 0.32 + fi * 0.21;
		float k = 6.2831853 / L;
		d += dir * cos(k * dot(dir, p) - sqrt(9.81 * k) * t + fi * 1.7) * 0.05;
	}
	return d;
}

vec3 sample_fallback_sky(vec3 d) {
	float y = max(d.y, 0.0);
	vec3 sun_n = normalize(u_sun);
	float sd = max(dot(d, sun_n), 0.0);
	float sun_az_match = max(dot(normalize(vec2(d.x, d.z) + vec2(1e-5)), normalize(sun_n.xz + vec2(1e-5))), 0.0);
	vec3 zen = vec3(0.055, 0.14, 0.36);
	vec3 mid = vec3(0.14, 0.29, 0.58);
	vec3 hor_cool = vec3(0.38, 0.32, 0.52);
	vec3 hor_warm = vec3(0.90, 0.40, 0.19);
	vec3 hor = mix(hor_cool, hor_warm, pow(sun_az_match, 1.8) * 0.85 + 0.15);
	vec3 col = mix(mid, zen, pow(y, 0.52));
	col = mix(col, hor, pow(1.0 - y, 3.2));
	col += vec3(1.0, 0.56, 0.22) * (pow(sd, 4.5) * 0.42 + pow(sd, 28.0) * 0.50);
	col += vec3(1.0, 0.78, 0.44) * pow(sd, 95.0) * 0.75;
	return col;
}

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 cam_pos = CAMERA_POSITION_WORLD;
	float edge = max(abs(p.x - u_inner.x), abs(p.z - u_inner.y));
	float fade = u_outer > 0.5 ? 0.0 : 1.0 - smoothstep(0.62 * u_inner.z, 0.94 * u_inner.z, edge);
	vec2 sdf_uv = clamp((p.xz - u_sdf_xf.xy) / u_sdf_xf.z, vec2(0.001), vec2(0.999));
	float sdf = textureLod(u_sdf, sdf_uv, 0.0).r;
	vec2 amp = textureLod(u_amp, sdf_uv, 0.0).rg;
	float shore = clamp(-sdf / 14.0, 0.15, 1.0) * max(amp.r, 0.15);
	float dist = length(p.xz - cam_pos.xz);

	vec3 disp = vec3(0.0);
	vec3 n = vec3(0.0, 1.0, 0.0);
	float crest = 0.0;
	if (fade > 0.0) {
		for (int i = 0; i < 8; i++) {
			vec4 W = u_waves[i];
			float L = 6.2831853 / max(W.z, 0.01);
			float a = W.w * shore * fade * (1.0 - smoothstep(L * 10.0, L * 26.0, dist));
			float q = min(u_waves2[i].y, 1.0);
			float ph = W.z * (W.x * p.x + W.y * p.z) - u_waves2[i].x * u_time + u_waves2[i].z;
			float c = cos(ph);
			float s = sin(ph);
			disp += vec3(q * a * W.x * c, a * s, q * a * W.y * c);
			n -= vec3(W.x * W.z * a * c, q * W.z * a * s, W.y * W.z * a * c);
			crest += a * s * W.z;
		}
	}
	p += disp;
	float bh = 0.0;
	v_boatn = vec2(0.0);
	if (u_outer < 0.5) {
		bh = boat_h(p.xz);
		if (bh != 0.0) {
			float e = 0.25;
			v_boatn = vec2(-(boat_h(p.xz + vec2(e, 0.0)) - bh) / e, -(boat_h(p.xz + vec2(0.0, e)) - bh) / e);
			n.x += v_boatn.x;
			n.z += v_boatn.y;
		}
		p.y += bh;
	}

	v_world = p;
	v_normal = n;
	v_crest = crest + max(bh, 0.0) * 6.0;
	v_sdf = sdf;
	v_boat_h = bh;
	v_amp = amp;

	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

// Per-pixel lake data and wave normal. The outer water mesh has triangles of tens of metres, so the
// per-vertex varyings (sdf, shelter, Gerstner normal) were smeared there and the near-camera square
// looked different from the rest of the lake. Same waves as the vertex stage, without its edge fade.
vec2 lake_uv(vec2 p) {
	return clamp((p - u_sdf_xf.xy) / u_sdf_xf.z, vec2(0.001), vec2(0.999));
}

vec4 wave_normal_px(vec2 p, float sdf, float amp_r, float dist) {
	float shore = clamp(-sdf / 14.0, 0.15, 1.0) * max(amp_r, 0.15);
	vec3 n = vec3(0.0, 1.0, 0.0);
	float crest = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 W = u_waves[i];
		float L = 6.2831853 / max(W.z, 0.01);
		float a = W.w * shore * (1.0 - smoothstep(L * 10.0, L * 26.0, dist));
		float q = min(u_waves2[i].y, 1.0);
		float ph = W.z * (W.x * p.x + W.y * p.y) - u_waves2[i].x * u_time + u_waves2[i].z;
		float c = cos(ph);
		float s = sin(ph);
		n -= vec3(W.x * W.z * a * c, q * W.z * a * s, W.y * W.z * a * c);
		crest += a * s * W.z;
	}
	return vec4(n, crest);
}

void fragment() {
	if (u_outer > 0.5 && max(abs(v_world.x - u_inner.x), abs(v_world.z - u_inner.y)) < u_inner.z * 0.96) {
		discard;
	}
	if (u_hull_on) {
		for (int i = 0; i < u_hull_n; i++) {
			vec2 hd = v_world.xz - u_hull_pos[i].xz;
			if (dot(hd, hd) > 10.0) {   // the hull reaches 2.9 m from its centre
				continue;
			}
			vec4 wp4 = vec4(v_world, 1.0);
			vec3 lp = vec3(dot(u_hull_inv[i * 3], wp4), dot(u_hull_inv[i * 3 + 1], wp4), dot(u_hull_inv[i * 3 + 2], wp4));
			vec2 huv = (lp.xy - u_hull_box.xy) / u_hull_box.zw;
			if (huv.x > 0.0 && huv.x < 1.0 && huv.y > 0.0 && huv.y < 1.0 && abs(lp.z) < textureLod(u_hull_w, huv, 0.0).r - 0.004) {
				discard;
			}
		}
	}
	vec3 cam_pos = CAMERA_POSITION_WORLD;
	vec3 V = normalize(cam_pos - v_world);
	float dist = length(cam_pos - v_world);
	vec2 luv = lake_uv(v_world.xz);
	float sdf_px = textureLod(u_sdf, luv, 0.0).r;
	vec4 wn = wave_normal_px(v_world.xz, sdf_px, textureLod(u_amp, luv, 0.0).r, length(v_world.xz - cam_pos.xz));
	vec3 n_px = wn.xyz + vec3(v_boatn.x, 0.0, v_boatn.y);
	float crest_px = wn.w + max(v_boat_h, 0.0) * 6.0;
	float g = gust(v_world.xz);
	float wind_f = clamp(u_wind_spd / 7.0, 0.15, 1.6);

	vec2 wl = wind_at(v_world.xz);
	float wa = atan(wl.y, wl.x);
	vec2 wp2 = vec2(dot(v_world.xz, wl), dot(v_world.xz, vec2(-wl.y, wl.x)));
	float streak = 0.75 + 0.5 * vns(vec2(wp2.x / 90.0 - u_time * 0.05, wp2.y / 7.0));
	float detail = (1.0 - smoothstep(25.0, 420.0, dist)) * wind_f * smoothstep(0.35, 1.05, g) * (0.6 + 0.9 * smoothstep(0.95, 1.35, g)) * streak;
	vec2 rp = ripple(v_world.xz, u_time, wa)
		+ ripple(v_world.xz * 0.47 + 13.0, u_time * 0.7, wa + 0.12) * 0.8
		+ ripple(v_world.xz * 1.9 + 7.0, u_time * 1.35, wa - 0.1) * 0.45;

	float foam_w = 0.0;
	float wake_n = 0.0;
	vec2 wp = v_world.xz;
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
			float w = 0.55 + age * 0.3;
			float dd = length(wp - (a.xy + ab * tt));
			float st = mix(a.w, b.w, tt) * exp(-age * 0.22);
			wake_n = max(wake_n, st * exp(-dd * dd / (w * w)));
		}
		vec2 rel = wp - u_boat.xy;
		float lx = dot(rel, u_boat_dir);
		float lz = dot(rel, vec2(-u_boat_dir.y, u_boat_dir.x));
		float xb = -lx - 2.0;
		float sp = clamp(spd / 2.5, 0.0, 1.0);
		float kel = exp(-pow((abs(lz) - max(xb, 0.0) * 0.36) / (0.35 + max(xb, 0.0) * 0.06), 2.0))
			* smoothstep(0.0, 2.0, xb) * (1.0 - smoothstep(8.0, 32.0, xb)) * sp;
		float e = sqrt(pow(lx / 2.55, 2.0) + pow(lz / 0.92, 2.0));
		float bow = exp(-pow((e - 1.0) * 7.0, 2.0)) * sp * (0.4 + 0.6 * smoothstep(-1.0, 2.0, lx));
		wake_n = max(wake_n, kel * 0.7);
		foam_w = max(max(wake_n * 0.55, bow * 0.8), smoothstep(0.06, 0.16, v_boat_h) * 0.7);
		rp += ripple(wp * 2.2, u_time * 1.5, wa) * (wake_n + bow) * 1.4;
	}

	vec3 N = normalize(n_px + vec3(-rp.x, 0.0, -rp.y) * (detail + foam_w * 0.65));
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

	// Beer-Lambert depth absorption: deep midnight sapphire-teal open water -> luminous emerald shallows
	float shallow_f = smoothstep(-14.0, -0.4, sdf_px);
	vec3 body = mix(vec3(0.005, 0.028, 0.058), vec3(0.018, 0.115, 0.098), shallow_f * 0.90);
	vec3 sun_n = normalize(u_sun);
	float sun_up = max(sun_n.y, 0.12);
	body *= 0.62 + 1.40 * sun_up;
	// Subsurface emerald-turquoise scattering through thin backlit wave crests
	float sss_back = pow(max(dot(-V, sun_n - N * 0.45), 0.0), 3.0);
	float crest_f = clamp(crest_px * 2.8, 0.0, 1.0);
	body += vec3(0.012, 0.16, 0.17) * (crest_f * (0.35 + 0.85 * sss_back) + sss_back * 0.14 * (1.0 - ndv));

	vec3 col = mix(body, refl, fres * 0.88);
	float sd = max(dot(R, sun_n), 0.0);
	// Crisp sparkling golden-copper solar glitter path across capillary ripples
	col += u_sun_col * (pow(sd, 950.0) * 5.8 + pow(sd, 85.0) * 0.30 + pow(sd, 18.0) * 0.07);

	float far_f = 1.0 - smoothstep(250.0, 1400.0, dist);
	// Rich dark indigo wind-gust patches ("vlagen") vs warm shimmering lulls
	col *= mix(1.0, 0.54, smoothstep(1.04, 1.38, g) * far_f);
	col = mix(col, col * 1.16 + vec3(0.022, 0.014, 0.010), (1.0 - smoothstep(0.6, 0.92, g)) * far_f);

	// Multi-scale lacy foam filaments for wake, bow wave, shoreline surf & strong-wind whitecaps
	float fn1 = vns(wp * 1.45 + vec2(u_time * 0.32, -u_time * 0.12));
	float fn2 = vns(wp * 4.2 - vec2(u_time * 0.24, u_time * 0.31));
	float fn3 = vns(wp * 9.5 + vec2(u_time * 0.45, u_time * 0.2));
	float lace = fn1 * 0.55 + fn2 * 0.30 + fn3 * 0.15;
	float shore_foam = smoothstep(-3.6, -0.25, sdf_px) * smoothstep(0.42, 0.74, lace + 0.14 * sin(u_time * 1.5 + sdf_px * 2.2));
	float whitecap = smoothstep(0.28, 0.55, crest_px) * smoothstep(0.48, 0.76, lace) * smoothstep(6.5, 11.0, u_wind_spd) * 0.65;
	float wake_foam = foam_w * smoothstep(0.26, 0.62, lace + foam_w * 0.22);
	float foam = clamp(max(max(shore_foam * 0.42, wake_foam), whitecap), 0.0, 0.88);
	// Warm golden-lit foam crest with cool indigo shadow depth
	vec3 foam_col = mix(vec3(0.34, 0.38, 0.48), vec3(0.96, 0.84, 0.72), 0.45 + 0.55 * max(dot(N, sun_n), 0.0));
	col = mix(col, foam_col, foam);

	float fog_f = 1.0 - exp(-pow(dist * u_fog_density, 2.0));
	// Warm atmospheric sun-scatter inside distance haze
	vec3 fog_tinted = u_fog_col + u_sun_col * pow(max(dot(-V, sun_n), 0.0), 4.0) * 0.18;
	col = mix(col, fog_tinted, clamp(fog_f, 0.0, 1.0));
	ALBEDO = col;
}
