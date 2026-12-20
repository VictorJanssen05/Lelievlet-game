shader_type spatial;
render_mode cull_disabled;
// Vlag met drie banen die golft vanaf de mast (UV.x = 0).
uniform vec3 k0 : source_color;
uniform vec3 k1 : source_color;
uniform vec3 k2 : source_color;
uniform float breed = 1.8;
void vertex() {
	float u = UV.x;
	float f = u * 6.5 - TIME * 5.5;
	VERTEX.z += sin(f + UV.y * 1.2) * 0.11 * breed * u;
	VERTEX.y -= u * u * 0.10 * breed - cos(f * 0.7) * 0.015 * u;
	float h = cos(f + UV.y * 1.2) * 0.65 * u;
	NORMAL = normalize(vec3(-h, 0.0, 1.0));
}
void fragment() {
	vec3 c = UV.y < 0.3333 ? k0 : (UV.y < 0.6667 ? k1 : k2);
	ALBEDO = c * 0.85;
	BACKLIGHT = c * 0.45;
	ROUGHNESS = 0.85;
	SPECULAR = 0.1;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
