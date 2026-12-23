extends RefCounted
## Shared lighting for free sailing and the two on-water lessons.
var atmosphere: Environment
var sky_mat: ShaderMaterial
var sun: DirectionalLight3D
var cloud_drift := Vector2.ZERO
var sky_tick := 0.1
var cloud_cover := 0.35
var golden_menu := false
var period := -1
var direction := Vector3.ZERO

const HEIGHTS := [27.0, 10.0, 2.5, 23.0]
const HORIZON := [Color(0.69,0.80,0.87), Color(1.26,0.59,0.14), Color(0.34,0.15,0.19), Color(0.043,0.063,0.105)]
const TINT := [Color(1.0,0.92,0.81), Color(1.0,0.68,0.32), Color(1.0,0.53,0.38), Color(0.61,0.76,1.0)]
const ENERGY := [3.3, 4.1, 0.43, 0.28]
## Kleur van riet, gras en blad: 0 = zomers groen, 1 = goud (global shader parameter natuur_goud)
const GOUD := [0.0, 1.0, 0.5, 0.0]
const AVOND := [0.0, 0.12, 0.75, 1.0]
const AMBIENT := [0.78, 1.07, 1.22, 1.54]


static func light_direction(index: int) -> Vector3:
	var az := deg_to_rad(218.0)
	var el := deg_to_rad(HEIGHTS[index])
	return Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el)).normalized()



func _init(scene: Environment, light: DirectionalLight3D) -> void:
	atmosphere = scene
	sun = light
	sky_mat = atmosphere.sky.sky_material
	atmosphere.sky.process_mode = Sky.PROCESS_MODE_REALTIME


# Integrate advection so rotating the wind never teleports the cloud field.
# Limit sky radiance updates, also when the game runs at high frame rates.
func update(dt: float, env: EnvState, water_sys: WaterSystem, fixed_period := -1) -> void:
	cloud_drift += env.wind_vec() * env.wind_speed * dt * 0.0021
	sky_tick += dt
	var choice := fixed_period if fixed_period >= 0 else int(Grafisch.wil("tijdstip"))
	if sky_tick < 0.08 and choice == period:
		return
	var target := smoothstep(4.0, 13.0, env.wind_speed)
	if golden_menu:
		target *= 0.72
	cloud_cover = lerpf(cloud_cover, target, 1.0 - exp(-sky_tick * 0.55))
	sky_tick = 0.0
	sky_mat.set_shader_parameter("u_drift", cloud_drift)
	sky_mat.set_shader_parameter("u_cover", cloud_cover)
	period = choice
	if Omgeving.gevel_mat != null:      # lampen achter de ramen
		Omgeving.gevel_mat.set_shader_parameter("u_avond", AVOND[period])
		if Sier.raam_mat != null:
			Sier.raam_mat.set_shader_parameter("u_avond", AVOND[period])
		if Iconen.mat != null:      # schijnwerpers op de bruggen en de Euromast
			Iconen.mat.set_shader_parameter("u_avond", AVOND[period])
			Iconen.tui_mat.set_shader_parameter("u_avond", AVOND[period])
		if Omgeving.lamp_mat != null:
			Omgeving.lamp_mat.emission_energy_multiplier = 6.0 * AVOND[period] if period >= 2 else 0.0
	RenderingServer.global_shader_parameter_set("natuur_goud", 1.0 if golden_menu else GOUD[period])
	direction = light_direction(period)
	var horizon: Color = Color(1.26, 0.59, 0.14) if golden_menu else HORIZON[period]
	horizon = horizon.lerp(Color(0.50, 0.58, 0.65) * horizon.v, cloud_cover * 0.64)
	atmosphere.fog_light_color = horizon.linear_to_srgb()
	atmosphere.volumetric_fog_emission = horizon * 0.05
	atmosphere.ambient_light_energy = AMBIENT[period] * (1.0 + 0.33 * cloud_cover)
	var tint: Color = Color(1.0, 0.68, 0.32) if golden_menu else TINT[period]
	sun.light_color = tint.lerp(Color(0.93, 0.96, 1.0), cloud_cover * 0.46)
	sun.light_energy = (2.8 if golden_menu else ENERGY[period]) * (1.0 - 0.72 * cloud_cover)
	sun.shadow_blur = lerpf(1.05, 1.85, cloud_cover)
	var light := sun.light_color.srgb_to_linear() * (sun.light_energy / 2.28)
	for mat in [sky_mat, water_sys.mat_inner, water_sys.mat_outer]:
		mat.set_shader_parameter("u_sun", direction)
		mat.set_shader_parameter("u_period", period)
		mat.set_shader_parameter("u_horizon", Vector3(horizon.r, horizon.g, horizon.b))
		if mat != sky_mat:
			mat.set_shader_parameter("u_cover", cloud_cover)
			mat.set_shader_parameter("u_sun_col", Vector3(light.r, light.g, light.b))
