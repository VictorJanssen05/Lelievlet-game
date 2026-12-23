shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Metres on the inflated tube or object-local coordinates on moulded parts.
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 bow_color : source_color = vec4(1.0);
uniform int finish = 0; // 0 coated cloth, 1 gelcoat, 2 diamond tread, 3 rub rail, 4 moulded plastic
uniform float dry_roughness = 0.48;
varying vec3 local_p;
varying vec3 local_n;
varying float water_y;
global uniform float waterpeil;      // m, het water waar je nu op vaart (WaterSystem); 0 op de plas

float grain(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(i), grain(i + vec2(1.0, 0.0)), f.x),
		mix(grain(i + vec2(0.0, 1.0)), grain(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	local_p = VERTEX;
	local_n = NORMAL;
	water_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - waterpeil;
}

void fragment() {
	vec3 axis = abs(local_n);
	vec2 p = axis.y > max(axis.x, axis.z) ? local_p.xz : (axis.x > axis.z ? local_p.zy : local_p.xy);
	if (finish == 0 || finish == 3) {
		p = UV;
	}
	float pixel = max(length(dFdx(p)), length(dFdy(p)));
	float stain = noise2d(p * 8.0) - 0.5;
	float pores = (noise2d(p * 370.0) - 0.5) * (1.0 - smoothstep(0.001, 0.004, pixel));
	vec3 base = tint.rgb;
	float rough = dry_roughness + 0.08 * stain + 0.09 * pores;
	float height = 0.00015 * pores;
	if (finish == 0) {
		// Printed diagonal stripes and narrow heat-welded overlaps, continuous across the rings.
		float s = p.x + 0.2 * sin(p.y / 0.22);
		float edge = min(max(0.62 - s, s - 0.92), 1.42 - s);
		float aa = max(0.0005, 0.55 * fwidth(edge));
		base = mix(bow_color.rgb, base, smoothstep(-aa, aa, edge));
		float seam = 1.0 - smoothstep(0.004, 0.006 + aa, abs(edge));
		float lip = 1.0 - smoothstep(0.0004, 0.0018 + aa, abs(abs(edge) - 0.005));
		float weave = sin(3141.59265 * p.x) * sin(3141.59265 * p.y);
		weave *= 1.0 - smoothstep(0.00045, 0.0012, pixel);
		height += 0.00052 * seam + 0.00006 * weave;
		rough += 0.035 * weave - 0.09 * seam;
		base *= 1.0 - 0.16 * lip + 0.045 * seam + 0.03 * weave;
	} else if (finish == 2) {
		vec2 grid = vec2(p.x + p.y, p.x - p.y) / 0.015;
		vec2 cell = abs(fract(grid) - 0.5);
		float pad = (1.0 - smoothstep(0.30, 0.47, max(cell.x, cell.y))) * (1.0 - smoothstep(0.003, 0.009, pixel));
		height += 0.00085 * pad;
		base *= 0.85 + 0.22 * pad;
	} else if (finish == 3) {
		float scuff = smoothstep(0.60, 0.86, noise2d(p * vec2(9.0, 210.0))) * (1.0 - smoothstep(0.002, 0.009, pixel));
		base *= 1.0 + 0.22 * scuff;
		rough += 0.14 * scuff;
	} else if (finish == 1) {
		height *= 0.16;
		CLEARCOAT = 0.62;
		CLEARCOAT_ROUGHNESS = 0.22;
	}
	// A damp lower edge with a broken drying line. Surface gradients need no mesh tangents.
	float wet = 1.0 - smoothstep(0.01, 0.105, water_y + 0.055 * stain);
	ALBEDO = base * (1.0 + 0.055 * stain + 0.04 * pores) * (1.0 - 0.13 * wet);
	ROUGHNESS = clamp(mix(rough, 0.19, wet * 0.82), 0.12, 0.95);
	vec3 n = normalize(NORMAL);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 grad = (r1 * dFdx(height) + r2 * dFdy(height)) * sign(det) / max(abs(det), 1e-10);
	NORMAL = normalize(n - grad / max(1.0, length(grad) * 2.5));
}
