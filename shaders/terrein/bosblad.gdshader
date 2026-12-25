shader_type spatial;
// Losse bladeren van de volledige bosbomen (TreeGen Studio), zie BosDichtbij.
// COLOR: r = licht in de kroon, g = toeval per blad, b = hoe los het blad zit
render_mode cull_disabled, alpha_to_coverage;
#include "res://shaders/terrein/bos_overgang.gdshaderinc"
#include "res://shaders/terrein/bos_wind.gdshaderinc"
global uniform float natuur_goud;      // 1 = golden hour (Daylight)
uniform sampler2D t_blad : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform int modus = 0;            // 1 = kleur en 2 = vorm voor de foto's van de verre bomen (tools/foto_bomen.gd)
uniform float wind = 1.0;
uniform float kroon = 8.0;         // hoogte van het midden van de kroon in het model
instance uniform vec3 tint = vec3(1.0);      // in een MultiMesh (OnderGroei) staat de tint in INSTANCE_CUSTOM.w
varying flat vec3 v_tint;
varying flat vec3 v_voet;      // waar de boom staat
varying vec3 v_uit;
varying vec3 v_n;
varying vec3 v_k;

void vertex() {
	v_voet = MODEL_MATRIX[3].xyz;
	v_k = COLOR.rgb;
	v_tint = INSTANCE_CUSTOM.w > 0.0 ? vec3(INSTANCE_CUSTOM.w) : tint;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_uit = normalize((w - v_voet - MODEL_MATRIX[1].xyz * kroon) * vec3(1.0, 0.8, 1.0));
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (wind > 0.0) {
		// de boom buigt, de takken veren en elk blad trilt in zijn eigen tempo
		float t = natuur_wind.w;
		float a = v_k.g * TAU;
		float tak = dot(floor(w * 0.7), vec3(1.7, 2.9, 2.3));
		float kracht = natuur_wind.z * (0.35 + 0.9 * bos_vlaag(v_voet.xz));
		w += bos_buig(v_voet.xz, max(w.y - v_voet.y, 0.0));
		w += kracht * 0.05 * vec3(sin(t * 1.9 + tak), 0.7 * sin(t * 2.3 + tak * 1.3), cos(t * 1.7 + tak));
		w += v_n * kracht * 0.05 * (0.3 + v_k.b) * sin(t * 6.5 + a);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	}
}

void fragment() {
	if (modus == 0 && !IN_SHADOW_PASS && distance(CAMERA_POSITION_WORLD, u_oog) < 0.5 && bos_patroon(FRAGCOORD.xy) < bos_ver(v_voet)) {
		discard;
	}
	vec4 t = texture(t_blad, UV);
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 n = normalize(v_n) * sign(dot(v_n, V) + 1e-4);
	n = normalize(v_uit * 0.6 + n * 0.6);
	vec3 c = t.rgb * mix(0.45, 1.15, smoothstep(0.2, 0.9, v_k.r)) * v_tint * mix(vec3(0.84, 0.90, 0.92), vec3(1.10, 1.05, 0.96), v_k.g);
	if (modus == 0) {
		c = blad_kleur(c) * mix(vec3(1.0), vec3(1.16, 0.98, 0.78), natuur_goud);
	}
	ALBEDO = c;
	BACKLIGHT = c * vec3(0.78, 1.0, 0.42) * 0.6;
	ROUGHNESS = 0.62;
	SPECULAR = 0.2;
	vec2 px = UV * vec2(textureSize(t_blad, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = clamp(t.a * (1.0 + lod * 0.25), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = px;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	if (modus == 1) {
		ALBEDO = c;
	} else if (modus == 2) {
		ALBEDO = vec3(NORMAL.xy * 0.5 + 0.5, smoothstep(0.2, 0.9, v_k.r));
	}
}
