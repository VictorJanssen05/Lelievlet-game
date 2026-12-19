extends Node3D
## Main game scene controller for Lelievlet op de Kralingse Plas (Godot 4.8).
## Orchestrates EnvState, LakeData, ModelData, BoatPhysics (VletSim + 6-DOF waves),
## BoatBuilder, WaterSystem, WorldBuilder, SprayAndStreaks, SailingAudio, Camera & HUD.

const WIND_LEVELS: Array[float] = [2.5, 4.5, 6.2, 8.6, 11.2]
const CAM_MODES: Array[String] = ["Volgen", "Vrij", "Aan boord"]
const FIXED_DT := 1.0 / 120.0

var env: EnvState
var lake: LakeData
var model: ModelData
var phys: BoatPhysics
var boat_builder: BoatBuilder
var water_sys: WaterSystem
var world_builder: WorldBuilder
var effects: SprayAndStreaks
var audio_sys: SailingAudio
var hud: HudController

var camera: Camera3D
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var sun_dir: Vector3

var player_boat: Dictionary = {}
var wind_level: int = 2
var sim_t: float = 0.0
var acc: float = 0.0
var frame_idx: int = 0
var last_out: Dictionary = {"speed": 0.0, "apparent": 0.0, "gust": 1.0, "vx": 0.0}

# Controls & course-keeping assist
var input_state: Dictionary = {
	"rudder": 0.0,
	"player": 0.0,
	"sheet": 0.45,
	"jib_sheet": 0.45,
	"jib_mode": "normal",
	"board": 1.0,
	"touch_rudder": false,
	"touch_rudder_val": 0.0,
}
var assist_on: bool = true
var assist_hold: Variant = null
var assist_idle: float = 0.0

# Camera orbit state
var cam_yaw: float = 0.0
var cam_pitch: float = 0.22
var cam_dist: float = 12.0
var cam_idle: float = 0.0
var cam_mode: int = 0
var cam_tgt: Vector3 = Vector3.ZERO
var _dragging: bool = false


func _ready() -> void:
	# 1. Core data & environment
	env = EnvState.new()
	lake = LakeData.new()
	lake.load_from_file("res://data/plas.json")

	model = ModelData.new()
	model.load_from_file("res://data/lelievlet.json")

	env.amp_scale_cb = Callable(lake, "amp_scale")
	env.shelter_cb = Callable(lake, "shelter_at")
	env.fetch_cb = Callable(lake, "fetch_at")
	lake.rebuild_fetch(env.wind_base_from)

	phys = BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.set_hull_points(model.get_hull_buoyancy_points(), float(model.meta.get("mastX", 0.895)))

	# 2. Sky, lighting, atmosphere
	var sun_az := deg_to_rad(212.0)
	var sun_el := deg_to_rad(27.0)
	sun_dir = Vector3(sin(sun_az) * cos(sun_el), sin(sun_el), -cos(sun_az) * cos(sun_el)).normalized()
	var fog_col := Color(0.70, 0.77, 0.83)
	var sun_col := Color(1.0, 0.90, 0.75)

	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("u_sun", sun_dir)
	sky_mat.set_shader_parameter("u_fog", Vector3(fog_col.r, fog_col.g, fog_col.b))
	sky_mat.set_shader_parameter("u_wind", env.wind_vec())

	var sky_res := Sky.new()
	sky_res.sky_material = sky_mat
	var world_env := WorldEnvironment.new()
	var env_res := Environment.new()
	env_res.background_mode = Environment.BG_SKY
	env_res.sky = sky_res
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_res.ambient_light_sky_contribution = 0.75
	env_res.ambient_light_energy = 0.85
	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.tonemap_exposure = 1.05
	env_res.fog_enabled = true
	env_res.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env_res.fog_light_color = fog_col
	env_res.fog_density = 0.0003
	world_env.environment = env_res
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.light_color = Color.html("#fff0dc")
	sun.light_energy = 2.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.look_at_from_position(sun_dir * 40.0, Vector3.ZERO, Vector3.UP)
	add_child(sun)

	camera = Camera3D.new()
	camera.fov = 55.0
	camera.near = 0.1
	camera.far = 12000.0
	camera.current = true
	add_child(camera)

	# 3. Boat builder, Water, World, Effects, Audio
	boat_builder = BoatBuilder.new(model, sun_dir)
	water_sys = WaterSystem.new()
	water_sys.setup(env, lake, sun_dir, sun_col, fog_col)
	add_child(water_sys)

	world_builder = WorldBuilder.new()
	world_builder.build_all(env, lake, boat_builder)
	add_child(world_builder)

	player_boat = boat_builder.build_lelievlet({"logo": true, "crew": true, "low_detail": false})
	player_boat["group"].name = "PlayerLelievlet"
	add_child(player_boat["group"])

	effects = SprayAndStreaks.new()
	effects.setup(env)
	add_child(effects)

	audio_sys = SailingAudio.new()
	add_child(audio_sys)

	# 4. HUD & wiring
	hud = HudController.new()
	add_child(hud)
	hud.build_ui(env, lake, phys, model)
	hud.wind_minus_pressed.connect(func(): _set_wind(wind_level - 1))
	hud.wind_plus_pressed.connect(func(): _set_wind(wind_level + 1))
	hud.wind_dir_pressed.connect(_rotate_wind)
	hud.cam_pressed.connect(_cycle_cam)
	hud.board_pressed.connect(_toggle_board)
	hud.jib_pressed.connect(_cycle_jib)
	hud.sound_pressed.connect(func():
		var on := audio_sys.toggle()
		_sync_hud_buttons(on)
	)
	hud.reset_pressed.connect(_reset_boat)
	hud.start_pressed.connect(func():
		audio_sys.start()
		_sync_hud_buttons(audio_sys.enabled)
	)
	hud.slider_rudder_changed.connect(func(val: float, active: bool):
		input_state["touch_rudder"] = active
		input_state["touch_rudder_val"] = val
	)
	hud.slider_sheet_changed.connect(func(val: float): input_state["sheet"] = clampf(val, 0.0, 1.0))
	hud.slider_jib_changed.connect(func(val: float): input_state["jib_sheet"] = clampf(val, 0.0, 1.0))

	_set_wind(2)
	_reset_boat()
	_sync_hud_buttons(false)


func _reset_boat() -> void:
	var st := lake.start_point
	var wf := env.wind_from
	var out_brg := atan2(-float(st["gx"]), float(st["gz"]))
	var best := wf + PI * 0.5
	var d1 := absf(sin((wf + PI * 0.5 - out_brg) * 0.5))
	var d2 := absf(sin((wf - PI * 0.5 - out_brg) * 0.5))
	if d2 < d1:
		best = wf - PI * 0.5
	phys.reset_state(float(st["x"]), float(st["z"]), best)
	input_state["sheet"] = 0.45
	input_state["jib_sheet"] = 0.45
	water_sys.clear_wake()
	cam_tgt = phys.pos + Vector3(0.0, 1.3, 0.0)
	var fwd := phys.get_forward_xz()
	cam_yaw = atan2(-fwd.z, fwd.x) + PI


func _set_wind(lvl: int) -> void:
	wind_level = clampi(lvl, 0, WIND_LEVELS.size() - 1)
	env.wind_speed = WIND_LEVELS[wind_level]
	env.rebuild_waves()
	water_sys.sync_wave_uniforms()


func _rotate_wind() -> void:
	env.wind_base_from = fposmod(env.wind_base_from + PI * 0.25, TAU)
	env.wind_from = env.wind_base_from
	env.rebuild_waves()
	lake.rebuild_fetch(env.wind_base_from)
	water_sys.sync_wave_uniforms()


func _cycle_cam() -> void:
	cam_mode = (cam_mode + 1) % CAM_MODES.size()
	if cam_mode == 2:
		cam_yaw = 0.0
		cam_pitch = 0.05
	_sync_hud_buttons(audio_sys.enabled)


func _toggle_board() -> void:
	input_state["board"] = 0.0 if float(input_state["board"]) > 0.5 else 1.0
	_sync_hud_buttons(audio_sys.enabled)


func _cycle_jib() -> void:
	var m := str(input_state["jib_mode"])
	input_state["jib_mode"] = "bak" if m == "normal" else ("los" if m == "bak" else "normal")
	_sync_hud_buttons(audio_sys.enabled)


func _sync_hud_buttons(sound_on: bool) -> void:
	hud.set_button_states(CAM_MODES[cam_mode], float(input_state["board"]) > 0.5, str(input_state["jib_mode"]), sound_on)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				_reset_boat()
			KEY_F:
				_cycle_jib()
			KEY_C:
				_cycle_cam()
			KEY_EQUAL, KEY_KP_ADD:
				_set_wind(wind_level + 1)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_set_wind(wind_level - 1)
			KEY_H:
				hud.toggle_help()
			KEY_T:
				hud.toggle_telemetry()
			KEY_V:
				_rotate_wind()
			KEY_Z:
				_toggle_board()
			KEY_K:
				assist_on = not assist_on
				hud.flash_tip("Koers houden: aan" if assist_on else "Koers houden: uit")
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			cam_dist = clampf(cam_dist * 0.9, 5.0, 60.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			cam_dist = clampf(cam_dist * 1.11, 5.0, 60.0)
	elif event is InputEventMouseMotion and _dragging:
		cam_yaw -= event.relative.x * 0.006
		cam_pitch = clampf(cam_pitch + event.relative.y * 0.004, -0.35, 1.3)
		cam_idle = 0.0


func _process(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.05)
	frame_idx += 1

	# Keyboard rudder & sheet controls
	var kr := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kr -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kr += 1.0
	if bool(input_state["touch_rudder"]):
		input_state["player"] = float(input_state["touch_rudder_val"])
	else:
		input_state["player"] = lerpf(float(input_state["player"]), kr, minf(1.0, dt * (3.0 if kr != 0.0 else 5.0)))

	# Course-keeping assist (hands off tiller -> hold heading)
	var hdg := phys.get_compass_heading()
	var steering := absf(float(input_state["player"])) > 0.04 or kr != 0.0 or bool(input_state["touch_rudder"]) or str(input_state["jib_mode"]) != "normal"
	if steering or not assist_on:
		assist_hold = null
		assist_idle = 0.0
		input_state["rudder"] = float(input_state["player"])
	else:
		assist_idle += dt
		if assist_hold == null and assist_idle > 0.25:
			assist_hold = hdg
		if assist_hold != null:
			var err := atan2(sin(float(assist_hold) - hdg), cos(float(assist_hold) - hdg))
			input_state["rudder"] = clampf(err * 2.2 - phys.r * 1.4, -0.45, 0.45)
		else:
			input_state["rudder"] = float(input_state["player"])

	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_state["sheet"] = clampf(float(input_state["sheet"]) - dt * 0.3, 0.0, 1.0)
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_state["sheet"] = clampf(float(input_state["sheet"]) + dt * 0.3, 0.0, 1.0)
	if Input.is_key_pressed(KEY_Q):
		input_state["jib_sheet"] = clampf(float(input_state["jib_sheet"]) - dt * 0.3, 0.0, 1.0)
	if Input.is_key_pressed(KEY_E):
		input_state["jib_sheet"] = clampf(float(input_state["jib_sheet"]) + dt * 0.3, 0.0, 1.0)

	# Slow natural wind shifts
	env.wind_from = env.wind_base_from + 0.07 * sin(env.sim_time / 47.0) + 0.04 * sin(env.sim_time / 13.7 + 1.0)

	# Fixed-timestep fused physics stepping (120 Hz)
	acc += dt
	var steps := 0
	while acc >= FIXED_DT and steps < 8:
		last_out = phys.step(input_state, env, lake, FIXED_DT)
		env.sim_time += FIXED_DT
		sim_t += FIXED_DT
		acc -= FIXED_DT
		steps += 1
	if steps == 8:
		acc = 0.0

	if phys.pos.y < -3.0 or is_nan(phys.pos.x):
		_reset_boat()

	# Sync player boat mesh & sails
	var grp: Node3D = player_boat["group"]
	grp.transform = phys.get_boat_transform()
	var pose_st := {
		"boom": phys.boom,
		"jib": phys.jib,
		"rudder": phys.rudder,
		"board": phys.board,
		"sail_force": phys.sail_force,
		"jib_f": phys.jib_f,
		"flap": phys.flap,
		"jflap": phys.jflap,
		"side": phys.side,
		"jside": phys.jside,
		"fa": phys.fa,
		"fr": phys.fr,
		"heel": phys.heel,
		"crew_side": phys.crew_side,
	}
	boat_builder.pose_boat(player_boat["parts"], pose_st, sim_t, true)
	phys.crew_side = float(pose_st["crew_side"])

	# Camera update (Volgen / Vrij / Aan boord)
	var fwd := phys.get_forward_xz()
	var boat_yaw := atan2(-fwd.z, fwd.x)
	cam_idle += dt
	if cam_mode == 2:
		var helm_pos := grp.transform * Vector3(-1.6, 1.05, phys.crew_side * 0.45)
		var ly := boat_yaw + cam_yaw
		var lp := cam_pitch - 0.05
		var look_tgt := helm_pos + Vector3(cos(ly) * cos(lp) * 10.0, sin(lp) * 10.0, -sin(ly) * cos(lp) * 10.0)
		camera.look_at_from_position(helm_pos, look_tgt, Vector3.UP)
	else:
		if cam_mode == 0 and cam_idle > 2.5:
			var d := atan2(sin((boat_yaw + PI) - cam_yaw), cos((boat_yaw + PI) - cam_yaw))
			cam_yaw += d * minf(1.0, dt * 0.8)
		var target := phys.pos + Vector3(0.0, 1.3, 0.0)
		cam_tgt = cam_tgt.lerp(target, minf(1.0, dt * 6.0))
		var cp := cos(cam_pitch)
		var cpos := Vector3(cam_tgt.x + cos(cam_yaw) * cp * cam_dist, cam_tgt.y + sin(cam_pitch) * cam_dist, cam_tgt.z - sin(cam_yaw) * cp * cam_dist)
		var wh := env.water_height(cpos.x, cpos.z, env.sim_time)
		if cpos.y < wh + 0.5:
			cpos.y = wh + 0.5
		camera.look_at_from_position(cpos, cam_tgt, Vector3.UP)

	# Water, sky, world, effects, audio
	var boat_dir := Vector2(fwd.x, fwd.z)
	water_sys.update_water(camera.position, phys.pos, boat_dir, float(last_out["speed"]), phys.vy, absf(phys.p_roll) + absf(phys.q_pitch), dt)
	sky_mat.set_shader_parameter("u_time", sim_t)
	sky_mat.set_shader_parameter("u_wind", env.wind_vec())
	sun.look_at_from_position(phys.pos + sun_dir * 40.0, phys.pos, Vector3.UP)

	world_builder.update_world(sim_t, dt)
	effects.update_effects(env, camera.position, phys.pos, boat_dir, float(last_out["speed"]), phys.vy, float(last_out["gust"]), dt)
	audio_sys.update_params(float(last_out["apparent"]), float(last_out["speed"]))

	# UI updates
	if frame_idx % 4 == 0:
		hud.update_hud(env, phys, last_out, input_state)
	if frame_idx % 2 == 0:
		hud.compass.refresh(str(input_state["jib_mode"]), float(last_out["vx"]))
	if frame_idx % 30 == 0:
		hud.minimap.update_gust_map()
	if frame_idx % 10 == 0:
		hud.minimap.queue_redraw()
