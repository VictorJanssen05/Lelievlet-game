class_name PadMenu
extends CanvasLayer
## Boordmenu voor de controller (knop Menu / Options / +): alles waar geen losse knop voor over is. Het spel staat
## zolang stil. Regels zijn [tekst-Callable, actie-Callable, sluiten?]; de tekst wordt na elke keuze ververst.

var main: Node
var _bg: Control
var _titel: Label
var _rooster: GridContainer
var _trim: GridContainer
var _regels: Array = []


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	var m := CourseUiStyle.modal(660.0)
	_bg = m[0]
	var vb: VBoxContainer = m[1]
	_titel = CourseUiStyle.label("", 22, Color.WHITE)
	vb.add_child(_titel)
	_rooster = GridContainer.new()
	_rooster.columns = 2
	_rooster.add_theme_constant_override("h_separation", 8)
	_rooster.add_theme_constant_override("v_separation", 6)
	vb.add_child(_rooster)
	_trim = GridContainer.new()
	_trim.columns = 2
	_trim.add_theme_constant_override("h_separation", 14)
	vb.add_child(_trim)
	_bg.visible = false
	add_child(_bg)
	PadController.meld_menu(_bg, sluit)


func is_open() -> bool:
	return _bg.visible


func open(scene: Node, titel := "Menu") -> void:
	main = scene
	_titel.text = titel
	for c in _rooster.get_children() + _trim.get_children():
		c.free()
	_regels.clear()
	_bouw()
	_bg.visible = true
	get_tree().paused = main.get("net_spel") == null   # samen zeilen kan niet op pauze


func sluit() -> void:
	_bg.visible = false
	get_tree().paused = false


func _unhandled_input(ev: InputEvent) -> void:
	if is_open() and ev.is_action_pressed("ui_cancel"):
		sluit()
		get_viewport().set_input_as_handled()


func _regel(tekst: Variant, doe: Callable, dicht := false) -> void:
	var b := CourseUiStyle.button("", 15)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(312, 0)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func():
		if dicht:
			sluit()
		doe.call()
		_ververs())
	_rooster.add_child(b)
	_regels.append([b, tekst])
	b.text = str(tekst.call()) if tekst is Callable else str(tekst)


func _ververs() -> void:
	if not is_open():
		return
	for r: Array in _regels:
		if r[1] is Callable:
			(r[0] as Button).text = str((r[1] as Callable).call())


static func _ja(b: bool) -> String:
	return "aan" if b else "uit"


func _bouw() -> void:
	var st: Dictionary = main.input_state
	var cm: CourseMode = main.course_mode
	_regel("Verder", func(): pass, true)
	if cm != null:   # bij samen zeilen zijn er geen parkoertjes
		if cm.is_active():
			_regel("Parkoers opnieuw", cm.restart, true)
			_regel("Parkoers stoppen", cm.stop_course, true)
		_regel("Parkoertjes kiezen", cm.open_select, true)
		_regel("Parkoers maken", func(): cm.editor.open(), true)
	_regel(func(): return "Windkracht: %d van %d" % [main.wind_level + 1, main.WIND_LEVELS.size()], func(): main._set_wind((main.wind_level + 1) % main.WIND_LEVELS.size()))
	_regel(func(): return "Wind uit: " + CourseSelectUi._compass_name(rad_to_deg(main.env.wind_base_from)), main._rotate_wind)
	_regel(func(): return "Camera: " + str(main.CAM_MODES[main.cam_mode]), main._cycle_cam)
	if main.in_vlet():
		_regel(func(): return "Grootzeil: " + ("gehesen" if float(st["main_hoist"]) > 0.5 else "gestreken"), func(): main._toggle_hoist("main_hoist", "Grootzeil"))
		_regel(func(): return "Fok: " + ("gehesen" if float(st["jib_hoist"]) > 0.5 else "gestreken"), func(): main._toggle_hoist("jib_hoist", "Fok"))
		_regel(func(): return "Koers houden: " + _ja(main.assist_on), func(): main.assist_on = not main.assist_on)
		_regel(func(): return "Hozen: " + _ja(bool(st["bailing"])), main._toggle_bailing)
		_regel(func(): return "Uitlegpijlen: " + _ja(main.explain.active), main.explain.toggle)
		_regel(func(): return "Drukkaart op het zeil: " + _ja(main.heatmap_on), main._toggle_heatmap)
		_regel(func(): return "Luchtstroom om de zeilen: " + _ja(main.streamlines_on), main._toggle_streamlines)
		_regel("Grafieken tonen / verbergen", main.hud.toggle_graphs)
		_regel("Meetgegevens tonen / verbergen", main.hud.toggle_telemetry)
		_schuif("Piekeval", "piekeval", 0.0, 1.0, 0.05)
		_schuif("Onderlijk", "outhaul", 0.0, 1.0, 0.05)
		_schuif("Fok-leioog", "jib_lead", 0.0, 1.0, 0.05)
		_schuif("Aantal scouts aan boord", "crew_count", 2.0, 4.0, 1.0)
	if main.mode_banner != null:
		_regel("Opdracht tonen / verbergen", main.mode_banner.toggle, true)
	_regel(func(): return "Geluid: " + _ja(main.audio_sys.enabled), func(): main.hud.sound_pressed.emit())
	_regel(func(): return "Trillen: " + _ja(Pad.trillen), _trillen)
	if main.in_vlet() or main.walker.on_foot:
		_regel("Terug naar de start" if main.in_vlet() else "Terug naar de steiger", _terug, true)
	_regel("Hoofdmenu", _hoofdmenu, true)


func _hoofdmenu() -> void:
	if main.game_state != null:
		main.game_state.back_to_menu()


func _trillen() -> void:
	Pad.trillen = not Pad.trillen
	Pad.tril(0.4, 0.6, 0.2)


func _terug() -> void:
	if main.walker.on_foot:
		main.walker.start_on_jetty()
	elif main.in_vlet():
		main._reset_boat()


func _schuif(naam: String, sleutel: String, van: float, tot: float, stap: float) -> void:
	var l := CourseUiStyle.label("", 14)
	l.custom_minimum_size = Vector2(250, 0)
	var toon := func(v: float): l.text = "%s: %s" % [naam, str(int(v)) if stap >= 1.0 else "%d%%" % int(round(v * 100.0))]
	var h := HSlider.new()
	h.min_value = van
	h.max_value = tot
	h.step = stap
	h.value = float(main.input_state[sleutel])
	h.custom_minimum_size = Vector2(350, 26)
	toon.call(h.value)
	h.value_changed.connect(func(v: float):
		main.input_state[sleutel] = int(v) if stap >= 1.0 else v
		toon.call(v))
	_trim.add_child(l)
	_trim.add_child(h)
