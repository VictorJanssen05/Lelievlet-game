shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// Elke spriet is echt geometrie. VERTEX = voet, UV = (kant, hoogte), UV2 = (volgnummer, lengte), COLOR = (richting, buiging, breedte, tint)
uniform sampler2D t_mask : repeat_disable, filter_linear;
uniform sampler2D t_ruis : repeat_enable, filter_linear_mipmap;
uniform vec4 gebied = vec4(-38.0, -2.0, 20.0, 20.0);
uniform float dicht = 1.0;     // aandeel sprieten t.o.v. de volle mesh, per kwaliteitsniveau
global uniform mat4 terrein_inv;
uniform float hoogte = 0.043;
uniform float breed = 0.00175;
uniform vec2 wind = vec2(0.8, 0.35);
varying vec3 v_face; varying vec3 v_side; varying vec4 v_k; varying vec3 v_w; varying float v_t; varying float v_u; varying float v_d;
void vertex() {
	vec3 b = VERTEX;
	float t = UV.y;
	vec2 lok = (terrein_inv * vec4(b, 1.0)).xz;
	float mask = texture(t_mask, (lok - gebied.xy) / gebied.zw).r;
	float n1 = textureLod(t_ruis, b.xz * 0.11, 0.0).r;
	float n2 = textureLod(t_ruis, b.xz * 0.55 + 0.37, 0.0).r;
	float d = distance(b, CAMERA_POSITION_WORLD);
	float f = mix(1.0, 0.40, smoothstep(1.4, 3.8, d));
	f = mix(f, 0.14, smoothstep(6.0, 11.5, d));
	float aan = 1.0 - smoothstep(f - 0.07, f, UV2.x);
	float dun = smoothstep(0.34, 0.50, n2 + (mask - 0.5) * 0.9 + 0.16);
	float in_gras = smoothstep(0.42, 0.58, mask + (UV2.x - 0.5) * 0.22) * mix(0.62, 1.0, dun);
	float rand = 1.0 + 0.75 * (1.0 - smoothstep(0.5, 0.75, mask));
	float h = hoogte * mix(0.55, 1.45, UV2.y * UV2.y) * mix(0.65, 1.5, n1) * rand * in_gras * aan;
	float a = COLOR.r * 6.2831853;
	vec2 dir = vec2(cos(a), sin(a));
	float bocht = mix(0.15, 1.0, COLOR.g);
	vec2 wd = normalize(wind);
	float vlaag = textureLod(t_ruis, b.xz * 0.06 - wd * TIME * 0.11, 0.0).r;
	float tril = sin(TIME * 5.0 + b.x * 9.0 + b.z * 7.0 + COLOR.r * 6.0) * 0.07;
	vec2 duw = wd * (smoothstep(0.35, 0.8, vlaag) * 0.6 + tril);
	vec2 hor = (dir * bocht + duw) * t * t;
	vec3 s = vec3(-dir.y, 0.0, dir.x);
	float dikte = breed * mix(0.6, 1.4, COLOR.b) * pow(1.0 / (f * dicht), 0.85) * (1.0 + d * 0.05);
	dikte *= (1.0 - t * t * 0.94) * step(0.004, h);
	vec3 p = b + vec3(hor.x * h, h * t * (1.0 - 0.30 * bocht * t), hor.y * h) + s * UV.x * dikte;
	vec3 tang = normalize(vec3(2.0 * hor.x / max(t, 0.05), 1.0, 2.0 * hor.y / max(t, 0.05)));
	VERTEX = p;
	v_face = normalize(cross(s, tang)); v_side = s * UV.x; v_w = p; v_t = t; v_u = UV.x; v_d = d;
	v_k = vec4(n1, n2, COLOR.a, vlaag);
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec3 V = normalize(CAMERA_POSITION_WORLD - v_w);
	vec3 f = v_face * sign(dot(v_face, V) + 1e-4);
	vec3 n = normalize(f * 0.42 + vec3(0.0, 0.85, 0.0) + v_side * 0.30);
	vec3 fris = vec3(0.092, 0.170, 0.020);
	vec3 geel = vec3(0.180, 0.215, 0.042);
	vec3 diep = vec3(0.050, 0.112, 0.016);
	vec3 c = mix(diep, fris, smoothstep(0.25, 0.65, v_k.x));
	c = mix(c, geel, smoothstep(0.45, 0.85, v_k.y) * 0.45 + 0.20 * v_k.z * v_k.z);
	c = mix(c, vec3(0.36, 0.28, 0.13), step(0.965, v_k.z) * 0.7);
	c *= mix(0.30, 1.30, smoothstep(0.0, 0.9, v_t));
	// nerf en vouw van de spriet, alleen dichtbij zichtbaar
	float nabij = 1.0 - smoothstep(0.8, 2.5, v_d);
	c *= 1.0 + nabij * (0.22 * smoothstep(0.25, 0.0, abs(v_u)) - 0.14 * step(0.0, v_u) + 0.10 * sin(v_u * 22.0));
	// grotere vlekken: frisse, droge en donkere plekken in het veld
	c *= mix(0.72, 1.22, smoothstep(0.3, 0.7, v_k.y));
	c = mix(c, c * 1.25 + vec3(0.02, 0.018, 0.0), smoothstep(0.75, 1.0, v_t) * 0.6);
	ALBEDO = c;
	BACKLIGHT = c * vec3(0.95, 1.05, 0.45) * 1.0 * v_t;
	ROUGHNESS = 0.72; SPECULAR = 0.10;
	AO = mix(0.30, 1.0, v_t); AO_LIGHT_AFFECT = 0.45;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
