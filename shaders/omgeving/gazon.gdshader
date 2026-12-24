shader_type spatial;
// Kort gras op de grasvelden om je heen (OnderGroei). UV.y = hoogte langs de spriet, COLOR = tint per lapje x per spriet.
render_mode cull_disabled, world_vertex_coords;
#include "res://shaders/terrein/bos_wind.gdshaderinc"
global uniform float natuur_goud;      // 1 = golden hour (Daylight)
uniform float ver = 45.0;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec2 p = VERTEX.xz;
	VERTEX.y = mix(o.y - 0.02, VERTEX.y, 1.0 - smoothstep(ver * 0.6, ver, distance(p, CAMERA_POSITION_WORLD.xz)));
	VERTEX.xz += natuur_wind.xy * natuur_wind.z * UV.y * UV.y * 0.022 * (0.4 + bos_vlaag(p) + 0.4 * sin(natuur_wind.w * 3.0 + p.x * 3.0 + p.y * 2.0));
	NORMAL = vec3(0.0, 1.0, 0.0);
	COLOR.rgb *= mix(vec3(1.0), vec3(1.28, 0.92, 1.20), natuur_goud);
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(0.55, 1.25, UV.y);
	BACKLIGHT = COLOR.rgb * vec3(0.9, 1.0, 0.4) * 0.5 * UV.y;
	ROUGHNESS = 0.9;
	SPECULAR = 0.08;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
