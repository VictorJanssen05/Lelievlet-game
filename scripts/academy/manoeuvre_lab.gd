class_name ManoeuvreLab
extends Node3D
## WP-2.1 — Losse Manoeuvre-Uitlegmodule ("Manoeuvre-Lab").
##
## Laat elke manoeuvre echt op de 6-DOF physics varen via DemoAutopilot, met:
##   - 4-stappen tijdlijn + klikbare stap-knoppen + stap-tekstkaart
##   - Afspeelbalk: Afspelen/Pauze (Spatie), Stap terug/vooruit, Slow-motion (0.25x/0.5x/1.0x), Herstart (R)
##   - 3 uitleg-camera's: Tactiekbord (bovenaf), Stuurman (aan boord), Vrije 3D (ook op pauze!)
##   - Visueel live bedieningspaneel (helmstok, schoten, fok, zwaard, bemanning, helling)
##   - "Wat gebeurt er als...?"-experimentknoppen + koppeling met Drukkaart (P) en Stroomlijnen (O)

const FIXED_DT := 1.0 / 60.0
const SPEED_PRESETS: Array[float] = [0.25, 0.5, 1.0, 1.5, 2.0]
const CAM_NAMES: Array[String] = ["Tactiekbord", "Stuurman", "Vrije 3D"]

const COL_PANEL := Color(0.08, 0.11, 0.19, 0.88)
const COL_BORDER := Color(0.32, 0.42, 0.62, 0.65)
const COL_ACCENT := Color(1.0, 0.68, 0.36)
const COL_ACTIVE := Color(0.24, 0.45, 0.72, 0.95)
const COL_BTN := Color(0.14, 0.19, 0.30, 0.92)
const COL_DIM := Color(0.75, 0.80, 0.90)
const COL_TIP_GOOD := Color(0.45, 0.92, 0.58)
const COL_TIP_WARN := Color(1.0, 0.65, 0.30)
const COL_TIP_INFO := Color(0.62, 0.84, 1.0)
const COL_PRACTICE := Color(0.18, 0.58, 0.38, 0.95)

var env: EnvState
var lake: LakeData
var model: ModelData
var phys: BoatPhysics
var boat_builder: BoatBuilder
var water_sys: WaterSystem
var world_builder: WorldBuilder
var effects: SprayAndStreaks
var audio_sys: SailingAudio
var detector: ManoeuvreDetector
var _schoot_loop := SchootLoop.new()
var autopilot: DemoAutopilot
var coach: InstructorCoach
var quiz: QuizPaneel = null
var target_props: CourseProps
var dock_checker: DockChecker = null
var dock_clearance: DockClearance = null
var _dock_jetty: Dictionary = {}
var _dock_normal: Vector2 = Vector2.UP
var _dock_dir: Vector2 = Vector2.RIGHT
var _dock_event_msg: String = ""
var _dock_reported_done: bool = false
var _dock_near_active: bool = false
var _dock_near_t: float = 0.0
const DOCK_NEAR_DIST_M := 0.30
const DOCK_NEAR_TIMEOUT_S := 5.0

var camera: Camera3D
var sun: DirectionalLight3D
const Daylight := preload("res://scripts/render/daylight.gd")
const HogerwalWidget := preload("res://scripts/academy/hogerwal_widget.gd")
const OverstagWidget := preload("res://scripts/academy/overstag_widget.gd")
const RCA := preload("res://scripts/academy/root_cause_analyzer.gd")
var daylight: Daylight
var sun_dir: Vector3
var player_boat: Dictionary = {}
var game_state: Node = null

# Afspelen & tijdlijn
var demo_t: float = 0.0
var paused: bool = false
var time_scale: float = 1.0
var acc: float = 0.0
var current_step: int = -1
var _step_snapshots: Dictionary = {} # step_idx -> snapshot dict
var input_state: Dictionary = {}
var last_out: Dictionary = {"speed": 0.0, "apparent": 0.0, "gust": 1.0, "vx": 0.0}
var heatmap_on: bool = false
var streamlines_on: bool = false
var _last_manoeuvre_msg: String = ""
var practice_mode: bool = false
var practice_randomize: bool = true
var practice_t: float = 0.0
var _practice_rng := RandomNumberGenerator.new()
var _last_practice_variation: String = ""
var _practice_finished: bool = false
var _practice_tacked: bool = false
var _practice_tack_count: int = 0
var last_result: Dictionary = {}
var _coach_status_t: float = 0.0

# Camera-state (0 = Tactiekbord, 1 = Stuurman, 2 = Vrije 3D)
var cam_mode: int = 0
var cam_yaw: float = 0.6
var cam_pitch: float = 0.32
var cam_dist: float = 13.5
var tactical_height: float = 24.0
var cam_tgt: Vector3 = Vector3.ZERO
var _dragging: bool = false

# UI-referenties
var _ui_layer: CanvasLayer
var _title_lbl: Label
var _step_title_lbl: Label
var _step_text_lbl: Label
var _hint_lbl: Label
var _exp_note_lbl: Label
var _time_lbl: Label
var _progress_bar: ProgressBar
var _play_btn: Button
var _speed_btns: Array[Button] = []
var _cam_btns: Array[Button] = []
var _step_btns: Array[Button] = []
var _exp_btns: Dictionary = {}
var _heat_btn: Button
var _stream_btn: Button
var _controls_panel: LabControlsPanel
var _intro_card: PanelContainer
var _bar_panel: PanelContainer
var _practice_top_btns: HBoxContainer
var _result_panel: PanelContainer
var _res_stars_lbl: Label
var _res_wsa_lbl: Label
var _res_speed_lbl: Label
var _res_tips_lbl: Label
var _hogerwal_widget: HogerwalWidget
var _overstag_widget: OverstagWidget
var _tack_min_spd: float = INF
var _tack_sum_lee: float = 0.0
var _tack_n_lee: int = 0
var _tack_max_rud: float = 0.0
var _tack_max_trim_x: float = 0.0
var _tack_trim_signed: float = 0.0
var _tack_max_heel: float = 0.0
var _tack_gybe_hit: bool = false
var _tack_done_any: bool = false
var _tack_end_t: float = -1.0
var _mob_max_dist: float = 0.0
var _manoeuvre_trace: Array = []
var _step_row: HBoxContainer
var _exp_row: HBoxContainer
var _mode_btn: Button
var _coach_panel: PanelContainer
var _coach_tip_lbl: Label
var _coach_status_lbl: Label
var _coach_checklist_box: VBoxContainer
var _coach_progress_lbl: Label
var _coach_checklist_sig: String = ""


## Voor de controller: zelf zeilen ("Nu jij!") of de demo met aanwijzer bedienen.
func pad_situatie() -> String:
	return "lab" if practice_mode else "demo"


## Wat er in het Esc-menu bij komt (scripts/ui/pauze_menu.gd).
func menu_regels() -> Array:
	return [["Poging opnieuw" if practice_mode else "Uitleg opnieuw", restart_practice_attempt if practice_mode else restart_demo],
		["Terug naar de uitleg" if practice_mode else "Nu jij! (zelf oefenen)", toggle_practice]]


func _ready() -> void:
	Toetsen.waar = "zeilen"
	PadController.start(get_tree())
	game_state = get_node_or_null("/root/GameState")
	_setup_world()
	_build_ui()

	var man_id := "M06"
	if game_state != null and str(game_state.selection) != "":
		man_id = str(game_state.selection)
	load_manoeuvre_by_id(man_id)


func _setup_world() -> void:
	env = EnvState.new()
	lake = LakeData.new()
	lake.load_from_file("res://data/plas.json")
	model = ModelData.new()
	model.load_from_file("res://data/lelievlet.json")

	env.amp_scale_cb = Callable(lake, "amp_scale")
	env.shelter_cb = Callable(lake, "shelter_at")
	env.fetch_cb = Callable(lake, "fetch_at")
	env.golf_map_cb = Callable(lake, "update_golfgroei")
	env.golf_at_cb = Callable(lake, "golf_at")
	lake.rebuild_fetch(env.wind_base_from)
	env.rebuild_waves()

	phys = BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	phys.impact.connect(_on_boat_impact)

	detector = ManoeuvreDetector.new()
	detector.manoeuvre.connect(_on_manoeuvre_detected)

	# Golden-hour belichting (identiek aan main.gd voor consistente uitstraling)
	sun_dir = Daylight.light_direction(int(Grafisch.wil("tijdstip")))
	var fog_col := Color(0.82, 0.87, 0.91)
	var sun_col := Color(1.0, 0.86, 0.67)

	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("u_sun", sun_dir)

	var sky_res := Sky.new()
	sky_res.sky_material = sky_mat
	sky_res.radiance_size = Sky.RADIANCE_SIZE_256
	var world_env := WorldEnvironment.new()
	var env_res := Environment.new()
	env_res.background_mode = Environment.BG_SKY
	env_res.sky = sky_res
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_res.ambient_light_sky_contribution = 0.86
	env_res.ambient_light_energy = 0.74
	env_res.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env_res.tonemap_mode = Environment.TONE_MAPPER_AGX
	env_res.tonemap_exposure = 0.92
	env_res.fog_enabled = true
	env_res.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env_res.fog_light_color = fog_col
	env_res.fog_density = 0.0006
	env_res.fog_sky_affect = 0.0
	world_env.environment = env_res
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.light_color = Color.html("#ffe9d0")
	sun.light_energy = 2.35
	sun.shadow_enabled = true
	sun.look_at_from_position(sun_dir * 40.0, Vector3.ZERO, Vector3.UP)
	add_child(sun)
	daylight = Daylight.new(env_res, sun)
	Grafisch.pas_toe(env_res, sun, get_viewport())   # beeldkwaliteit uit het menu

	camera = Camera3D.new()
	camera.fov = Grafisch.wil("kijkhoek")
	camera.near = 0.1
	camera.far = 12000.0
	camera.current = true
	add_child(camera)

	boat_builder = BoatBuilder.new(model, sun_dir)
	water_sys = WaterSystem.new()
	water_sys.setup(env, lake, sun_dir, sun_col)
	water_sys.volg_zon(sun)
	add_child(water_sys)
	# Geen meerwater in de kuip: van de demo-boot, de haven en de AI-vletten
	var hull_in := HullInterior.new()
	if hull_in.build(phys.hydro.vol):
		water_sys.set_hull(hull_in)

	world_builder = WorldBuilder.new()
	world_builder.build_all(env, lake, boat_builder)
	add_child(world_builder)

	player_boat = boat_builder.build_lelievlet({"logo": true, "crew": true, "low_detail": false, "fsi": true, "helm_look": SailorStore.load_look()})
	player_boat["group"].name = "DemoLelievlet"
	add_child(player_boat["group"])

	effects = SprayAndStreaks.new()
	effects.setup(env)
	add_child(effects)

	audio_sys = SailingAudio.new()
	add_child(audio_sys)

	target_props = CourseProps.new()
	target_props.name = "LabTargetProps"
	add_child(target_props)


# ---------------------------------------------------------------- publieke API

func load_manoeuvre_by_id(id: String) -> void:
	var def := DemoAutopilot.load_manoeuvre(id)
	if def.is_empty():
		def = DemoAutopilot.builtin_m06()
	autopilot = DemoAutopilot.new(def)
	coach = InstructorCoach.new(def)
	practice_mode = false
	_rebuild_dynamic_buttons()
	restart_demo()


func start_practice() -> void:
	if autopilot == null:
		return
	if QuizPaneel.past_bij(autopilot.definition):
		open_quiz()
		return
	if coach == null:
		coach = InstructorCoach.new(autopilot.definition)
	else:
		coach.reset(autopilot.definition)
	practice_mode = true
	paused = false
	time_scale = 1.0
	_reset_practice_boat()
	_update_coach_ui()
	_update_mode_ui()
	_update_playback_ui()


## Lessen met vragen (M01, M16, M21): "Nu jij!" opent de vragen in plaats van zelf varen.
func open_quiz() -> void:
	if quiz != null:
		return
	set_paused(true)
	coach.reset(autopilot.definition)
	quiz = QuizPaneel.new()
	add_child(quiz)
	quiz.terug.connect(sluit_quiz)
	quiz.klaar.connect(_quiz_klaar)
	quiz.begin(autopilot.definition)


func sluit_quiz() -> void:
	if quiz != null:
		quiz.queue_free()
		quiz = null


func _quiz_klaar(fouten: int) -> void:
	coach.attempts_done = coach.attempts_target - 1      # alles goed = de les is af
	coach.record_quiz_pass()
	sluit_quiz()
	_last_manoeuvre_msg = "Alle vragen goed! Badge behaald." if fouten == 0 else "Alle vragen goed, na %d keer fout. Badge behaald." % fouten


func stop_practice() -> void:
	practice_mode = false
	_update_mode_ui()
	restart_demo()


func toggle_practice() -> void:
	if practice_mode:
		stop_practice()
	else:
		start_practice()


func restart_practice_attempt() -> void:
	if not practice_mode:
		restart_demo()
		return
	if coach != null:
		coach.restart_attempt()
	paused = false
	_reset_practice_boat()
	_update_coach_ui()
	_update_playback_ui()


func _reset_practice_boat() -> void:
	practice_t = 0.0
	_practice_finished = false
	_practice_tacked = false
	_practice_tack_count = 0
	_reset_tack_metrics()
	last_result = {}
	if _result_panel != null:
		_result_panel.visible = false
	acc = 0.0
	_last_manoeuvre_msg = ""
	_coach_status_t = 0.0
	input_state = autopilot.apply_start_setup(phys, env, lake)
	input_state["player"] = 0.0
	input_state["rudder"] = 0.0
	input_state["bailing"] = false
	_setup_target_prop(true)
	if practice_randomize:
		_apply_practice_variation()
	water_sys.sync_wave_uniforms()
	water_sys.clear_wake()
	detector.reset()
	cam_tgt = phys.pos + Vector3(0.0, 1.3, 0.0)
	_sync_boat_visuals()


## Geeft elke zelf-oefenpoging realistische random variatie in starthoek, snelheid,
## afstand tot de steiger/drenkeling en lichte windvariatie (zodat je echt leert zeilen
## in plaats van één vaste timing uit je hoofd te leren).
func _apply_practice_variation() -> void:
	if _practice_rng.seed == 0:
		_practice_rng.randomize()
	var mid := str(autopilot.definition.get("id", ""))
	var d_twa := _practice_rng.randf_range(-8.0, 8.0) if mid in ["M11", "M12"] else _practice_rng.randf_range(-12.0, 12.0)
	var d_u := _practice_rng.randf_range(-0.35, 0.35)
	var d_along := 0.0
	var d_dist := 0.0
	var cur_twa := rad_to_deg(wrapf(env.wind_from - phys.get_compass_heading(), -PI, PI))
	var new_twa := cur_twa + d_twa
	if absf(new_twa) < 38.0:
		new_twa = 38.0 * (1.0 if new_twa >= 0.0 else -1.0)
	var new_hdg := fposmod(env.wind_from - deg_to_rad(new_twa), TAU)
	var bx := phys.pos.x
	var bz := phys.pos.z
	if dock_checker != null and dock_checker.kind == "dock":
		d_along = _practice_rng.randf_range(-4.5, 4.5)
		d_dist = _practice_rng.randf_range(-3.0, 4.5) # + = verder van de steiger (veiliger!)
		var shift := _dock_dir * d_along + _dock_normal * d_dist
		bx += shift.x
		bz += shift.y
	elif dock_checker != null and dock_checker.kind == "mob":
		d_along = _practice_rng.randf_range(-2.5, 2.5)
		d_dist = _practice_rng.randf_range(-2.5, 2.5)
		bx += d_along
		bz += d_dist
	else:
		# Open water: lichte variatie in windrichting & windsterkte
		var d_ws := _practice_rng.randf_range(-0.5, 0.5)
		env.wind_speed = clampf(env.wind_speed + d_ws, 3.0, 7.8)
	var new_u := clampf(phys.u + d_u, 0.90, 2.40)
	phys.reset_state(bx, bz, new_hdg)
	phys.u = new_u
	_last_practice_variation = "Startvariatie: TWA %.0f° · %.2f m/s%s" % [
		new_twa, new_u, (" · steiger %+.1f m / zij %+.1f m" % [d_dist, d_along]) if dock_checker != null else ""
	]
	_last_manoeuvre_msg = _last_practice_variation


func restart_demo() -> void:
	demo_t = 0.0
	acc = 0.0
	current_step = -1
	_step_snapshots.clear()
	_last_manoeuvre_msg = ""
	_reset_tack_metrics()
	input_state = autopilot.apply_start_setup(phys, env, lake)
	water_sys.sync_wave_uniforms()
	water_sys.clear_wake()
	detector.reset()
	_setup_target_prop(false)
	_step_snapshots[0] = DemoAutopilot.capture_snapshot(phys, env, 0.0)
	cam_tgt = phys.pos + Vector3(0.0, 1.3, 0.0)
	var fwd := phys.get_forward_xz()
	cam_yaw = atan2(-fwd.z, fwd.x) + PI * 0.75
	_sync_step_ui(true)
	_sync_boat_visuals()
	_update_playback_ui()


func toggle_pause() -> void:
	set_paused(not paused)


func set_paused(p: bool) -> void:
	paused = p
	_update_playback_ui()


func set_speed(scale: float) -> void:
	time_scale = clampf(scale, 0.1, 2.0)
	_update_playback_ui()


func set_camera_mode(idx: int) -> void:
	cam_mode = clampi(idx, 0, CAM_NAMES.size() - 1)
	if cam_mode == 1:
		cam_yaw = 0.0
		cam_pitch = 0.04
	_update_playback_ui()


func prev_step() -> void:
	var target := maxi(0, current_step - 1)
	jump_to_step(target)


func next_step() -> void:
	var target := mini(autopilot.step_count() - 1, current_step + 1)
	jump_to_step(target)


func jump_to_step(step_idx: int) -> void:
	var idx := clampi(step_idx, 0, autopilot.step_count() - 1)
	var target_t := float(autopilot.get_step(idx).get("t_start", 0.0))
	if _step_snapshots.has(idx):
		demo_t = DemoAutopilot.restore_snapshot(phys, env, _step_snapshots[idx])
		autopilot.reset()
		detector.reset()
	else:
		# Deterministisch doorspoelen vanaf de laatst bekende snapshot vóór idx
		var start_idx := 0
		for k in range(idx, -1, -1):
			if _step_snapshots.has(k):
				start_idx = k
				break
		if _step_snapshots.has(start_idx):
			demo_t = DemoAutopilot.restore_snapshot(phys, env, _step_snapshots[start_idx])
		else:
			input_state = autopilot.apply_start_setup(phys, env, lake)
			demo_t = 0.0
			_step_snapshots[0] = DemoAutopilot.capture_snapshot(phys, env, 0.0)
		autopilot.reset()
		detector.reset()
		while demo_t < target_t:
			_step_simulation(FIXED_DT)
		_step_snapshots[idx] = DemoAutopilot.capture_snapshot(phys, env, demo_t)

	acc = 0.0
	water_sys.clear_wake()
	cam_tgt = phys.pos + Vector3(0.0, 1.3, 0.0)
	_sync_step_ui(true)
	_sync_boat_visuals()
	_update_playback_ui()


func select_experiment(exp_id: String) -> void:
	if exp_id == "":
		autopilot.clear_experiment()
	else:
		autopilot.set_experiment(exp_id)
	restart_demo()
	_update_experiment_ui()


# ---------------------------------------------------------------- simulatie & loop

func _step_simulation(dt: float) -> void:
	var prev_step_idx := autopilot.current_step_index(demo_t)
	input_state = autopilot.compute_input(phys, env, demo_t, dt)
	last_out = phys.step(input_state, env, lake, dt)
	env.sim_time += dt
	demo_t += dt
	detector.update_from_physics(phys, env, dt, input_state)
	_track_tack_metrics(demo_t)
	_update_target_prop(demo_t, false)
	var new_step_idx := autopilot.current_step_index(demo_t)
	if new_step_idx != prev_step_idx and not _step_snapshots.has(new_step_idx):
		_step_snapshots[new_step_idx] = DemoAutopilot.capture_snapshot(phys, env, demo_t)


func _step_practice_simulation(dt: float) -> void:
	last_out = phys.step(input_state, env, lake, dt)
	env.sim_time += dt
	practice_t += dt
	detector.update_from_physics(phys, env, dt, input_state)
	_update_target_prop(practice_t, true)
	var det_events := detector.pop_events()
	_track_tack_metrics(practice_t)
	for de in det_events:
		var dt_str := str(de.get("type", ""))
		if dt_str == "overstag":
			_practice_tacked = true
			_practice_tack_count += 1
			_tack_done_any = true
			_tack_end_t = practice_t
		elif dt_str == "gijp" or dt_str == "klapgijp":
			_tack_gybe_hit = true
	if autopilot != null and str(autopilot.definition.get("id", "")) == "M06" and not _practice_finished and _tack_done_any and _tack_end_t >= 0.0 and practice_t >= _tack_end_t + 3.0:
		_finish_practice_attempt()
	if coach != null:
		var coach_events := coach.update(phys, env, input_state, detector, dt, det_events)
		for ce in coach_events:
			var ct := str(ce.get("type", ""))
			if ct == "attempt_success" or ct == "attempt_fail" or ct == "badge_earned":
				_coach_status_t = 4.0


func _process_practice_input(dt: float) -> void:
	var kr := 0.0
	if Toetsen.ingedrukt("roer_bb"):
		kr -= 1.0
	if Toetsen.ingedrukt("roer_sb"):
		kr += 1.0
	kr = clampf(kr + Pad.stuur, -1.0, 1.0)
	# Zoals bij vrij zeilen: zonder stuurinput hangt de helmstok los (de boot laat zijn loefgierigheid
	# zien); vasthouden in het midden is een eigen opdracht (Roer recht).
	var vrij := is_zero_approx(kr) and not Toetsen.ingedrukt("roer_midden")
	var p := 0.0
	if Toetsen.ingedrukt("roer_midden"):
		p = 0.0
	elif vrij:
		p = phys.rudder
	else:
		p = lerpf(float(input_state.get("player", 0.0)), kr, minf(1.0, dt * (8.0 if Pad.stuur != 0.0 else (3.0 if kr != 0.0 else 5.0))))
	input_state["free_helm"] = vrij
	input_state["player"] = p
	input_state["rudder"] = p
	phys.kies_fok_kant(input_state)   # de fok gaat nooit vanzelf over

	if Toetsen.ingedrukt("groot_aan"):
		input_state["sheet"] = clampf(float(input_state.get("sheet", 0.35)) - dt * 0.3, 0.0, 1.0)
	var vlot := _schoot_loop.factor(phys.boom, env.wind_from - phys.get_compass_heading(), dt)   # na een gijp
	if Toetsen.ingedrukt("groot_vier"):
		input_state["sheet"] = clampf(float(input_state.get("sheet", 0.35)) + dt * SchootLoop.TEMPO * vlot, 0.0, 1.0)
	input_state["sheet"] = clampf(float(input_state.get("sheet", 0.35)) + dt * 0.45 * -Pad.gas, 0.0, 1.0)
	input_state["jib_sheet"] = clampf(float(input_state.get("jib_sheet", 0.35)) - dt * 0.45 * Pad.rem, 0.0, 1.0)
	if Toetsen.ingedrukt("fok_aan"):
		input_state["jib_sheet"] = clampf(float(input_state.get("jib_sheet", 0.35)) - dt * 0.3, 0.0, 1.0)
	if Toetsen.ingedrukt("fok_vier"):
		input_state["jib_sheet"] = clampf(float(input_state.get("jib_sheet", 0.35)) + dt * 0.3, 0.0, 1.0)


func _on_manoeuvre_detected(ev: Dictionary) -> void:
	_last_manoeuvre_msg = str(ev.get("tekst", ""))
	var et := str(ev.get("type", ""))
	if et == "overstag":
		_tack_done_any = true
		_tack_end_t = practice_t if practice_mode else demo_t
		if practice_mode:
			_practice_tacked = true
	elif et == "gijp" or et == "klapgijp":
		_tack_gybe_hit = true


func _reset_tack_metrics() -> void:
	_tack_min_spd = INF
	_tack_sum_lee = 0.0
	_tack_n_lee = 0
	_tack_max_rud = 0.0
	_tack_max_trim_x = 0.0
	_tack_trim_signed = 0.0
	_tack_max_heel = 0.0
	_tack_gybe_hit = false
	_tack_done_any = false
	_tack_end_t = -1.0
	_mob_max_dist = 0.0
	_manoeuvre_trace.clear()


func _track_tack_metrics(_t: float) -> void:
	var spd := sqrt(phys.u * phys.u + phys.v * phys.v)
	if spd < _tack_min_spd:
		_tack_min_spd = spd
	var lee := absf(rad_to_deg(atan2(phys.v, maxf(0.10, absf(phys.u)))))
	_tack_sum_lee += lee
	_tack_n_lee += 1
	_tack_max_rud = maxf(_tack_max_rud, absf(float(input_state.get("rudder", 0.0))))
	var tx := float(input_state.get("crew_trim_x", 0.0))
	if absf(tx) >= _tack_max_trim_x:
		_tack_max_trim_x = absf(tx)
		_tack_trim_signed = tx
	_tack_max_heel = maxf(_tack_max_heel, absf(rad_to_deg(phys.phi)))
	var dd_now := dock_clearance.last_clearance_m if (dock_clearance != null and dock_checker != null and dock_checker.kind == "dock") else -1.0
	var al_now := 0.0
	if dock_checker != null and dock_checker.kind == "dock":
		var dc_z: Vector2 = dock_checker.zone["center"]
		al_now = (Vector2(phys.pos.x, phys.pos.z) - dc_z).dot(_dock_dir)
	var td_now := -1.0
	var trel_now := -1.0
	if dock_checker != null and dock_checker.kind == "mob":
		var mc_z: Vector2 = dock_checker.zone["center"]
		var to_mob := mc_z - Vector2(phys.pos.x, phys.pos.z)
		td_now = to_mob.length()
		if td_now > 0.3:
			var f3 := phys.get_forward_xz()
			var fn := Vector2(f3.x, f3.z).normalized()
			trel_now = rad_to_deg(acos(clampf(fn.dot(to_mob.normalized()), -1.0, 1.0)))
	RCA.record_sample(_manoeuvre_trace, _t, phys, env, input_state, dd_now, al_now, td_now, trel_now)


func _tack_stats() -> Dictionary:
	return {
		"tack_done": _tack_done_any,
		"gybe_hit": _tack_gybe_hit,
		"min_spd_ms": 0.0 if _tack_min_spd == INF else _tack_min_spd,
		"end_spd_ms": sqrt(phys.u * phys.u + phys.v * phys.v),
		"avg_lee_deg": _tack_sum_lee / maxf(1.0, float(_tack_n_lee)),
		"max_rudder": _tack_max_rud,
		"max_trim_x": _tack_max_trim_x,
		"trim_x_signed": _tack_trim_signed,
		"max_heel_deg": _tack_max_heel,
		"wind_ms": env.wind_speed if env != null else 5.0,
		"elapsed_s": practice_t if practice_mode else demo_t,
	}


func _on_boat_impact(speed: float, what: String, point: Vector2) -> void:
	if dock_clearance != null:
		dock_clearance.record_impact(speed)
	var spd := maxf(0.0, speed)
	_last_manoeuvre_msg = "Tegen steiger: %.2f m/s (%.1f km/u)" % [spd, spd * 3.6]
	if dock_checker != null:
		dock_checker.report_impact(speed, what, point)
	if practice_mode and not _practice_finished and practice_t >= 1.5 and dock_checker != null and dock_checker.kind == "dock":
		_finish_practice_attempt()


func _setup_target_prop(with_collision: bool) -> void:
	dock_checker = null
	dock_clearance = null
	_dock_jetty = {}
	_dock_event_msg = ""
	_dock_reported_done = false
	_dock_near_active = false
	_dock_near_t = 0.0
	phys.obstacles = []
	if target_props == null:
		return
	target_props.clear()
	var def := autopilot.definition if autopilot != null else {}
	if not def.has("doel_prop"):
		return
	var dp: Dictionary = def["doel_prop"]
	var ptype := str(dp.get("type", ""))
	var off_arr: Array = dp.get("offset_from_start", [0.0, 0.0])
	var center := Vector2(phys.pos.x + float(off_arr[0]), phys.pos.z + float(off_arr[1]))
	var gates: Array = []
	var obstacles: Array = []
	if ptype == "dock":
		var d_arr: Array = dp.get("dir", [1.0, 0.0])
		var n_arr: Array = dp.get("normal", [0.0, 1.0])
		var d := Vector2(float(d_arr[0]), float(d_arr[1])).normalized()
		var n := Vector2(float(n_arr[0]), float(n_arr[1])).normalized()
		var length := float(dp.get("length", 14.0))
		var jl := float(dp.get("jetty_length", length + 8.0))
		var depth := float(dp.get("depth", 3.8))
		var jc := center - n * (CourseLoader.JETTY_WIDTH * 0.5)
		var jetty := {"a": jc - d * jl * 0.5, "b": jc + d * jl * 0.5, "r": CourseLoader.JETTY_WIDTH * 0.5}
		obstacles.append(jetty)
		var gate := {
			"type": "dock",
			"label": str(dp.get("label", "Steiger")),
			"wal": str(dp.get("wal", "hoger")),
			"side": str(dp.get("side", "port")),
			"center": center,
			"dir": d,
			"normal": n,
			"left": center - d * length * 0.5,
			"right": center + d * length * 0.5,
			"length": length,
			"depth": depth,
			"hold_s": float(dp.get("hold_s", 3.0)),
			"bow_either_way": bool(dp.get("bow_either_way", false)),
			"approach_head_in": bool(dp.get("approach_head_in", false)),
			"max_angle_deg": float(dp.get("max_angle_deg", 25.0)),
			"jetty": jetty,
		}
		gates.append(gate)
		dock_checker = DockChecker.new(gate)
		dock_clearance = DockClearance.new()
		_dock_jetty = jetty
		_dock_normal = n
		_dock_dir = d
	elif ptype == "mob":
		var rad := float(dp.get("radius", 2.5))
		var gate := {
			"type": "mob",
			"label": str(dp.get("label", "Drenkeling (MOB)")),
			"center": center,
			"dir": Vector2.RIGHT,
			"normal": Vector2.DOWN,
			"left": center - Vector2(rad, 0.0),
			"right": center + Vector2(rad, 0.0),
			"radius": rad,
			"jetty": {},
		}
		gates.append(gate)
		dock_checker = DockChecker.new(gate)
	else:
		return

	if dock_checker != null:
		dock_checker.event.connect(_on_dock_event)
	# Steiger is altijd een fysiek botsbaar object (zowel in uitleg als tijdens oefenen).
	phys.obstacles = obstacles
	var fake_course := {
		"start": {"pos": Vector2(phys.pos.x, phys.pos.z)},
		"gates": gates,
		"obstacles": obstacles,
	}
	target_props.build(fake_course)
	target_props.set_next(0)
	target_props.set_guides_visible(with_collision)
	target_props.update_props(env, env.sim_time)


func _on_dock_event(_kind: String, text: String) -> void:
	_dock_event_msg = text
	_last_manoeuvre_msg = text
	if practice_mode and coach != null:
		coach.status_message = text
		_coach_status_t = 4.0


func _update_target_prop(t: float, in_practice: bool) -> void:
	if dock_checker == null or target_props == null:
		return
	var f3 := phys.get_forward_xz()
	var f2 := Vector2(f3.x, f3.z)
	dock_checker.update(Vector2(phys.pos.x, phys.pos.z), f2, t)
	if dock_checker.kind == "dock" and dock_clearance != null and not _dock_jetty.is_empty():
		var fn := f2.normalized() if f2.length() > 1e-4 else Vector2.RIGHT
		var port := Vector2(fn.y, -fn.x)
		var vel2 := fn * phys.u + port * phys.v
		dock_clearance.update(Vector2(phys.pos.x, phys.pos.z), fn, vel2, _dock_jetty, _dock_normal, _dock_dir, t)
	if dock_checker.kind == "dock":
		target_props.set_zone_level(0, -1 if dock_checker.is_done() else dock_checker.level())
	if in_practice and not _practice_finished and t >= 1.5:
		if dock_checker.kind == "dock" and dock_clearance != null:
			var spd_now := sqrt(phys.u * phys.u + phys.v * phys.v)
			var clr_now := dock_clearance.last_clearance_m
			# 1. Direct klaar bij aanraking (<= 0 m) of op <= 2 cm stil voor de steiger.
			var hit_edge := clr_now <= 0.0
			var stopped_at_edge := clr_now <= 0.02 and spd_now <= DockChecker.STILL_SPEED
			if hit_edge or stopped_at_edge:
				_finish_practice_attempt()
			# 2. Nabijheidstrigger op 30 cm: loopt 5 s door zodat de boot nog rustig de steiger kan raken
			#    of netjes voor de steiger stilvalt; daarna triggert automatisch de score.
			elif clr_now <= DOCK_NEAR_DIST_M:
				if not _dock_near_active:
					_dock_near_active = true
					_dock_near_t = t
				elif t - _dock_near_t >= DOCK_NEAR_TIMEOUT_S:
					_finish_practice_attempt()
			elif _dock_near_active:
				if clr_now > 1.5:
					_dock_near_active = false
				elif t - _dock_near_t >= DOCK_NEAR_TIMEOUT_S:
					_finish_practice_attempt()
		elif dock_checker.kind == "mob":
			var m_center: Vector2 = dock_checker.zone["center"]
			var dist_m := Vector2(phys.pos.x, phys.pos.z).distance_to(m_center)
			_mob_max_dist = maxf(_mob_max_dist, dist_m)
			var spd_m := sqrt(phys.u * phys.u + phys.v * phys.v)
			if dock_checker.is_done() or (dist_m <= 2.8 and spd_m <= 0.85):
				_finish_practice_attempt()
	if in_practice and dock_checker.kind == "mob" and dock_checker.is_done() and not _dock_reported_done:
		_dock_reported_done = true
		var msg := "Drenkeling opgepikt! Top!" if dock_checker.kind == "mob" else "Aangelegd (%d/5 sterren)!" % int(last_result.get("stars", 3))
		_last_manoeuvre_msg = msg
		if coach != null:
			coach.status_message = msg
			coach.record_quiz_pass()
			_coach_status_t = 5.0


func _finish_practice_attempt() -> void:
	if _practice_finished:
		return
	if dock_checker == null and not (autopilot != null and str(autopilot.definition.get("id", "")) == "M06"):
		return
	_practice_finished = true
	paused = true
	var res: Dictionary = {}
	if str(autopilot.definition.get("id", "")) == "M06" and (dock_checker == null):
		res = ArrivalScorer.score_tack(_tack_stats())
	elif dock_checker.kind == "dock" and dock_clearance != null:
		var s := dock_clearance.summary()
		var dp_zone: Dictionary = dock_checker.zone
		var d_center: Vector2 = dp_zone["center"]
		var wal_str := str(dp_zone.get("wal", "lager"))
		var jl := float(autopilot.definition.get("doel_prop", {}).get("jetty_length", float(dp_zone.get("length", 16.0)) + 8.0))
		var along_err := absf((dock_clearance.last_closest_hull_pt - d_center).dot(_dock_dir))
		var end_twa_abs := absf(rad_to_deg(wrapf(env.wind_from - phys.get_compass_heading(), -PI, PI)))
		res = ArrivalScorer.score_dock({
			"clearance_m": float(s["clearance_m"]),
			"min_clearance_m": float(s["min_clearance_m"]),
			"speed_ms": float(s["speed_ms"]),
			"normal_speed_ms": float(s["normal_speed_ms"]),
			"impact_ms": float(s["max_normal_impact_kmh"]) / 3.6,
			"angle_deg": float(s["angle_to_dock_deg"]),
			"wal": wal_str,
			"main_hoist": phys.main_hoist,
			"jib_hoist": phys.jib_hoist,
			"hit_count": int(s["hit_count"]),
			"along_err_m": along_err,
			"jetty_half_len": jl * 0.5,
			"tack_required": wal_str == "hoger",
			"tack_done": _practice_tacked,
			"tack_count": _practice_tack_count,
			"gybe_hit": _tack_gybe_hit,
			"end_twa_abs_deg": end_twa_abs,
			"post_tack_lee_deg": _tack_sum_lee / maxf(1.0, float(_tack_n_lee)),
			"wind_ms": env.wind_speed if env != null else 5.0,
			"trace_summary": RCA.summarize_trace(_manoeuvre_trace, env.wind_speed if env != null else 5.0),
			"elapsed_s": practice_t,
		})
	else:
		var m_center: Vector2 = dock_checker.zone["center"]
		var rel := Vector2(phys.pos.x, phys.pos.z) - m_center
		var f3 := phys.get_forward_xz()
		var fn := Vector2(f3.x, f3.z).normalized()
		var cas_stbd := (-rel).dot(Vector2(-fn.y, fn.x))
		var twa := rad_to_deg(wrapf(env.wind_from - phys.get_compass_heading(), -PI, PI))
		var windward_ok := (twa < 0.0 and cas_stbd < 0.0) or (twa > 0.0 and cas_stbd > 0.0)
		res = ArrivalScorer.score_mob({
			"dist_m": rel.length(),
			"speed_ms": sqrt(phys.u * phys.u + phys.v * phys.v),
			"windward_ok": windward_ok,
			"max_dist_mob_m": _mob_max_dist,
			"tack_count": _practice_tack_count,
			"gybe_hit": _tack_gybe_hit,
			"wind_ms": env.wind_speed if env != null else 5.0,
			"trace_summary": RCA.summarize_trace(_manoeuvre_trace, env.wind_speed if env != null else 5.0),
			"elapsed_s": practice_t,
		})
	last_result = res
	if coach != null and not _dock_reported_done and int(res.get("stars", 1)) >= 2:
		_dock_reported_done = true
		coach.record_quiz_pass()
	_show_result_panel(res)
	_update_playback_ui()


func _show_result_panel(res: Dictionary) -> void:
	if _result_panel == null:
		return
	var stars := int(res.get("stars", 1))
	_res_stars_lbl.text = "%s   (%d / 5 sterren)" % [ArrivalScorer.star_text(stars), stars]
	_res_wsa_lbl.text = "Niveau: %s — %s" % [str(res.get("wsa_label", "")), str(res.get("summary", ""))]
	var spd_pct := int(res.get("speed_score_pct", 0))
	var eff_ms := float(res.get("eff_speed_ms", 0.0))
	var imp_ms := float(res.get("impact_ms", 0.0))
	var elapsed := float(res.get("elapsed_s", 0.0))
	var imp_txt := (" · botsing: %.2f m/s" % imp_ms) if imp_ms > 0.05 else ""
	if str(res.get("kind", "dock")) == "mob":
		_res_speed_lbl.text = "Snelheidsscore: %d%% (%.2f m/s / %.1f km/u) · afstand: %.2f m · tijd: %.1f s" % [
			spd_pct, eff_ms, eff_ms * 3.6, float(res.get("clearance_m", 0.0)), elapsed
		]
	elif str(res.get("kind", "dock")) == "tack":
		_res_speed_lbl.text = "Min-snelheidsscore: %d%% (min %.2f m/s · eind %.2f m/s) · gem. verlijeren: %.1f° · tijd: %.1f s" % [
			spd_pct, eff_ms, float(res.get("speed_ms", 0.0)), float(res.get("angle_deg", 0.0)), elapsed
		]
	else:
		var along_v := float(res.get("along_err_m", -1.0))
		var along_txt := (" · mikpunt: %.1f m" % along_v) if along_v >= 0.0 else ""
		_res_speed_lbl.text = "Snelheidsscore: %d%% (%.2f m/s / %.1f km/u%s) · speling: %.2f m%s · hoek: %.0f° · tijd: %.1f s" % [
			spd_pct, eff_ms, eff_ms * 3.6, imp_txt, float(res.get("clearance_m", 0.0)), along_txt, float(res.get("angle_deg", 0.0)), elapsed
		]
	var tips: Array = res.get("tips", [])
	var fmode := str(res.get("feedback_mode", ""))
	var header := "Belangrijkste verbeterpunt (op impact gesorteerd):\n"
	if fmode == "speed_only":
		header = "Hoofdfocus: Snelheid & oorzaak (locatie bewust overgeslagen!):\n"
	elif fmode == "root_cause":
		header = "Onderliggende oorzaak (grootste verbetering bovenaan):\n"
	elif fmode == "polish":
		header = "Fijne afstelling:\n"
	var lines := header
	for i in range(tips.size()):
		lines += "%d. %s\n" % [i + 1, str(tips[i])]
	_res_tips_lbl.text = lines.strip_edges()
	_result_panel.visible = true


func _process(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.05)

	if practice_mode:
		if not paused:
			_process_practice_input(dt)
			acc += dt * time_scale
			var steps := 0
			while acc >= FIXED_DT and steps < 8:
				_step_practice_simulation(FIXED_DT)
				acc -= FIXED_DT
				steps += 1
			if steps == 8:
				acc = 0.0
		if _coach_status_t > 0.0:
			_coach_status_t = maxf(0.0, _coach_status_t - dt)
		_update_coach_ui()
	elif not paused:
		var total := autopilot.total_duration()
		if demo_t < total:
			acc += dt * time_scale
			var steps := 0
			while acc >= FIXED_DT and steps < 8 and demo_t < total:
				_step_simulation(FIXED_DT)
				acc -= FIXED_DT
				steps += 1
			if steps == 8:
				acc = 0.0
			if demo_t >= total:
				demo_t = total
				paused = true
				_update_playback_ui()

	if not practice_mode:
		_sync_step_ui(false)
	_sync_boat_visuals()
	_update_camera(dt)

	# Water, lucht, effecten (ook als demo op pauze staat blijft camera vloeiend!)
	var fwd := phys.get_forward_xz()
	var boat_dir := Vector2(fwd.x, fwd.z)
	var eff_dt := 0.0 if paused else dt * time_scale
	world_builder.update_world(env.sim_time, eff_dt)
	water_sys.update_water(camera.position, phys.pos, boat_dir, float(last_out["speed"]), phys.vy, absf(phys.p_roll) + absf(phys.q_pitch), eff_dt, camera)
	daylight.update(dt, env, water_sys)
	boat_builder.set_sun_direction(daylight.direction)
	sun_dir = daylight.direction
	sun.look_at_from_position(phys.pos + sun_dir * 40.0, phys.pos, Vector3.UP)
	if target_props != null:
		target_props.update_props(env, env.sim_time)
	effects.update_effects(env, camera.position, phys.pos, boat_dir, float(last_out["speed"]), phys.vy, float(last_out["gust"]), eff_dt)

	_controls_panel.update_state(phys, input_state, detector)
	var cur_id := str(autopilot.definition.get("id", "")) if autopilot != null else ""
	if _hogerwal_widget != null:
		_hogerwal_widget.visible = (cur_id == "M11") and (not practice_mode)
		if _hogerwal_widget.visible and dock_checker != null:
			_hogerwal_widget.update_live(phys, env, dock_clearance, dock_checker.zone["center"], _dock_dir, _tack_done_any)
	if _overstag_widget != null:
		_overstag_widget.visible = (cur_id == "M06")
		if _overstag_widget.visible:
			_overstag_widget.update_live(_tack_stats(), not practice_mode)
	var clr_txt := ("  ·  " + dock_clearance.format_status()) if (dock_clearance != null and dock_clearance.last_clearance_m < INF) else ""
	if practice_mode:
		_progress_bar.value = 0.0
		if coach != null:
			_progress_bar.max_value = float(coach.attempts_target)
			_progress_bar.value = float(coach.attempts_done)
		var extra_p := ("  ·  " + _last_manoeuvre_msg) if _last_manoeuvre_msg != "" else ""
		_time_lbl.text = "Oefenen  %.1f s  (%.2fx)%s%s" % [practice_t, time_scale, clr_txt, extra_p]
	else:
		_progress_bar.max_value = autopilot.total_duration()
		_progress_bar.value = demo_t
		var extra := ("  ·  " + _last_manoeuvre_msg) if _last_manoeuvre_msg != "" else ""
		_time_lbl.text = "%.1f / %.1f s  (%.2fx)%s%s" % [demo_t, autopilot.total_duration(), time_scale, clr_txt, extra]


func _sync_boat_visuals() -> void:
	var grp: Node3D = player_boat["group"]
	grp.transform = phys.get_boat_transform()
	boat_builder.pose_boat_fsi(player_boat["parts"], phys, env.sim_time, heatmap_on, streamlines_on, float(input_state.get("main_roll", 0.0)), float(input_state.get("jib_roll", 0.0)))


func _update_camera(dt: float) -> void:
	var grp: Node3D = player_boat["group"]
	var fwd := phys.get_forward_xz()
	var boat_yaw := atan2(-fwd.z, fwd.x)

	if cam_mode == 0:
		# Tactiekbord: recht van boven, noord/wind-georiënteerd, uitzoombaar
		var target := phys.pos
		cam_tgt = cam_tgt.lerp(target, minf(1.0, dt * 8.0))
		var cpos := Vector3(cam_tgt.x, cam_tgt.y + tactical_height, cam_tgt.z + 0.01)
		camera.look_at_from_position(cpos, cam_tgt, Vector3(0.0, 0.0, -1.0))
	elif cam_mode == 1:
		# Stuurman-camera (aan boord)
		var helm_pos := grp.transform * Vector3(-1.6, 1.05, phys.crew_side * 0.45)
		var ly := boat_yaw + cam_yaw
		var lp := cam_pitch - 0.05
		var look_tgt := helm_pos + Vector3(cos(ly) * cos(lp) * 10.0, sin(lp) * 10.0, -sin(ly) * cos(lp) * 10.0)
		camera.look_at_from_position(helm_pos, look_tgt, Vector3.UP)
	else:
		# Vrije 3D-camera (werkt ook op pauze!)
		var target := phys.pos + Vector3(0.0, 1.3, 0.0)
		cam_tgt = cam_tgt.lerp(target, minf(1.0, dt * 8.0))
		var cp := cos(cam_pitch)
		var cpos := Vector3(
			cam_tgt.x + cos(cam_yaw) * cp * cam_dist,
			cam_tgt.y + sin(cam_pitch) * cam_dist,
			cam_tgt.z - sin(cam_yaw) * cp * cam_dist
		)
		var wh := env.water_height(cpos.x, cpos.z, env.sim_time)
		if cpos.y < wh + 0.6:
			cpos.y = wh + 0.6
		camera.look_at_from_position(cpos, cam_tgt, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var code := Toetsen.code(event)
		if quiz != null:
			if code == KEY_ESCAPE:
				sluit_quiz()
			return
		match code:
			KEY_ESCAPE:
				PauzeMenu.open_voor(self)
			KEY_SPACE:
				toggle_pause()
			KEY_R:
				if practice_mode:
					restart_practice_attempt()
				else:
					restart_demo()
			KEY_LEFT:
				if not practice_mode:
					prev_step()
			KEY_RIGHT:
				if not practice_mode:
					next_step()
			KEY_F:
				if practice_mode:
					phys.wissel_fok(input_state)
			KEY_7, KEY_8:
				if practice_mode:
					var hk := "main_hoist" if code == KEY_7 else "jib_hoist"
					input_state[hk] = 1.0 if float(input_state.get(hk, 1.0)) < 0.5 else 0.0
			KEY_Z:
				if practice_mode:
					input_state["board"] = 0.0 if float(input_state.get("board", 1.0)) > 0.5 else 1.0
			KEY_L:
				if practice_mode:
					input_state["bailing"] = not bool(input_state.get("bailing", false))
			KEY_1:
				set_speed(0.25)
			KEY_2:
				set_speed(0.5)
			KEY_3:
				set_speed(1.0)
			KEY_4:
				set_speed(1.5)
			KEY_5:
				set_speed(2.0)
			KEY_C:
				set_camera_mode((cam_mode + 1) % CAM_NAMES.size())
			KEY_P:
				heatmap_on = not heatmap_on
				_update_playback_ui()
			KEY_O:
				streamlines_on = not streamlines_on
				_update_playback_ui()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			if cam_mode == 0:
				tactical_height = clampf(tactical_height * 0.88, 10.0, 65.0)
			else:
				cam_dist = clampf(cam_dist * 0.9, 5.0, 55.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			if cam_mode == 0:
				tactical_height = clampf(tactical_height * 1.12, 10.0, 65.0)
			else:
				cam_dist = clampf(cam_dist * 1.11, 5.0, 55.0)
	elif event is InputEventMouseMotion and _dragging:
		if cam_mode == 0:
			set_camera_mode(2) # slepen vanuit Tactiekbord schakelt soepel naar Vrije 3D
		var kijk := Voorkeuren.kijk(event.relative)
		cam_yaw -= kijk.x * 0.006
		cam_pitch = clampf(cam_pitch + kijk.y * 0.004, -0.30, 1.35)


# ---------------------------------------------------------------- UI-opbouw

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "LabUI"
	add_child(_ui_layer)

	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(root_ctrl)

	# Linksboven: Stap-tekstkaart + Experiment-knoppen (verborgen in "Probeer zelf"-modus!)
	_intro_card = PanelContainer.new()
	_intro_card.position = Vector2(16, 16)
	_intro_card.custom_minimum_size = Vector2(460, 0)
	_intro_card.add_theme_stylebox_override("panel", _box(COL_PANEL, 12, 14))
	root_ctrl.add_child(_intro_card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	_intro_card.add_child(cv)

	# Compacte knoppen linksboven voor "Probeer zelf"-modus (zonder uitlegkaart!)
	_practice_top_btns = HBoxContainer.new()
	_practice_top_btns.position = Vector2(16, 16)
	_practice_top_btns.add_theme_constant_override("separation", 6)
	_practice_top_btns.visible = false
	root_ctrl.add_child(_practice_top_btns)
	var back_btn := _btn("← Terug naar uitleg", stop_practice)
	_style_btn(back_btn, true)
	_practice_top_btns.add_child(back_btn)
	_practice_top_btns.add_child(_btn("Opnieuw (R)", restart_practice_attempt))
	_practice_top_btns.add_child(_btn("Menu (Esc)", func(): PauzeMenu.open_voor(self)))

	var head := HBoxContainer.new()
	cv.add_child(head)
	_title_lbl = _label("Manoeuvre-Lab", 18, COL_ACCENT)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title_lbl)
	_mode_btn = _btn("Nu jij! (Oefenen)", toggle_practice)
	_style_btn_color(_mode_btn, COL_PRACTICE)
	head.add_child(_mode_btn)
	var menu_btn := _btn("Menu (Esc)", func(): PauzeMenu.open_voor(self))
	head.add_child(menu_btn)

	_step_title_lbl = _label("", 15, Color.WHITE)
	cv.add_child(_step_title_lbl)

	_step_text_lbl = _label("", 13, COL_DIM)
	_step_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_step_text_lbl.custom_minimum_size = Vector2(430, 0)
	cv.add_child(_step_text_lbl)

	_hint_lbl = _label("", 12, Color(0.55, 0.90, 0.65))
	_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(_hint_lbl)

	_exp_row = HBoxContainer.new()
	_exp_row.add_theme_constant_override("separation", 6)
	cv.add_child(_exp_row)

	_exp_note_lbl = _label("", 12, COL_ACCENT)
	_exp_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_exp_note_lbl.visible = false
	cv.add_child(_exp_note_lbl)

	# Rechtsboven: Live bedieningspaneel
	_controls_panel = LabControlsPanel.new()
	_controls_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_controls_panel.offset_left = -244
	_controls_panel.offset_right = -16
	_controls_panel.offset_top = 16
	_controls_panel.offset_bottom = 302
	root_ctrl.add_child(_controls_panel)

	# Rechtsonder het bedieningspaneel: context-widgets voor M11 (Hogerwal-analyse) en M06 (Overstag-analyse + 1–5★)
	_hogerwal_widget = HogerwalWidget.new()
	_hogerwal_widget.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hogerwal_widget.offset_left = -296
	_hogerwal_widget.offset_right = -16
	_hogerwal_widget.offset_top = 312
	_hogerwal_widget.visible = false
	root_ctrl.add_child(_hogerwal_widget)

	_overstag_widget = OverstagWidget.new()
	_overstag_widget.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_overstag_widget.offset_left = -296
	_overstag_widget.offset_right = -16
	_overstag_widget.offset_top = 312
	_overstag_widget.visible = false
	root_ctrl.add_child(_overstag_widget)

	# Rechtsonder (boven de afspeelbalk): Compacte Coach-box voor "Nu jij!"-modus
	_coach_panel = PanelContainer.new()
	_coach_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_coach_panel.offset_left = -316
	_coach_panel.offset_right = -16
	_coach_panel.offset_top = -350
	_coach_panel.offset_bottom = -136
	_coach_panel.add_theme_stylebox_override("panel", _box(COL_PANEL, 12, 12))
	_coach_panel.visible = false
	root_ctrl.add_child(_coach_panel)

	var coach_v := VBoxContainer.new()
	coach_v.add_theme_constant_override("separation", 6)
	_coach_panel.add_child(coach_v)

	var coach_head := HBoxContainer.new()
	coach_v.add_child(coach_head)
	var coach_title := _label("INSTRUCTEUR", 13, COL_ACCENT)
	coach_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coach_head.add_child(coach_title)
	_coach_progress_lbl = _label("Pogingen: 0 / 3", 12, COL_TIP_GOOD)
	coach_head.add_child(_coach_progress_lbl)

	_coach_tip_lbl = _label("Succes! Probeer de manoeuvre zelf.", 12, COL_TIP_INFO)
	_coach_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_coach_tip_lbl.custom_minimum_size = Vector2(276, 0)
	coach_v.add_child(_coach_tip_lbl)

	_coach_status_lbl = _label("", 12, COL_TIP_GOOD)
	_coach_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_coach_status_lbl.visible = false
	coach_v.add_child(_coach_status_lbl)

	_coach_checklist_box = VBoxContainer.new()
	_coach_checklist_box.add_theme_constant_override("separation", 2)
	coach_v.add_child(_coach_checklist_box)

	# Onderin: Afspeelbalk + Tijdlijn + Camera- & Laag-knoppen (verborgen in "Probeer zelf"-modus!)
	_bar_panel = PanelContainer.new()
	_bar_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar_panel.offset_left = 16
	_bar_panel.offset_right = -16
	_bar_panel.offset_top = -124
	_bar_panel.offset_bottom = -14
	_bar_panel.add_theme_stylebox_override("panel", _box(COL_PANEL, 12, 10))
	root_ctrl.add_child(_bar_panel)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	_bar_panel.add_child(bv)

	# Resultaatkaart midden in beeld bij voltooien van aanleg/MOB in "Probeer zelf"-modus
	_result_panel = PanelContainer.new()
	_result_panel.set_anchors_preset(Control.PRESET_CENTER)
	_result_panel.offset_left = -260
	_result_panel.offset_right = 260
	_result_panel.offset_top = -165
	_result_panel.offset_bottom = 165
	_result_panel.add_theme_stylebox_override("panel", _box(Color(0.06, 0.09, 0.16, 0.95), 14, 18))
	_result_panel.visible = false
	root_ctrl.add_child(_result_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	_result_panel.add_child(rv)
	rv.add_child(_label("RESULTAAT AANLEGMANOEUVRE", 13, COL_ACCENT))
	_res_stars_lbl = _label("★★★★★   (5 / 5 sterren)", 26, Color(1.0, 0.84, 0.25))
	rv.add_child(_res_stars_lbl)
	_res_wsa_lbl = _label("", 15, COL_TIP_GOOD)
	_res_wsa_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(_res_wsa_lbl)
	_res_speed_lbl = _label("", 13, Color.WHITE)
	_res_speed_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(_res_speed_lbl)
	_res_tips_lbl = _label("", 13, COL_DIM)
	_res_tips_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_res_tips_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(_res_tips_lbl)
	var rbtn_row := HBoxContainer.new()
	rbtn_row.add_theme_constant_override("separation", 8)
	rv.add_child(rbtn_row)
	var retry_b := _btn("Opnieuw proberen (R)", restart_practice_attempt)
	_style_btn_color(retry_b, COL_PRACTICE)
	rbtn_row.add_child(retry_b)
	rbtn_row.add_child(_btn("Terug naar uitleg", stop_practice))

	# Rij 1: klikbare stap-knoppen + voortgangsbalk
	_step_row = HBoxContainer.new()
	_step_row.add_theme_constant_override("separation", 6)
	bv.add_child(_step_row)

	_progress_bar = ProgressBar.new()
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0, 8)
	bv.add_child(_progress_bar)

	# Rij 2: Transport + Slow-motion + Camera + 3D-lagen
	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 6)
	bv.add_child(ctrl_row)

	_play_btn = _btn("Pauze (Spatie)", toggle_pause)
	ctrl_row.add_child(_play_btn)
	ctrl_row.add_child(_btn(Toetsen.tekst("Herstart (R)"), restart_demo))

	ctrl_row.add_child(_vsep())
	_speed_btns.clear()
	var speed_labels := ["0.25x", "0.5x", "1.0x", "1.5x", "2.0x"]
	for i in range(SPEED_PRESETS.size()):
		var spd: float = SPEED_PRESETS[i]
		var b := _btn(speed_labels[i], func(): set_speed(spd))
		ctrl_row.add_child(b)
		_speed_btns.append(b)

	ctrl_row.add_child(_vsep())
	_cam_btns.clear()
	var vrije_btn := _btn(CAM_NAMES[2], func(): set_camera_mode(2))
	ctrl_row.add_child(vrije_btn)
	_cam_btns.append(vrije_btn)

	_heat_btn = null
	_stream_btn = null

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_row.add_child(spacer)

	_time_lbl = _label("0.0 / 0.0 s", 12, COL_DIM)
	ctrl_row.add_child(_time_lbl)


func _rebuild_dynamic_buttons() -> void:
	for c in _step_row.get_children():
		c.queue_free()
	_step_btns.clear()
	for i in range(autopilot.step_count()):
		var idx: int = i
		var st := autopilot.get_step(i)
		var b := _btn(str(st.get("titel", "Stap %d" % (i + 1))), func(): jump_to_step(idx))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_step_row.add_child(b)
		_step_btns.append(b)

	for c in _exp_row.get_children():
		c.queue_free()
	_exp_btns.clear()
	var exps: Array = autopilot.definition.get("experimenten", [])
	_exp_row.visible = not exps.is_empty()
	if not exps.is_empty():
		_exp_row.add_child(_label("Wat als:", 12, COL_DIM))
		var norm := _btn("Normaal", func(): select_experiment(""))
		_exp_row.add_child(norm)
		_exp_btns[""] = norm
		for e in exps:
			var eid := str(e.get("id", ""))
			var b := _btn(str(e.get("label", eid)), func(): select_experiment(eid))
			_exp_row.add_child(b)
			_exp_btns[eid] = b

	_progress_bar.min_value = 0.0
	_progress_bar.max_value = autopilot.total_duration()
	var d := autopilot.definition
	_title_lbl.text = "%s — %s (%s)" % [str(d.get("id", "")), str(d.get("titel", "Manoeuvre")), str(d.get("categorie", ""))]
	_mode_btn.text = "Nu jij! (Vragen)" if QuizPaneel.past_bij(d) else "Nu jij! (Oefenen)"
	_update_experiment_ui()


func _sync_step_ui(apply_cam: bool) -> void:
	var idx := autopilot.current_step_index(demo_t)
	if idx == current_step and not apply_cam:
		return
	current_step = idx
	var st := autopilot.get_step(idx)
	_step_title_lbl.text = "Stap %d / %d — %s" % [idx + 1, autopilot.step_count(), str(st.get("titel", ""))]
	_step_text_lbl.text = str(st.get("tekst", ""))
	_hint_lbl.text = str(st.get("controls_hint", ""))

	if apply_cam:
		var preset := str(st.get("camera_preset", ""))
		if preset == "tactiekbord":
			cam_mode = 0
		elif preset == "stuurman":
			cam_mode = 1
		elif preset == "vrije_3d":
			cam_mode = 2
	_update_playback_ui()


func _update_playback_ui() -> void:
	if _play_btn == null:
		return
	_play_btn.text = "Afspelen (Spatie)" if paused else "Pauze (Spatie)"
	for i in range(_speed_btns.size()):
		_style_btn(_speed_btns[i], absf(SPEED_PRESETS[i] - time_scale) < 0.02)
	for i in range(_cam_btns.size()):
		_style_btn(_cam_btns[i], cam_mode == 2)
	for i in range(_step_btns.size()):
		_style_btn(_step_btns[i], i == current_step)
	if _heat_btn != null:
		_style_btn(_heat_btn, heatmap_on)
	if _stream_btn != null:
		_style_btn(_stream_btn, streamlines_on)


func _update_experiment_ui() -> void:
	var active := autopilot.get_active_experiment()
	var aid := str(active.get("id", ""))
	for k in _exp_btns.keys():
		_style_btn(_exp_btns[k], str(k) == aid)
	if active.is_empty():
		_exp_note_lbl.visible = false
	else:
		_exp_note_lbl.text = "Experiment: " + str(active.get("uitleg", ""))
		_exp_note_lbl.visible = true


static func _label(text: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


static func _box(col: Color, radius: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = COL_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(cb)
	_style_btn(b, false)
	return b


func _update_mode_ui() -> void:
	if _mode_btn != null:
		if practice_mode:
			_mode_btn.text = "Terug naar uitleg"
			_style_btn(_mode_btn, true)
		else:
			_mode_btn.text = "Nu jij! (Vragen)" if autopilot != null and QuizPaneel.past_bij(autopilot.definition) else "Nu jij! (Oefenen)"
			_style_btn_color(_mode_btn, COL_PRACTICE)
	if _intro_card != null:
		_intro_card.visible = not practice_mode
	if _practice_top_btns != null:
		_practice_top_btns.visible = practice_mode
	if _bar_panel != null:
		_bar_panel.visible = not practice_mode
	if _result_panel != null and not practice_mode:
		_result_panel.visible = false
	if _coach_panel != null:
		_coach_panel.visible = practice_mode
		if practice_mode:
			_coach_panel.offset_top = -230
			_coach_panel.offset_bottom = -16
		else:
			_coach_panel.offset_top = -350
			_coach_panel.offset_bottom = -136
	if _step_row != null:
		_step_row.visible = not practice_mode
	if _exp_row != null:
		var has_exps := not (autopilot.definition.get("experimenten", []) as Array).is_empty()
		_exp_row.visible = (not practice_mode) and has_exps
	if practice_mode:
		_step_title_lbl.text = "Nu jij! — Bestuur de vlet zelf"
		_step_text_lbl.text = str(autopilot.definition.get("korte_uitleg", "Probeer de manoeuvre zelf uit!"))
		_hint_lbl.text = "A/D roer · W/S grootschoot · Q/E fok · F fokstand · 7/8 groot/fok strijken · Z zwaard · L hozen · R opnieuw"
		_exp_note_lbl.visible = false
	else:
		_update_experiment_ui()


func _update_coach_ui() -> void:
	if _coach_panel == null or coach == null:
		return
	_coach_progress_lbl.text = coach.get_progress_text()
	_coach_progress_lbl.add_theme_color_override("font_color", COL_ACCENT if coach.badge_earned else COL_TIP_GOOD)

	if coach.current_tip != "":
		_coach_tip_lbl.text = coach.current_tip
		var tip_col := COL_TIP_INFO
		if coach.current_tip_kind == "good":
			tip_col = COL_TIP_GOOD
		elif coach.current_tip_kind == "warn":
			tip_col = COL_TIP_WARN
		_coach_tip_lbl.add_theme_color_override("font_color", tip_col)
	else:
		_coach_tip_lbl.text = "Let op de windvaan en je schoten!"
		_coach_tip_lbl.add_theme_color_override("font_color", COL_TIP_INFO)

	if coach.status_message != "" and (_coach_status_t > 0.0 or coach.badge_earned):
		_coach_status_lbl.text = coach.status_message
		_coach_status_lbl.visible = true
	else:
		_coach_status_lbl.visible = false

	var sig := ""
	for item in coach.checklist:
		sig += ("1" if bool(item.get("done", false)) else "0") + str(item.get("id", "")) + "|"
	if sig != _coach_checklist_sig:
		_coach_checklist_sig = sig
		for c in _coach_checklist_box.get_children():
			c.queue_free()
		for item in coach.checklist:
			var done := bool(item.get("done", false))
			var mark := "[✓] " if done else "[ ] "
			var lbl := _label(mark + str(item.get("label", "")), 12, COL_TIP_GOOD if done else COL_DIM)
			_coach_checklist_box.add_child(lbl)


static func _style_btn(b: Button, active: bool) -> void:
	_style_btn_color(b, COL_ACTIVE if active else COL_BTN)


static func _style_btn_color(b: Button, col: Color) -> void:
	var sb := _box(col, 6, 6)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", _box(col.lightened(0.14), 6, 6))
	b.add_theme_color_override("font_color", Color.WHITE)


static func _vsep() -> VSeparator:
	var v := VSeparator.new()
	v.custom_minimum_size = Vector2(6, 0)
	return v
