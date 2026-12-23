class_name CourseEditor
extends Node
## Parkoers-editor (admin-modus) in het spel. Knop "Parkoers maken" (rechtsboven), F4 of "Parkoers-editor" in het
## keuzescherm opent hem. (Niet F8: dat stopt in de Godot-editor het spel.)
## Grote kaart van de plas (noord boven); klik op het water om startlijn, poortjes, boeien en finish neer te zetten,
## sleep ze, draai poortjes en kies wind en sterrentijden. "Testvaren" start het parkoers meteen,
## "Opslaan" schrijft JSON (in de Godot-editor naar data/courses/ zodat je het kunt committen,
## in het geëxporteerde spel naar user://courses/). F4 of de knop na het testvaren brengt je terug in de editor.

var mode: CourseMode
var main: Node3D
var draft: CourseDraft
var course: Dictionary = {}
var active: bool = false
var tool: String = "gate"
var selected: int = -1

var ui: CourseEditorUi
var map: CourseEditorMap
var _layer: CanvasLayer

var _dragging: int = -1          # index van het punt dat versleept wordt, -2 = bootstart


func setup(course_mode: CourseMode) -> void:
	mode = course_mode
	main = course_mode.main
	_layer = CanvasLayer.new()
	_layer.layer = 14
	_layer.visible = false
	add_child(_layer)
	map = CourseEditorMap.new()
	_layer.add_child(map)
	map.setup(main.lake, main.env)
	map.pressed.connect(_on_left_click)
	map.dragged.connect(_on_drag)
	map.released.connect(func():
		_dragging = -1
		_rebuild()
	)
	ui = CourseEditorUi.new()
	add_child(ui)
	ui.tool_changed.connect(func(t: String): tool = t)
	ui.action.connect(_on_action)
	ui.field_changed.connect(_on_field)


## Opent de editor; met een parkoers = dat parkoers bewerken, zonder = verder met het laatste concept (of nieuw).
func open(edit_course: Dictionary = {}) -> void:
	if mode.is_active():
		mode.stop_course()
	mode.select_ui.visible = false
	mode.debrief_ui.visible = false
	if not edit_course.is_empty():
		draft = CourseDraft.new()
		draft.load_course(edit_course)
		ui.show_message("Bewerken: %s" % edit_course["name"])
	elif draft == null:
		_new_draft()
	active = true
	main.hud.visible = false
	_layer.visible = true
	ui.visible = true
	tool = "gate" if draft.points.size() > 0 else "start"
	ui.set_tool(tool)
	selected = -1
	_rebuild()
	_focus_camera.call_deferred()


func close() -> void:
	active = false
	ui.visible = false
	_layer.visible = false
	main.hud.visible = true
	_dragging = -1


func _new_draft() -> void:
	var st: Dictionary = main.lake.start_point
	draft = CourseDraft.new(Vector2(float(st["x"]), float(st["z"])))
	draft.wind_from_deg = snappedf(rad_to_deg(main.env.wind_base_from), 15.0)
	draft.bft = CourseDraft._bft_for(main.env.wind_speed)
	draft.start_heading_deg = fposmod(draft.wind_from_deg - 90.0, 360.0)   # halve wind
	draft.id = _free_id()
	draft.name = "Mijn parkoers"
	selected = -1


func _free_id() -> String:
	var used: Dictionary = {}
	for c in mode.courses:
		used[str(c["id"])] = true
	for i in range(1, 100):
		var cand := "EIGEN-%02d" % i
		if not used.has(cand):
			return cand
	return "EIGEN-99"


## Kaart zo zetten dat het hele parkoers (of, bij een nieuw parkoers, de plas rond het startpunt) in beeld is.
func _focus_camera() -> void:
	var mn := draft.start_pos
	var mx := draft.start_pos
	for p in draft.points:
		var v: Vector2 = p["pos"]
		mn = Vector2(minf(mn.x, v.x), minf(mn.y, v.y))
		mx = Vector2(maxf(mx.x, v.x), maxf(mx.y, v.y))
	if draft.points.is_empty():
		mx = draft.start_pos + Vector2(520.0, 200.0)
		mn = draft.start_pos + Vector2(-60.0, -220.0)
	map.frame(mn, mx)
	map.queue_redraw()


func _rebuild() -> void:
	course = draft.to_course(main.lake)
	map.course = course
	map.selected = selected
	map.set_wind_from(draft.wind_from_deg)
	ui.sync(draft, course, selected)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and Toetsen.code(event) == KEY_F4:
		if active:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
		return
	if not active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: close()
			KEY_DELETE, KEY_BACKSPACE: _on_action("delete")
		# Alle andere toetsen (camera, wind, reset...) horen niet bij de editor.
		get_viewport().set_input_as_handled()


func _on_drag(p: Vector2) -> void:
	if _dragging >= 0:
		draft.move_point(_dragging, p)
	elif _dragging == -2:
		draft.start_pos = p
	else:
		return
	_rebuild()


func _on_left_click(p: Vector2) -> void:
	var tol := maxf(3.0, map.meters(12.0))
	var hit := draft.pick(p, tol)
	if tool == "boat" or (hit < 0 and p.distance_to(draft.start_pos) < tol and tool == "select"):
		draft.start_pos = p
		_dragging = -2
		selected = -1
		_rebuild()
		return
	if hit >= 0 and (tool == "select" or str(draft.points[hit]["type"]) == tool):
		selected = hit
		_dragging = hit
		_rebuild()
		return
	if tool == "select":
		selected = -1
		_rebuild()
		return
	selected = draft.add_point(tool, p, selected)
	_dragging = selected
	if tool == "start":
		tool = "gate"
		ui.set_tool(tool)
	_rebuild()


func _on_action(act: String) -> void:
	match act:
		"narrow": draft.set_width(selected, float(_sel_width()) - 2.0)
		"widen": draft.set_width(selected, float(_sel_width()) + 2.0)
		"rot_l": draft.rotate_point(selected, -15.0)
		"rot_r": draft.rotate_point(selected, 15.0)
		"auto_dir": draft.clear_heading(selected)
		"flip_round": draft.toggle_rounding(selected)
		"boat_l": draft.start_heading_deg = fposmod(draft.start_heading_deg - 15.0, 360.0)
		"boat_r": draft.start_heading_deg = fposmod(draft.start_heading_deg + 15.0, 360.0)
		"delete":
			draft.remove_point(selected)
			selected = mini(selected, draft.points.size() - 1)
		"clear":
			draft.points.clear()
			selected = -1
		"new":
			_new_draft()
			tool = "start"
			ui.set_tool(tool)
			_focus_camera()
			ui.show_message("Nieuw parkoers. Begin met de startlijn.")
		"save":
			_save()
		"test":
			_test_sail()
			return
		"close":
			close()
			return
	_rebuild()


func _on_field(key: String, value: Variant) -> void:
	match key:
		"id": draft.id = str(value).strip_edges().to_upper()
		"name": draft.name = str(value)
		"description": draft.description = str(value)
		"wind_from_deg": draft.wind_from_deg = float(value)
		"bft": draft.bft = int(value)
		"auto_stars":
			if not bool(value):
				draft.stars = draft.estimate_stars()
			draft.auto_stars = bool(value)
		"star3": draft.stars["3"] = float(value)
		"star2": draft.stars["2"] = float(value)
		"star1": draft.stars["1"] = float(value)
	_rebuild()


func _sel_width() -> float:
	if selected >= 0 and selected < draft.points.size():
		return float(draft.points[selected]["width"])
	return 0.0


func _save() -> void:
	if draft.id.strip_edges() == "":
		ui.show_message("Geef het parkoers eerst een code (bv. EIGEN-01).", false)
		return
	if not bool(course["valid"]):
		ui.show_message("Nog niet opslaan: los eerst de ✗-punten op.", false)
		return
	# In de Godot-editor naar data/courses/ (dan kun je het committen); in het geëxporteerde spel naar user://.
	var dir := CourseDraft.RES_DIR if OS.has_feature("editor") else CourseDraft.USER_DIR
	var path := draft.save(dir)
	if path == "" and dir != CourseDraft.USER_DIR:
		path = draft.save(CourseDraft.USER_DIR)
	if path == "":
		ui.show_message("Opslaan mislukt.", false)
		return
	mode.reload_courses()
	var shown := ProjectSettings.globalize_path(path) if path.begins_with("user://") else path
	ui.show_message("Opgeslagen: %s" % shown)
	print("Parkoers opgeslagen: ", shown)


func _test_sail() -> void:
	if not bool(course["valid"]):
		ui.show_message("Testvaren kan nog niet: los eerst de ✗-punten op.", false)
		return
	var c := course
	close()
	mode.start_course(c)
	mode.hud.flash(Toetsen.tekst("Testvaren · Parkoers maken (F4) = terug naar de editor"), Color.WHITE, 4.0)
