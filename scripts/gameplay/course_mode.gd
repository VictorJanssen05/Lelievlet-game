class_name CourseMode
extends Node
## WP-3.1 — Koppelt de parkoers-engine aan het spel: keuzescherm (Y), boot + wind klaarzetten,
## CourseRunner elke frame bijwerken, 3D-props, parkoers-HUD, minikaart-overlay en eindscherm.
## main.gd hoeft alleen `CourseMode.new()` toe te voegen en `setup(self)` te roepen.
##
## Starten vanaf de commandoregel: godot --path . -- --course=T0-01
## Toetsen: F4 / knop "Parkoers maken" = parkoers-editor · Y = parkoerskeuze · R vasthouden = parkoers opnieuw · opnieuw en stoppen staan ook in het Esc-menu.
## Voor het hoofdmenu (WP-1.1): open_select() en start_course_by_id("T0-01") zijn de publieke ingangen.

## GameState.selection voor "Zelf een parkoers maken" vanuit het hoofdmenu.
const EDITOR_ID := "__editor__"

signal course_started(course: Dictionary)
signal course_finished(course: Dictionary, score: Dictionary)
signal course_stopped

var main: Node3D
var courses: Array = []
var records: CourseRecords
var current: Dictionary = {}
var runner: CourseRunner = null

var props: CourseProps
var hud: CourseHud
var select_ui: CourseSelectUi
var debrief_ui: DebriefUi
## Parkoers-editor (admin-modus, knop "Parkoers maken" / F4): parkoersen maken in het spel.
var editor: CourseEditor

var _last_xz: Vector2 = Vector2.ZERO
var _wind_lock: Vector2 = Vector2.ZERO   # (speed, base_from) tijdens een rit


func setup(main_scene: Node3D) -> void:
	main = main_scene
	records = CourseRecords.new()
	props = CourseProps.new()
	props.name = "CourseProps"
	main.add_child(props)
	hud = CourseHud.new()
	add_child(hud)
	select_ui = CourseSelectUi.new()
	add_child(select_ui)
	debrief_ui = DebriefUi.new()
	add_child(debrief_ui)
	select_ui.course_chosen.connect(start_course)
	debrief_ui.retry_pressed.connect(restart)
	debrief_ui.choose_pressed.connect(open_select)
	debrief_ui.free_sail_pressed.connect(stop_course)
	editor = CourseEditor.new()
	add_child(editor)
	editor.setup(self)
	select_ui.editor_requested.connect(func(c: Dictionary): editor.open(c))
	var mm: MinimapView = main.hud.minimap
	mm.overlay_cb = func(canvas: CanvasItem, origin: float, scale_px: float):
		if is_active():
			props.draw_minimap(canvas, origin, scale_px)
	main.phys.impact.connect(_on_impact)
	reload_courses()
	# Direct een parkoers starten: godot --path . -- --course=T0-01
	# Hoofdmenu → "Zelf een parkoers maken": GameState.selection = EDITOR_ID.
	if main.game_state != null and main.game_state.mode == main.game_state.Mode.PARKOERS and main.game_state.selection == EDITOR_ID:
		editor.open.call_deferred()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--course="):
			start_course_by_id.call_deferred(a.trim_prefix("--course="))


func reload_courses() -> void:
	courses = CourseLoader.load_all(main.lake)
	for c in courses:
		for e in c["errors"]:
			push_warning("Parkoers %s: %s" % [c["id"], e])
		for w in c["warnings"]:
			push_warning("Parkoers %s: %s" % [c["id"], w])


func is_active() -> bool:
	return runner != null


func open_select() -> void:
	debrief_ui.visible = false
	reload_courses()
	select_ui.open(courses, records, str(current.get("id", "")))


func start_course_by_id(id: String) -> bool:
	for c in courses:
		if str(c["id"]) == id and bool(c["valid"]):
			start_course(c)
			return true
	return false


func start_course(course: Dictionary) -> void:
	current = course
	debrief_ui.visible = false
	select_ui.visible = false
	_apply_conditions(course)
	_place_boat(course)
	runner = CourseRunner.new(course)
	runner.event.connect(_on_runner_event)
	main.phys.obstacles = course.get("obstacles", [])
	props.build(course)
	props.set_next(runner.next_index)
	hud.show_course(course)
	hud.flash("Vaar over de startlijn (oranje boeien) om de klok te starten.", Color.WHITE, 4.0)
	_last_xz = _boat_xz()
	course_started.emit(course)


func restart() -> void:
	if not current.is_empty():
		start_course(current)


## Terug naar vrij zeilen: parkoers weg, wind blijft zoals hij is.
func stop_course() -> void:
	main.env.gust_enabled = true
	runner = null
	current = {}
	main.phys.obstacles = []
	props.clear()
	hud.visible = false
	debrief_ui.visible = false
	main.hud.minimap.queue_redraw()
	course_stopped.emit()


func _process(_delta: float) -> void:
	if runner == null:
		return
	var xz := _boat_xz()
	# Reset-knop / R van het spel of omslaan-reset → rit opnieuw beginnen.
	if xz.distance_to(_last_xz) > CourseRunner.TELEPORT_DIST and not runner.is_done():
		_last_xz = xz
		restart()
		hud.flash("Parkoers opnieuw.", Color.WHITE)
		return
	_last_xz = xz
	if not runner.is_done() and (not is_equal_approx(main.env.wind_speed, _wind_lock.x) or not is_equal_approx(main.env.wind_base_from, _wind_lock.y)):
		runner.abort("Wind aangepast tijdens de rit: deze tijd telt niet.")
		_finish()
		return
	var f3: Vector3 = main.phys.get_forward_xz()
	runner.update(xz, Vector2(f3.x, f3.z), main.env.sim_time)
	var chk := runner.current_checker()
	props.set_zone_level(runner.next_index, chk.level() if chk != null else -1)
	props.update_props(main.env, main.env.sim_time)
	hud.refresh(runner, xz)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match Toetsen.code(event):
		KEY_Y:
			if select_ui.visible:
				select_ui.close_ui()
			else:
				open_select()
			get_viewport().set_input_as_handled()
		KEY_ESCAPE:      # onderweg opent Esc gewoon het menu (main.gd)
			if debrief_ui.visible:
				stop_course()
				hud.flash("", Color.WHITE, 0.0)
				get_viewport().set_input_as_handled()


func _on_runner_event(kind: String, text: String) -> void:
	match kind:
		"start", "gate", "mark":
			hud.flash(text, Color.html("#7dffb0"))
			props.set_next(runner.next_index)
		"penalty", "hard_hit", "overshoot":
			hud.flash(text, Color.html("#ff8a7a"), 4.0)
		"too_fast", "bump":
			hud.flash(text, Color.html("#ffd36e"), 3.0)
		"touch", "in_zone", "docked", "picked_up":
			hud.flash(text, Color.html("#7dffb0"))
		"wrong_way":
			hud.flash(text, Color.html("#ffd36e"), 4.0)
		"finish", "fail":
			props.set_next(-1)
			_finish()


func _finish() -> void:
	var score := Scoring.evaluate(current, runner.result())
	var rec := records.submit(score)
	hud.refresh(runner, _boat_xz())
	debrief_ui.show_score(current, score, rec)
	course_finished.emit(current, score)


func _apply_conditions(course: Dictionary) -> void:
	var w: Dictionary = course["wind"]
	var env: EnvState = main.env
	# Wedstrijdzeilen: windkracht 5 en overal dezelfde wind: geen vlagen, geen luwte onder de
	# wal en geen winddraaiing. Alleen de richting komt uit het parkoers.
	env.wind_speed = main.WIND_LEVELS[NetWereld.RACE_WINDSTAND]
	env.wind_base_from = float(w["from"])
	env.wind_from = env.wind_base_from
	env.gust_enabled = false
	env.reset_rng(int(w["seed"]))
	env.sim_time = 0.0
	env.rebuild_waves()
	main.lake.rebuild_fetch(env.wind_base_from)
	main.water_sys.sync_wave_uniforms()
	# Houd de +/- windknoppen van main.gd in de buurt van de parkourswind.
	var best := 0
	for i in range(main.WIND_LEVELS.size()):
		if absf(main.WIND_LEVELS[i] - env.wind_speed) < absf(main.WIND_LEVELS[best] - env.wind_speed):
			best = i
	main.wind_level = best
	_wind_lock = Vector2(env.wind_speed, env.wind_base_from)


## Zelfde als main._reset_boat(), maar op de startpositie/koers van het parkoers.
func _place_boat(course: Dictionary) -> void:
	var p: Vector2 = course["start"]["pos"]
	var hdg := float(course["start"]["heading"])
	main.phys.reset_state(p.x, p.y, hdg)
	if main.phys4 != null:
		main.phys4.reset_state(p.x, p.y, hdg)
	var inp: Dictionary = main.input_state
	inp["sheet"] = 0.45
	inp["jib_sheet"] = 0.45
	inp["crew_trim_x"] = 0.0
	inp["auto_hike"] = true
	inp["bailing"] = false
	main.water_sys.clear_wake()
	main.cam_tgt = main.phys.pos + Vector3(0.0, 1.3, 0.0)
	var fwd: Vector3 = main.phys.get_forward_xz()
	main.cam_yaw = atan2(-fwd.z, fwd.x) + PI


## WP-3.3 — Botsing met steiger of wal uit BoatPhysics → runner (aanleg-beoordeling + directe feedback).
func _on_impact(speed: float, what: String, point: Vector2) -> void:
	if runner != null:
		runner.report_impact(speed, what, point)


func _boat_xz() -> Vector2:
	return Vector2(main.phys.pos.x, main.phys.pos.z)
