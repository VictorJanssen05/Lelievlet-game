shader_type spatial;
// Een boom als kaartje, zie Bos (scripts/world/terrein/bos.gd). Lagen: per soort u_hoeken foto's rondom.
// INSTANCE_CUSTOM: x = soort, y = draaiing (0..1), z = hoe diep in het bos (onderkant donkerder)
render_mode cull_disabled, world_vertex_coords, alpha_to_coverage;
#include "res://shaders/terrein/bos_overgang.gdshaderinc"

// het kaartje staat altijd recht naar de camera: anisotroop filteren kost dan alleen tijd
uniform sampler2DArray t_kleur : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2DArray t_vorm : source_color, repeat_disable, filter_linear_mipmap;
uniform int u_hoeken = 8;
uniform vec2 u_rand[64];        // per soort de 8 hoekpunten van het kaartje, strak om de boom (maten.json)
global uniform float natuur_goud;      // 1 = golden hour (Daylight)
uniform float u_amount = 0.0;
uniform float u_sway_t = 0.0;

varying flat vec3 v_lagen;      // eerste foto, tweede foto, menging
varying flat vec3 v_r;
varying flat vec3 v_u;
varying flat vec3 v_f;
varying float v_donker;
varying flat vec3 v_voet;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	v_voet = o;
	UV = u_rand[int(INSTANCE_CUSTOM.x + 0.5) * 8 + VERTEX_ID];
	float b = length(MODEL_MATRIX[0].xyz);
	float h = length(MODEL_MATRIX[1].xyz);
	vec2 q = vec2(UV.x - 0.5, 1.0 - UV.y);
	vec3 oog = CAMERA_POSITION_WORLD - o;
	vec2 plat = normalize(oog.xz + vec2(1e-4, 0.0));
	v_r = vec3(plat.y, 0.0, -plat.x);
	// van bovenaf (tactiekbord) leunt het kaartje achterover, anders zie je alleen een streep
	float op = clamp(atan(oog.y - h * 0.5, length(oog.xz)) - 0.25, 0.0, 1.2);
	v_u = vec3(-plat.x * sin(op), cos(op), -plat.y * sin(op));
	v_f = cross(v_r, v_u);

	float n = float(u_hoeken);
	float stand = fract(INSTANCE_CUSTOM.y - atan(plat.x, plat.y) / TAU) * n;
	float eerste = floor(stand);
	float laag = floor(INSTANCE_CUSTOM.x + 0.5) * n;
	v_lagen = vec3(laag + mod(eerste, n), laag + mod(eerste + 1.0, n), smoothstep(0.3, 0.7, stand - eerste));
	// recht evenredig met de hoogte: dan maakt het niet uit waar de hoekpunten van het kaartje liggen
	v_donker = mix(1.0, 0.38, (1.0 - q.y) * mix(0.45, 1.0, INSTANCE_CUSTOM.z));

	float zwaai = sin(u_sway_t * 1.3 + o.x * 0.13 + o.z * 0.09) * u_amount * h * q.y;
	// Small irregular lean, projected from a fixed world direction.
	vec2 lean = vec2(cos(INSTANCE_CUSTOM.y * TAU), sin(INSTANCE_CUSTOM.y * TAU));
	float skew = dot(v_r.xz, lean) * h * 0.043 * q.y;
	VERTEX = o + v_r * (q.x * b + zwaai + skew) + v_u * q.y * h;
	NORMAL = v_f;
	// hier staat al een volledige boom: het (schermgrote) kaartje helemaal niet tekenen
	if (distance(CAMERA_POSITION_WORLD, u_oog) < 0.5 && bos_ver(o) <= 0.0) {
		VERTEX = o;
	}
}

void fragment() {
	// dichtbij staat hier een volledige boom (BosDichtbij); de spiegelcamera van het water ziet alleen kaartjes
	if (distance(CAMERA_POSITION_WORLD, u_oog) < 0.5 && bos_patroon(FRAGCOORD.xy) >= bos_ver(v_voet)) {
		discard;
	}
	// Break up identical crown outlines without moving the base of the trunk.
	vec2 seed = fract(v_voet.xz * vec2(0.237,0.419));
	float crown = 1.0 - smoothstep(0.42, 0.84, UV.y);
	vec2 uv = UV + crown * vec2(0.013,0.010) * sin(UV.yx * vec2(18.0,13.0) + TAU * seed);
	uv = clamp(uv,vec2(0.001),vec2(0.999));
	// meestal telt maar een van de twee foto's mee; de andere dan niet opzoeken
	vec2 uv_dx = dFdx(uv);
	vec2 uv_dy = dFdy(uv);
	float laag = v_lagen.z < 0.5 ? v_lagen.x : v_lagen.y;
	vec4 k = textureGrad(t_kleur, vec3(uv, laag), uv_dx, uv_dy);
	vec3 vorm = textureGrad(t_vorm, vec3(uv, laag), uv_dx, uv_dy).rgb;
	if (v_lagen.z > 0.0 && v_lagen.z < 1.0) {
		float ander = v_lagen.z < 0.5 ? v_lagen.y : v_lagen.x;
		float deel = min(v_lagen.z, 1.0 - v_lagen.z);
		k = mix(k, textureGrad(t_kleur, vec3(uv, ander), uv_dx, uv_dy), deel);
		vorm = mix(vorm, textureGrad(t_vorm, vec3(uv, ander), uv_dx, uv_dy).rgb, deel);
	}
	// kleinere foto's in de verte hebben minder dekking: bijvullen, anders worden kronen kaal
	vec2 px = UV * vec2(textureSize(t_kleur, 0).xy);
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = clamp(k.a * (1.0 + lod * 0.28), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = px;

	vec2 xy = vorm.rg * 2.0 - 1.0;
	vec3 w = v_r * xy.x + v_u * xy.y + v_f * sqrt(max(0.05, 1.0 - dot(xy, xy)));
	float ao = mix(0.42, 1.0, smoothstep(0.25, 1.0, vorm.b)) * v_donker;
	float depth = smoothstep(0.1, 0.9, vorm.b);
	vec3 leaf = mix(vec3(0.79,0.88,0.96),vec3(1.09,1.04,0.88),depth);
	float gem = dot(COLOR.rgb, vec3(0.3333));      // de felste gele en bruine bomen rustiger, zie ook BosDichtbij
	vec3 c = k.rgb * mix(COLOR.rgb, gem * vec3(1.0, 1.03, 0.85), 0.55) * ao * 0.98 * mix(vec3(0.82, 0.80, 0.86), vec3(1.02, 0.88, 0.76), natuur_goud) * mix(vec3(1.0),leaf,crown);
	ALBEDO = c * mix(vec3(1.09, 1.05, 0.95), vec3(0.77, 0.86, 0.94), UV.y);
	BACKLIGHT = c * vec3(0.87, 1.0, 0.52) * 0.38;
	AO = ao;
	ROUGHNESS = 0.85;
	SPECULAR = 0.1;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(w), 0.0)).xyz);
}
