shader_type spatial;
// Gras, riet, bloemen en lis van de natuurproef. Hoekpuntkleur * kleur per pol; UV.y = hoogte langs de spriet (0..1).
// INSTANCE_CUSTOM: x = toeval, y = extra buiging
render_mode cull_disabled, world_vertex_coords;
uniform float zwaai = 0.10;
uniform vec2 wind = vec2(0.8, 0.45);
uniform float door = 0.8;
uniform float ao_voet = 0.35;
varying float v_t;
varying vec3 v_kl;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	v_t = UV.y;
	float vlaag = 0.5 + 0.5 * sin(TIME * 1.1 - dot(o.xz, wind) * 0.35 + sin(o.x * 0.21) * 1.7);
	float tril = sin(TIME * 4.2 + o.x * 5.0 + o.z * 3.0 + UV.x * 6.0) * 0.25;
	float hoog = max(VERTEX.y - o.y, 0.0);
	vec2 duw = wind * (0.35 + vlaag + tril) * zwaai * hoog * UV.y;
	VERTEX.xz += duw;
	VERTEX.y -= length(duw) * 0.3;
	v_kl = COLOR.rgb;
}
void fragment() {
	vec3 c = v_kl * mix(ao_voet, 1.0, smoothstep(0.0, 0.55, v_t));
	ALBEDO = c;
	BACKLIGHT = c * vec3(1.0, 1.0, 0.55) * door * v_t;
	ROUGHNESS = 0.75;
	SPECULAR = 0.12;
	AO = mix(ao_voet, 1.0, v_t);
	AO_LIGHT_AFFECT = 0.3;
}
