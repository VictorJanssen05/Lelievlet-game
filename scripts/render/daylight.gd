extends RefCounted
## Shared lighting for free sailing and the two on-water lessons.
var atmosphere: Environment
var sky_mat: ShaderMaterial
var sun: DirectionalLight3D
var cloud_drift := Vector2.ZERO
var sky_tick := 0.1
var cloud_cover := 0.35


func _init(scene: Environment, light: DirectionalLight3D) -> void:
	atmosphere = scene
	sun = light
	sky_mat = atmosphere.sky.sky_material
	atmosphere.sky.process_mode = Sky.PROCESS_MODE_REALTIME


# Integrate advection so rotating the wind never teleports the cloud field.
# Limit sky radiance updates, also when the game runs at high frame rates.
func update(dt: float, env: EnvState, water_sys: WaterSystem) -> void:
	cloud_drift += env.wind_vec() * env.wind_speed * dt * 0.0021
	sky_tick += dt
	if sky_tick < 0.08:
		return
	var target := smoothstep(2.0, 12.0, env.wind_speed)
	cloud_cover = lerpf(cloud_cover, target, 1.0 - exp(-sky_tick * 0.55))
	sky_tick = 0.0
	sky_mat.set_shader_parameter("u_drift", cloud_drift)
	sky_mat.set_shader_parameter("u_cover", cloud_cover)
	var horizon := Color(0.69, 0.80, 0.87).lerp(Color(0.50, 0.58, 0.65), cloud_cover)
	atmosphere.fog_light_color = horizon.linear_to_srgb()
	atmosphere.ambient_light_energy = lerpf(0.78, 1.04, cloud_cover)
	sun.light_color = Color(1.0, 0.92, 0.81).lerp(Color(0.93, 0.96, 1.0), cloud_cover)
	sun.light_energy = lerpf(2.28, 0.63, cloud_cover)
	sun.shadow_blur = lerpf(1.05, 1.85, cloud_cover)
	var light := sun.light_color.srgb_to_linear() * (sun.light_energy / 2.28)
	for water in [water_sys.mat_inner, water_sys.mat_outer]:
		water.set_shader_parameter("u_cover", cloud_cover)
		water.set_shader_parameter("u_sun_col", Vector3(light.r, light.g, light.b))
