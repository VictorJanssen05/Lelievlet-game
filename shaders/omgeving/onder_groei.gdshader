shader_type spatial;
// Varens, brandnetels, hoog gras en lage struiken onder de bomen (OnderGroei): kaartjes met een plant erop.
// UV2.x = hoogte in de plant (0..1), COLOR = tint per plant.
render_mode cull_disabled, world_vertex_coords, alpha_to_coverage;
#include "res://shaders/terrein/bos_wind.gdshaderinc"
global uniform float natuur_goud;      // 1 = golden hour (Daylight)
uniform sampler2D t_plant : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float ver = 1000.0;            // m, hier zakt het weg in de grond in plaats van opeens te verdwijnen
uniform float slap = 0.2;              // hoe ver de top meegaat met de wind
varying float v_h;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	v_h = UV2.x;
	VERTEX.y = mix(o.y - 0.05, VERTEX.y, 1.0 - smoothstep(ver * 0.75, ver, distance(o.xz, CAMERA_POSITION_WORLD.xz)));
	float t = natuur_wind.w;
	float a = dot(o.xz, vec2(1.7, 2.3)) + UV.x * 9.0;
	float duw = natuur_wind.z * slap * v_h * max(VERTEX.y - o.y, 0.0);
	VERTEX.xz += natuur_wind.xy * duw * (0.3 + bos_vlaag(o.xz) + 0.3 * sin(t * 2.6 + a));
	VERTEX.xz += vec2(-natuur_wind.y, natuur_wind.x) * duw * 0.4 * sin(t * 3.7 + a * 1.3);
	// als bolletje belicht, niet als losse kaartjes
	NORMAL = normalize(vec3(0.0, 0.8, 0.0) + (VERTEX - o) * vec3(0.5, 0.2, 0.5) + NORMAL * 0.15);
}

void fragment() {
	vec4 t = texture(t_plant, UV);
	float ao = mix(0.30, 1.0, smoothstep(0.0, 0.65, v_h));
	vec3 c = t.rgb * COLOR.rgb * 0.78 * mix(vec3(1.0), vec3(1.2, 0.98, 0.75), natuur_goud);
	ALBEDO = c * mix(0.6, 1.0, ao);
	BACKLIGHT = c * vec3(0.95, 1.0, 0.45) * ao * 0.6;
	AO = ao;
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = 0.8;
	SPECULAR = 0.12;
	vec2 px = UV * vec2(textureSize(t_plant, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = clamp(t.a * (1.0 + lod * 0.2), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = px;
	// beide kanten hetzelfde licht
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
