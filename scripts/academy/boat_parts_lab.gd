class_name BoatPartsLab
extends Node3D
## Interactieve 3D Bootonderdelen-module per WSA-niveau (Watersport Academy, opvolger van CWO).
## Laadt het echte 3D Lelievlet-model (BoatBuilder) en data/wsa_onderdelen.json.
## Twee modi:
##   - Ontdekken: klik op een pinnetje op de 3D-boot of in de lijst -> camera focust + uitleg.
##   - Quiz: oefen per WSA-niveau (WSA 1..4 of Alle) door gevraagde onderdelen op de 3D-boot aan te wijzen.

const DATA_PATH := "res://data/wsa_onderdelen.json"

const COL_BG := Color(0.08, 0.11, 0.19, 0.90)
const COL_BORDER := Color(0.32, 0.42, 0.62, 0.65)
const COL_ACCENT := Color(1.0, 0.68, 0.36)
const COL_ACTIVE := Color(0.24, 0.45, 0.72, 0.95)
const COL_BTN := Color(0.14, 0.19, 0.30, 0.92)
const COL_DIM := Color(0.75, 0.80, 0.90)
const COL_GOOD := Color(0.36, 0.88, 0.52)
const COL_WARN := Color(0.96, 0.42, 0.36)

var model: ModelData
var env: EnvState
var lake: LakeData
var boat_builder: BoatBuilder
var hull_in: HullInterior = null
var water_sys: WaterSystem
var phys: BoatPhysics
var camera: Camera3D
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var boat: Dictionary = {}
var boat_grp: Node3D
var game_state: Node = null

# Data & status
var levels: Array = []
var all_parts: Array = []
var filtered_parts: Array = []
var selected_level: int = 0       # 0 = alle niveaus, 1..4 = specifiek WSA-niveau
var mode: String = "ontdekken"    # "ontdekken" | "quiz"
var selected_id: String = ""

# Quiz-state
var quiz_queue: Array = []
var quiz_current: Dictionary = {}
var quiz_correct: int = 0
var quiz_total: int = 0
var quiz_streak: int = 0
var quiz_wrong_ids: Array[String] = []
var quiz_finished: bool = false
var quiz_feedback: String = ""
var quiz_feedback_col: Color = COL_DIM

# Camera orbit & focus lerp
var cam_yaw: float = 0.85
var cam_pitch: float = 0.24
var cam_dist: float = 8.4
var cam_tgt: Vector3 = Vector3(0.0, 1.4, 0.0)
var _goal_yaw: float = 0.85
var _goal_pitch: float = 0.24
var _goal_dist: float = 8.4
var _goal_tgt: Vector3 = Vector3(0.0, 1.4, 0.0)
var _lerping_cam: bool = false
var _dragging: bool = false
var _drag_moved: float = 0.0
var _sim_t: float = 0.0

# 3D-pinnetjes & UI
var _pin_layer: Control
var _pin_buttons: Dictionary = {} # part_id -> Button
var _highlight_ring: MeshInstance3D
var _list_box: VBoxContainer
var _info_title: Label
var _info_badge: Label
var _info_text: Label
var _level_btns: Dictionary = {}  # level_id -> Button
var _mode_btns: Dictionary = {}   # mode_str -> Button
var _status_lbl: Label


## Voor de controller: alles hier is klikken en draaien.
func pad_situatie() -> String:
	return "aanwijzer"


func _ready() -> void:
	PadController.start(get_tree())
	game_state = get_node_or_null("/root/GameState")
	_load_data()
	_setup_scene()
	_build_ui()
	set_level_filter(1)
	set_mode("ontdekken")
	if not filtered_parts.is_empty():
		select_part(str(filtered_parts[0]["id"]), false)


func _load_data() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		push_error("BoatPartsLab: ontbreekt " + DATA_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		levels = parsed.get("niveaus", [])
		all_parts = parsed.get("onderdelen", [])


func _setup_scene() -> void:
	env = EnvState.new()
	env.wind_speed = 3.2
	env.gust_enabled = false
	env.rebuild_waves()
	lake = LakeData.new()
	lake.load_from_file("res://data/plas.json")
	model = ModelData.new()
	model.load_from_file("res://data/lelievlet.json")

	phys = BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	phys.reset_state(0.0, 0.0, 0.0)
	phys.boom = 0.0
	phys.jib = 0.0
	phys.rudder = 0.0
	phys.board = 1.0

	var sun_az := deg_to_rad(218.0)
	var sun_el := deg_to_rad(24.0)
	var sun_dir := Vector3(sin(sun_az) * cos(sun_el), sin(sun_el), -cos(sun_az) * cos(sun_el)).normalized()
	var fog_col := Color(0.24, 0.28, 0.38)
	var sun_col := Color(1.0, 0.78, 0.52)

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
	env_res.ambient_light_sky_contribution = 0.90
	env_res.ambient_light_energy = 0.85
	env_res.tonemap_mode = Environment.TONE_MAPPER_AGX
	env_res.tonemap_exposure = 0.96
	env_res.fog_enabled = true
	env_res.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env_res.fog_light_color = fog_col
	env_res.fog_density = 0.0006
	env_res.fog_aerial_perspective = 0.75
	env_res.fog_sky_affect = 0.0
	world_env.environment = env_res
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.light_color = sun_col
	sun.light_energy = 2.4
	sun.shadow_enabled = true
	sun.look_at_from_position(sun_dir * 30.0, Vector3.ZERO, Vector3.UP)
	add_child(sun)

	camera = Camera3D.new()
	camera.fov = 50.0
	camera.near = 0.1
	camera.far = 2000.0
	camera.current = true
	add_child(camera)

	water_sys = WaterSystem.new()
	water_sys.setup(env, lake, sun_dir, sun_col)
	add_child(water_sys)

	boat_builder = BoatBuilder.new(model, sun_dir)
	boat = boat_builder.build_lelievlet({"logo": true, "crew": false, "low_detail": false, "fsi": true})
	boat_grp = boat["group"]
	boat_grp.name = "InspectorLelievlet"
	add_child(boat_grp)
	boat_builder.pose_boat_fsi(boat["parts"], phys, 0.0, false, false)

	# Houd de kuip droog: masker voor water.gdshader (identiek aan main.gd)
	hull_in = HullInterior.new()
	hull_in.build(phys.hydro.vol)
	water_sys.set_hull(hull_in)

	# Gloeiende 3D highlight-bol voor het geselecteerde onderdeel
	_highlight_ring = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.14
	sph.height = 0.28
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COL_ACCENT
	mat.emission_enabled = true
	mat.emission = COL_ACCENT
	mat.emission_energy_multiplier = 2.4
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.render_priority = 10
	sph.material = mat
	_highlight_ring.mesh = sph
	_highlight_ring.visible = false
	boat_grp.add_child(_highlight_ring)


# ---------------------------------------------------------------- publieke API

func set_level_filter(lvl: int) -> void:
	selected_level = clampi(lvl, 0, 4)
	filtered_parts.clear()
	for p in all_parts:
		if selected_level == 0 or int(p.get("wsa", 1)) == selected_level:
			filtered_parts.append(p)
	for k in _level_btns.keys():
		_style_btn(_level_btns[k], int(k) == selected_level)
	_rebuild_part_list()
	_rebuild_pins()
	if mode == "quiz":
		start_quiz()
	elif not filtered_parts.is_empty():
		select_part(str(filtered_parts[0]["id"]), false)


func set_mode(new_mode: String) -> void:
	mode = "quiz" if new_mode == "quiz" else "ontdekken"
	for k in _mode_btns.keys():
		_style_btn(_mode_btns[k], str(k) == mode)
	if mode == "quiz":
		start_quiz()
	else:
		quiz_finished = false
		_highlight_ring.visible = selected_id != ""
		_refresh_pin_styles()
		if selected_id != "":
			var p := _find_part(selected_id)
			if not p.is_empty():
				_show_part_info(p)
		_status_lbl.text = "Klik op een pinnetje op de 3D-boot of kies een naam links."


func select_part(part_id: String, focus_camera: bool = true) -> void:
	var p := _find_part(part_id)
	if p.is_empty():
		return
	if mode == "quiz":
		answer_quiz(part_id)
		return
	selected_id = part_id
	var lp: Array = p.get("pos", [0.0, 1.0, 0.0])
	var local_v := Vector3(float(lp[0]), float(lp[1]), float(lp[2]))
	_highlight_ring.position = local_v
	_highlight_ring.visible = true
	if focus_camera:
		_goal_yaw = float(p.get("cam_yaw", cam_yaw))
		_goal_pitch = float(p.get("cam_pitch", 0.25))
		_goal_dist = float(p.get("cam_dist", 6.2))
		_goal_tgt = local_v
		_lerping_cam = true
	_show_part_info(p)
	_refresh_pin_styles()


func start_quiz() -> void:
	quiz_queue = filtered_parts.duplicate()
	quiz_queue.shuffle()
	quiz_correct = 0
	quiz_total = 0
	quiz_streak = 0
	quiz_wrong_ids.clear()
	quiz_finished = false
	quiz_feedback = ""
	_highlight_ring.visible = false
	_goal_yaw = 0.85
	_goal_pitch = 0.24
	_goal_dist = 8.4
	_goal_tgt = Vector3(0.0, 1.6, 0.0)
	_lerping_cam = true
	_next_quiz_question()


func _next_quiz_question() -> void:
	if quiz_queue.is_empty():
		quiz_current = {}
		quiz_finished = true
		_info_title.text = "Quiz klaar! %d / %d goed" % [quiz_correct, maxi(1, quiz_total)]
		_info_badge.text = _level_name(selected_level)
		var miss_txt := ""
		if quiz_wrong_ids.is_empty():
			miss_txt = "Foutloos! Je kent alle onderdelen van %s!" % _level_name(selected_level)
		else:
			miss_txt = "Oefen nog even op: " + ", ".join(quiz_wrong_ids)
		_info_text.text = miss_txt
		_status_lbl.text = "Kies een ander WSA-niveau of klik opnieuw op Quiz om te herhalen."
		_refresh_pin_styles()
		return
	quiz_current = quiz_queue.pop_front()
	_info_title.text = "Waar zit: %s?" % str(quiz_current.get("naam", "?"))
	_info_badge.text = "%s  ·  Vraag %d / %d" % [_level_name(int(quiz_current.get("wsa", 1))), quiz_total + 1, quiz_total + 1 + quiz_queue.size()]
	_info_text.text = "Hint (%s): klik het juiste nummerpinnetje op de 3D-boot!" % str(quiz_current.get("categorie", ""))
	_status_lbl.text = "Score: %d / %d  ·  Reeks: %d%s" % [quiz_correct, quiz_total, quiz_streak, ("  ·  " + quiz_feedback) if quiz_feedback != "" else ""]
	_refresh_pin_styles()


func answer_quiz(part_id: String) -> bool:
	if quiz_finished or quiz_current.is_empty():
		return false
	var target_id := str(quiz_current.get("id", ""))
	quiz_total += 1
	var ok := part_id == target_id
	if ok:
		quiz_correct += 1
		quiz_streak += 1
		quiz_feedback = "Goed: %s!" % str(quiz_current.get("naam", ""))
		quiz_feedback_col = COL_GOOD
	else:
		quiz_streak = 0
		var nm := str(quiz_current.get("naam", ""))
		if not quiz_wrong_ids.has(nm):
			quiz_wrong_ids.append(nm)
		var picked := _find_part(part_id)
		quiz_feedback = "Bijna! Dat was %s." % str(picked.get("naam", "?"))
		quiz_feedback_col = COL_WARN
	var lp: Array = quiz_current.get("pos", [0.0, 1.0, 0.0])
	_highlight_ring.position = Vector3(float(lp[0]), float(lp[1]), float(lp[2]))
	_highlight_ring.visible = true
	_next_quiz_question()
	return ok


func set_camera_preset(preset: String) -> void:
	match preset:
		"zijaanzicht":
			_goal_yaw = 1.57; _goal_pitch = 0.14; _goal_dist = 8.8; _goal_tgt = Vector3(0.0, 1.6, 0.0)
		"boven":
			_goal_yaw = 1.57; _goal_pitch = 1.32; _goal_dist = 9.0; _goal_tgt = Vector3(0.0, 0.4, 0.0)
		"kuip":
			_goal_yaw = 1.35; _goal_pitch = 0.62; _goal_dist = 4.6; _goal_tgt = Vector3(-0.2, 0.35, 0.0)
		"tuigage":
			_goal_yaw = 1.05; _goal_pitch = 0.08; _goal_dist = 8.5; _goal_tgt = Vector3(0.3, 2.8, 0.0)
		"roer":
			_goal_yaw = 2.75; _goal_pitch = 0.22; _goal_dist = 4.8; _goal_tgt = Vector3(-2.5, 0.45, 0.0)
	_lerping_cam = true


# ---------------------------------------------------------------- loop

func _process(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.05)
	_sim_t += dt

	# Subtiele deining op het water zodat de boot leeft
	boat_grp.position = Vector3(0.0, 0.04 * sin(_sim_t * 1.1), 0.0)
	boat_grp.rotation = Vector3(0.015 * sin(_sim_t * 0.8), 0.0, 0.012 * cos(_sim_t * 0.9))

	# Pulseer de highlight-bol
	if _highlight_ring.visible:
		var s := 1.0 + 0.22 * sin(_sim_t * 5.0)
		_highlight_ring.scale = Vector3(s, s, s)

	# Soepele camera-overgang
	if _lerping_cam:
		var t := minf(1.0, dt * 6.0)
		var dy := wrapf(_goal_yaw - cam_yaw, -PI, PI)
		cam_yaw += dy * t
		cam_pitch = lerpf(cam_pitch, _goal_pitch, t)
		cam_dist = lerpf(cam_dist, _goal_dist, t)
		cam_tgt = cam_tgt.lerp(_goal_tgt, t)
		if absf(dy) < 0.004 and absf(cam_pitch - _goal_pitch) < 0.004 and absf(cam_dist - _goal_dist) < 0.02:
			_lerping_cam = false

	var cp := cos(cam_pitch)
	var cpos := Vector3(
		cam_tgt.x + cos(cam_yaw) * cp * cam_dist,
		maxf(0.35, cam_tgt.y + sin(cam_pitch) * cam_dist),
		cam_tgt.z - sin(cam_yaw) * cp * cam_dist
	)
	camera.look_at_from_position(cpos, cam_tgt, Vector3.UP)
	water_sys.update_water(camera.position, boat_grp.position, Vector2(1.0, 0.0), 0.0, 0.0, 0.0, dt, camera)
	sky_mat.set_shader_parameter("u_time", _sim_t)

	# Projecteer 3D-pinnetjes op schermcoördinaten
	for p in filtered_parts:
		var pid := str(p["id"])
		if not _pin_buttons.has(pid):
			continue
		var btn: Button = _pin_buttons[pid]
		var lp: Array = p.get("pos", [0.0, 1.0, 0.0])
		var wp := boat_grp.to_global(Vector3(float(lp[0]), float(lp[1]), float(lp[2])))
		if camera.is_position_behind(wp):
			btn.visible = false
		else:
			btn.visible = true
			var sp := camera.unproject_position(wp)
			btn.position = sp - btn.size * 0.5


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			PauzeMenu.open_voor(self)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			if event.pressed:
				_drag_moved = 0.0
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_lerping_cam = false
			cam_dist = clampf(cam_dist * 0.88, 2.8, 16.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_lerping_cam = false
			cam_dist = clampf(cam_dist * 1.12, 2.8, 16.0)
	elif event is InputEventMouseMotion and _dragging:
		_lerping_cam = false
		_drag_moved += event.relative.length()
		var kijk := Voorkeuren.kijk(event.relative)
		cam_yaw -= kijk.x * 0.007
		cam_pitch = clampf(cam_pitch + kijk.y * 0.005, -0.25, 1.42)


# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root_ctrl)

	# 3D-pinnetjes laag (achter de panelen!)
	_pin_layer = Control.new()
	_pin_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pin_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(_pin_layer)

	# Linker paneel: WSA-niveau filter + lijst onderdelen
	var left := PanelContainer.new()
	left.position = Vector2(16, 16)
	left.custom_minimum_size = Vector2(270, 560)
	left.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left.offset_left = 16; left.offset_right = 290; left.offset_top = 16; left.offset_bottom = -82
	left.add_theme_stylebox_override("panel", _box(COL_BG, 12, 12))
	root_ctrl.add_child(left)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	lv.add_child(_label("3D Bootonderdelen (WSA)", 17, COL_ACCENT))

	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 6)
	lv.add_child(mrow)
	for m in [["ontdekken", "Ontdekken"], ["quiz", "Quiz oefenen"]]:
		var mid: String = m[0]
		var b := _btn(m[1], func(): set_mode(mid))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mrow.add_child(b)
		_mode_btns[mid] = b

	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 4)
	lv.add_child(lrow)
	for opt in [[1, "WSA 1"], [2, "WSA 2"], [3, "WSA 3"], [4, "WSA 4"], [0, "Alle"]]:
		var lid: int = opt[0]
		var b := _btn(opt[1], func(): set_level_filter(lid))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lrow.add_child(b)
		_level_btns[lid] = b

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(scroll)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_box)

	# Rechtsboven: Infokaart / Quizvraag
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	card.offset_left = -380; card.offset_right = -16; card.offset_top = 16; card.offset_bottom = 200
	card.add_theme_stylebox_override("panel", _box(COL_BG, 12, 14))
	root_ctrl.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	card.add_child(cv)
	_info_badge = _label("", 11, COL_ACCENT)
	cv.add_child(_info_badge)
	_info_title = _label("", 19, Color.WHITE)
	_info_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(_info_title)
	_info_text = _label("", 13, COL_DIM)
	_info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(_info_text)

	# Onderbalk: camera-presets + status + terug
	var bot := PanelContainer.new()
	bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot.offset_left = 16; bot.offset_right = -16; bot.offset_top = -66; bot.offset_bottom = -14
	bot.add_theme_stylebox_override("panel", _box(COL_BG, 10, 8))
	root_ctrl.add_child(bot)
	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 6)
	bot.add_child(br)
	for cp in [["zijaanzicht", "Zijaanzicht"], ["boven", "Bovenaf"], ["kuip", "Kuip"], ["tuigage", "Tuigage"], ["roer", "Roer"]]:
		var pn: String = cp[0]
		br.add_child(_btn(cp[1], func(): set_camera_preset(pn)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	br.add_child(sp)
	_status_lbl = _label("", 12, COL_DIM)
	br.add_child(_status_lbl)
	br.add_child(_btn("Menu (Esc)", func(): PauzeMenu.open_voor(self)))


func _rebuild_part_list() -> void:
	for c in _list_box.get_children():
		c.queue_free()
	for p in filtered_parts:
		var pid := str(p["id"])
		var wcol := _level_color(int(p.get("wsa", 1)))
		var b := _btn("%d. %s" % [int(p.get("nr", 0)), str(p["naam"])], func(): select_part(pid))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_color", wcol.lightened(0.25))
		_list_box.add_child(b)


func _rebuild_pins() -> void:
	for c in _pin_layer.get_children():
		c.queue_free()
	_pin_buttons.clear()
	for p in filtered_parts:
		var pid := str(p["id"])
		var b := Button.new()
		b.text = str(int(p.get("nr", 0)))
		b.custom_minimum_size = Vector2(28, 28)
		b.size = Vector2(28, 28)
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func(): select_part(pid, false))
		_pin_layer.add_child(b)
		_pin_buttons[pid] = b
	_refresh_pin_styles()


func _refresh_pin_styles() -> void:
	for p in filtered_parts:
		var pid := str(p["id"])
		if not _pin_buttons.has(pid):
			continue
		var b: Button = _pin_buttons[pid]
		var base := _level_color(int(p.get("wsa", 1)))
		var is_sel := (mode == "ontdekken" and pid == selected_id)
		var bg := COL_ACCENT if is_sel else base.darkened(0.25)
		var sb := _box(bg, 14, 2)
		sb.border_color = Color.WHITE if is_sel else base.lightened(0.35)
		sb.set_border_width_all(2 if is_sel else 1)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", _box(COL_ACCENT, 14, 2))
		b.add_theme_color_override("font_color", Color.WHITE)


func _show_part_info(p: Dictionary) -> void:
	var wsa := int(p.get("wsa", 1))
	_info_badge.text = "%s  ·  %s  ·  #%d" % [_level_name(wsa), str(p.get("categorie", "")), int(p.get("nr", 0))]
	_info_title.text = str(p.get("naam", ""))
	_info_text.text = str(p.get("uitleg", ""))


func _find_part(part_id: String) -> Dictionary:
	for p in all_parts:
		if str(p.get("id", "")) == part_id:
			return p
	return {}


func _level_color(lvl: int) -> Color:
	for l in levels:
		if int(l.get("id", 0)) == lvl:
			return Color.html(str(l.get("kleur", "#4fc3f7")))
	return Color.html("#4fc3f7")


func _level_name(lvl: int) -> String:
	if lvl == 0:
		return "Alle WSA-niveaus"
	for l in levels:
		if int(l.get("id", 0)) == lvl:
			return "%s (%s)" % [str(l.get("naam", "")), str(l.get("oud_cwo", ""))]
	return "WSA %d" % lvl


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


static func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(cb)
	_style_btn(b, false)
	return b


static func _style_btn(b: Button, active: bool) -> void:
	b.add_theme_stylebox_override("normal", _box(COL_ACTIVE if active else COL_BTN, 6, 6))
	b.add_theme_stylebox_override("hover", _box(COL_ACTIVE.lightened(0.12) if active else COL_BTN.lightened(0.14), 6, 6))
	b.add_theme_color_override("font_color", Color.WHITE)
