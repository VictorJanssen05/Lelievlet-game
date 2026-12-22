extends Node3D
## Eigen vaart op de plas. Geen spelerinvoer, multiplayer, HUD of opgeslagen spelstatus.
const Daylight := preload("res://scripts/render/daylight.gd")
const COURSE := deg_to_rad(108.0)
const STEP := 1.0 / 60.0
const START := Vector3(-175, 0, -75)
const LEG := 375.0
var env := EnvState.new()
var lake := LakeData.new()
var phys := BoatPhysics.new()
var water := WaterSystem.new()
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var light: Daylight
var builder: BoatBuilder
var boat: Dictionary
var opacity := 0.0
var trim := {"sheet": 0.16, "jib_sheet": 0.21, "crew_count": 3, "auto_hike": true,
	"board": 1.0, "main_hoist": 1.0, "jib_hoist": 1.0, "jib_mode": "normal",
	"piekeval": 0.55, "outhaul": 0.5, "jib_lead": 0.45, "player": 0.0,
	"rudder": 0.0, "crew_trim_x": 0.0, "crew_hike_z": 0.0, "bailing": false,
	"touch_rudder": false, "touch_rudder_val": 0.0}


const Laadscherm := preload("res://scripts/ui/laadscherm.gd")


func bouw(laden: Laadscherm) -> void:
	GolfSporen.laad_vast()
	add_child(camera)
	add_child(sun)
	add_child(water)
	camera.far = 12000
	camera.fov = 42
	camera.current = true
	var scene := Environment.new()
	var sky := ShaderMaterial.new()
	sky.shader = load("res://shaders/sky.gdshader")
	scene.sky = Sky.new()
	scene.sky.sky_material = sky
	scene.sky.radiance_size = Sky.RADIANCE_SIZE_128
	scene.background_mode = Environment.BG_SKY
	scene.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	scene.ambient_light_sky_contribution = 0.86
	scene.tonemap_mode = Environment.TONE_MAPPER_AGX
	scene.tonemap_exposure = 0.92
	scene.fog_enabled = true
	# Houd het tegenlicht op het water en laat de skyline door de luchtlaag heen zichtbaar.
	scene.fog_density = 0.00012
	scene.fog_light_energy = 0.46
	scene.fog_sun_scatter = 0.012
	scene.adjustment_enabled = true
	scene.adjustment_saturation = 1.16
	scene.adjustment_contrast = 1.045
	scene.fog_sky_affect = 0.0
	get_viewport().world_3d.environment = scene
	sun.shadow_enabled = bool(Grafisch.wil("schaduwen"))
	sun.directional_shadow_max_distance = 30
	light = Daylight.new(scene, sun)
	light.golden_menu = true
	var dir := Daylight.light_direction(1)
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	builder = BoatBuilder.new(model, dir)
	await Laadscherm.adem()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	phys.reset_state(START.x, START.z, COURSE)
	phys.u = 2.45
	await laden.stap(2, 10, "Kralingse Plas inladen")
	lake.load_from_file("res://data/plas.json")
	env.wind_base_from = COURSE + deg_to_rad(54)
	env.wind_from = env.wind_base_from
	env.amp_scale_cb = lake.amp_scale
	env.shelter_cb = lake.shelter_at
	env.fetch_cb = lake.fetch_at
	env.golf_map_cb = lake.update_golfgroei
	env.golf_at_cb = lake.golf_at
	lake.rebuild_fetch(env.wind_base_from)
	env.rebuild_waves()
	await laden.stap(3, 10, "Water en golven voorbereiden")
	water.setup(env, lake, dir, Color.WHITE)
	schedule_water(false)
	var hull := HullInterior.new()
	if hull.build(phys.hydro.vol):
		water.set_hull(hull)
	await laden.stap(4, 10, "Vlet optuigen")
	BoatBuilder.vis_model()
	await Laadscherm.adem()
	var opts := {"logo": true, "crew": true, "fsi": true, "helm_look": SailorStore.load_look()}
	opts.merge(Vloot.opties(Vloot.gekozen()), true)
	boat = builder.build_lelievlet(opts)
	add_child(boat.group)
	await Laadscherm.adem()
	await laden.stap(5, 10, "Oevers opbouwen")
	var shore := WorldBuilder.new()
	add_child(shore)
	await Laadscherm.adem()
	await shore.build_all(env, lake, builder, true, laden.stap.bind(6, 10, "Bomen en gebouwen plaatsen"))


func schedule_water(draw: bool) -> void:
	var mode := SubViewport.UPDATE_ONCE if draw else SubViewport.UPDATE_DISABLED
	for vp in water.boat_waves.get_children():
		if vp is SubViewport:
			vp.render_target_update_mode = mode
	water.refl_vp.render_target_update_mode = mode if Grafisch.wil("waterspiegel") else SubViewport.UPDATE_DISABLED


func advance(dt: float) -> void:
	# De schipper houdt koers. De bestaande solver verzorgt zeildruk, helling en beweging.
	for i in roundi(dt / STEP):
		phys.yaw = PI * 0.5 - COURSE
		phys.r = 0.0
		phys.step(trim, env, lake, STEP)
		env.sim_time += STEP
	if phys.pos.x - START.x >= LEG or lake.land_sdf(phys.pos.x, phys.pos.z) > -25.0:
		phys.pos.x = START.x
		phys.pos.z = START.z
		water.clear_wake()
	var t := env.sim_time
	opacity = smoothstep(0.0, 2.5, LEG - (phys.pos.x - START.x))
	if t > 2.0:
		opacity *= smoothstep(0.0, 2.5, phys.pos.x - START.x)
	boat.group.transform = phys.get_boat_transform()
	light.update(dt, env, water, 1)
	builder.set_sun_direction(light.direction)
	builder.pose_boat_fsi(boat.parts, phys, t, false, false)
	sun.look_at_from_position(phys.pos + light.direction * 40, phys.pos, Vector3.UP)
	# De camera vaart aan lij mee, schuin voor de boeg. De boeg wijst naar schermlinks.
	var a := deg_to_rad(54.0 + 3.0 * sin(t * 0.115))
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var distance := (11.7 + 0.45 * cos(t * 0.17)) * maxf(1.0, 0.94 / aspect)
	var target := Vector3(phys.pos.x, 2.74, phys.pos.z)
	var eye := target + Vector3(sin(a)*distance, -1.55 + 0.24*sin(t*0.3), -cos(a)*distance)
	camera.look_at_from_position(eye, target + phys.get_forward_xz()*0.32, Vector3.UP)
	var bow := phys.get_forward_xz()
	water.update_water(eye, phys.pos, Vector2(bow.x, bow.z), phys.u, phys.vy, absf(phys.p_roll)+absf(phys.q_pitch), dt, camera)
	var bw := water.boat_waves
	if bw.on:
		var xf := phys.get_boat_transform()
		var vel := phys.get_world_velocity()
		var sources := [{"id":"self", "press":bw.player_sources(xf,phys.hydro,dt),
			"vel":Vector2(vel.x,vel.z), "pose":Vector3(phys.pos.x,phys.pos.z,atan2(bow.z,bow.x))}]
		water.update_boat_waves(t, Vector2(phys.pos.x,phys.pos.z), sources)
