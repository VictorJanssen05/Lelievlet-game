shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Paint on the steel tug Thor, in metres of the boat itself (no UVs needed).
// finish 0 = gloss enamel on welded plate, 1 = deck paint with grit, 2 = antifouling, 3 = vinyl cushion.
uniform vec3 tint : source_color = vec3(0.7);
uniform int finish = 0;
uniform float ruw = 0.30;
uniform float lak = 0.8;
varying vec3 lp;
varying vec3 ln;
varying float water_y;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float ruis(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	water_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 as = abs(ln);
	bool plat = as.y > max(as.x, as.z);
	vec2 p = plat ? lp.xz : (as.x > as.z ? lp.zy : lp.xy);
	float px = max(length(dFdx(p)), length(dFdy(p)));
	float fijn = 1.0 - smoothstep(0.0012, 0.005, px);   // details smaller than a pixel fade out
	float vlek = ruis(p * 2.3) * 0.6 + ruis(p * 7.0) * 0.4 - 0.5;
	vec3 c = tint;
	float r = ruw;
	float h = 0.0;
	float k = lak;
	if (finish == 0) {
		// Roller skin of the enamel, plates that are never quite flat, and welds every 1.5 m on the sides.
		h = 0.00006 * ruis(p * 260.0) * fijn + 0.0012 * ruis(p * 1.7);
		if (!plat && as.z > as.x) {
			float d = abs(fract(lp.x / 1.5 + 0.23) - 0.5) * 1.5;
			float las = 1.0 - smoothstep(0.002, 0.007, d);
			h += 0.0005 * las * fijn;
			// thin dirt streaks that rain leaves below the rail
			float streep = smoothstep(0.62, 0.95, ruis(vec2(lp.x * 26.0, lp.y * 1.3)));
			c *= 1.0 - 0.10 * streep;
			r += 0.10 * streep;
		}
		r += 0.06 * vlek;
	} else if (finish == 1) {
		float korrel = ruis(p * 420.0) * 0.6 + ruis(p * 900.0) * 0.4;
		h = 0.0006 * korrel * fijn;
		// walked on: greyer and smoother in patches
		float loop = smoothstep(0.05, 0.45, vlek + 0.25);
		c *= 0.93 + 0.09 * (korrel - 0.5) * fijn - 0.07 * loop;
		r += 0.10 * (korrel - 0.5) * fijn - 0.08 * loop;
	} else if (finish == 2) {
		// brushed on, with a green edge just under the waterline
		h = 0.0003 * ruis(p * vec2(18.0, 160.0)) * fijn;
		float rand = smoothstep(-0.16, -0.01, lp.y) * smoothstep(0.25, 0.75, ruis(p * vec2(9.0, 22.0)) + 0.2);
		c = mix(c * (0.94 + 0.16 * vlek), vec3(0.10, 0.13, 0.05), 0.55 * rand);
	} else {
		h = 0.0002 * ruis(p * 330.0) * fijn + 0.004 * ruis(p * 5.0);
		r += 0.12 * vlek;
	}
	float nat = 1.0 - smoothstep(0.01, 0.11, water_y + 0.05 * vlek);
	ALBEDO = c * (1.0 + 0.05 * vlek) * (1.0 - 0.14 * nat);
	ROUGHNESS = clamp(mix(r, 0.20, nat * 0.7), 0.10, 0.95);
	CLEARCOAT = mix(k, 0.7, nat * step(0.01, k + float(finish == 2)));
	CLEARCOAT_ROUGHNESS = 0.10;
	// bump from the height field; needs no tangents
	vec3 n = normalize(NORMAL);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 g = (r1 * dFdx(h) + r2 * dFdy(h)) * sign(det) / max(abs(det), 1e-10);
	NORMAL = normalize(n - g / max(1.0, length(g) * 2.5));
}
