shader_type spatial;
// Gras, riet, bloemen en lis langs de oever (OeverGroen). Hoekpuntkleur * kleur per pol; UV.y = hoogte langs de spriet (0..1).
// UV2.x: 1 = deze kleur verandert mee met het tijdstip.
global uniform float natuur_goud;      // 1 = golden hour (Daylight)
uniform vec3 goud_kleur = vec3(1.0);   // hierheen verkleurt het bij golden hour
uniform float ver = 1000.0;            // m, hier zakt het weg in de grond in plaats van opeens te verdwijnen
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
	VERTEX.y = mix(o.y - 0.05, VERTEX.y, 1.0 - smoothstep(ver * 0.78, ver, distance(o.xz, CAMERA_POSITION_WORLD.xz)));
	float vlaag = 0.5 + 0.5 * sin(TIME * 1.1 - dot(o.xz, wind) * 0.35 + sin(o.x * 0.21) * 1.7);
	float tril = sin(TIME * 4.2 + o.x * 5.0 + o.z * 3.0 + UV.x * 6.0) * 0.25;
	float hoog = max(VERTEX.y - o.y, 0.0);
	vec2 duw = wind * (0.35 + vlaag + tril) * zwaai * hoog * UV.y;
	VERTEX.xz += duw;
	VERTEX.y -= length(duw) * 0.3;
	v_kl = COLOR.rgb * mix(vec3(1.0), goud_kleur, natuur_goud * UV2.x);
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
