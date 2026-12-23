extends SceneTree
## Headless test: controller (scripts/input/). Bootst een gamepad na via de echte invoerweg en loopt langs lopen,
## zeilen, boordmenu, uitlegscherm, parkoerskeuze, editor, RIB, losraken, hoofdmenu en het Manoeuvre-Lab.
## Run: godot --headless --path . --script res://tests/test_pad.gd

const NR := 7      # nagebootst nummer, los van een echte controller die misschien aan de computer zit
var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _knop(b: JoyButton, neer: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = NR
	ev.button_index = b
	ev.pressed = neer
	ev.pressure = 1.0 if neer else 0.0
	Input.parse_input_event(ev)


func _tik(b: JoyButton) -> void:
	_knop(b, true)
	await _wait(3)
	_knop(b, false)
	await _wait(3)


func _as(a: JoyAxis, v: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = NR
	ev.axis = a
	ev.axis_value = v
	Input.parse_input_event(ev)


func _toets(code: Key) -> void:
	for neer: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = neer
		Input.parse_input_event(ev)
		await _wait(2)


func _focus_tekst() -> String:
	var f := root.gui_get_focus_owner()
	return (f as Button).text if f is Button else ""


## Met de pijltjes naar een knop in het boordmenu lopen: linkerkolom omlaag, dan de rechterkolom omhoog.
func _zoek(deel: String) -> bool:
	await _tik(JOY_BUTTON_DPAD_LEFT)
	for i in 14:
		if _focus_tekst().contains(deel):
			return true
		if not root.gui_get_focus_owner() is Button:      # bij de trimschuiven: kolom is op
			break
		await _tik(JOY_BUTTON_DPAD_DOWN)
	await _tik(JOY_BUTTON_DPAD_UP)
	await _tik(JOY_BUTTON_DPAD_RIGHT)
	for i in 14:
		if _focus_tekst().contains(deel):
			return true
		await _tik(JOY_BUTTON_DPAD_UP)
	return false


func _run() -> void:
	Engine.max_fps = 60      # wachten in frames = wachten in tijd
	root.size = Vector2i(1280, 720)      # zonder beeld is het venster maar 64x64
	_assert(Pad.stick(Vector2(0.1, 0.1)) == Vector2.ZERO and is_equal_approx(Pad.stick(Vector2(1, 0)).x, 1.0), "dode zone: klein = niets, vol = 1")
	_assert(Pad.stuurkromme(0.1) == 0.0 and Pad.stuurkromme(0.25) < 0.08 and Pad.stuurkromme(0.5) < 0.25 and is_equal_approx(Pad.stuurkromme(1.0), 1.0) \
		and is_equal_approx(Pad.stuurkromme(-1.0), -1.0), "stuurkromme exponentieel: 25%% = %.2f, 50%% = %.2f, vol = 1" % [Pad.stuurkromme(0.25), Pad.stuurkromme(0.5)])
	_assert(Pad.stijl_van("PS5 Controller") == "ps" and Pad.stijl_van("DualSense") == "ps" and Pad.stijl_van("Nintendo Switch Pro") == "nintendo" and Pad.stijl_van("XInput Gamepad") == "xbox", "merk van de controller herkend")

	Pad.actief = true
	_assert(Pad.tekst("Vier de schoot (S) en hoos met L!") == "Vier de schoot (RB) en hoos (Menu, boordpaneel)!" and Pad.toets("Enter") == "X", "tips tonen de controllerknop")
	Pad.actief = false
	_assert(Pad.tekst("schoot (S)") == "schoot (S)" and Pad.toets("Enter") == "Enter", "zonder controller gewoon de toets")

	var gs: Node = root.get_node("GameState")
	gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(10)
	var m: Node = current_scene
	var pc: PadController = root.get_node("PadController")
	var w: Walker = m.walker
	_assert(not Pad.actief, "zonder controller verandert er niets")

	print("=== lopen ===")
	_assert(m.hud._welkom != null, "eerste keer: welkomstkaartje")
	await _tik(JOY_BUTTON_A)
	if m.hud._welkom != null:
		await _tik(JOY_BUTTON_A)
	_assert(m.hud._welkom == null, "welkomstkaartje weg met A")
	_assert(pc.situatie() == "lopen", "situatie: te voet")
	var p0 := w.p
	_as(JOY_AXIS_LEFT_Y, -0.55)
	await _wait(40)
	var half := w.speed
	_assert(Pad.actief and w.p.distance_to(p0) > 0.15 and half > 0.1, "stick half: rustig lopen (%.1f m/s)" % half)
	_as(JOY_AXIS_LEFT_Y, -1.0)
	_knop(JOY_BUTTON_B, true)
	await _wait(40)
	_assert(w.speed > half * 1.5, "stick vol + B: rennen (%.1f m/s)" % w.speed)
	_knop(JOY_BUTTON_B, false)
	_as(JOY_AXIS_LEFT_Y, 0.0)
	await _wait(30)
	_knop(JOY_BUTTON_A, true)
	await _wait(3)
	_assert(w.air, "A = springen")
	_knop(JOY_BUTTON_A, false)
	var yaw0: float = m.cam_yaw
	_as(JOY_AXIS_RIGHT_X, 1.0)
	await _wait(20)
	_as(JOY_AXIS_RIGHT_X, 0.0)
	_assert(absf(m.cam_yaw - yaw0) > 0.1, "rechterstick draait de camera")

	print("=== instappen en zeilen ===")
	w.start_on_jetty()
	await _wait(5)
	var b := Vector3(m.phys.pos.x, w.p.y, m.phys.pos.z)
	w.p = w.p.lerp(b, 0.6)
	await _wait(10)
	if not w.near:
		w.p = b
		await _wait(4)
	await _tik(JOY_BUTTON_X)
	_assert(m.in_vlet() and pc.situatie() == "zeilen", "X bij de boot = instappen")
	_as(JOY_AXIS_LEFT_X, 0.6)
	await _wait(60)
	var roer: float = m.input_state["player"]
	_assert(roer > 0.15 and roer < 0.8, "stick half = roer gedeeltelijk (%.2f)" % roer)
	_as(JOY_AXIS_LEFT_X, 0.0)
	var sh: float = m.input_state["sheet"]
	_as(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(25)
	_as(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	var sh2: float = m.input_state["sheet"]
	_assert(sh2 < sh - 0.02, "rechter trigger haalt de grootschoot aan (%.2f -> %.2f)" % [sh, sh2])
	_knop(JOY_BUTTON_RIGHT_SHOULDER, true)
	await _wait(25)
	_knop(JOY_BUTTON_RIGHT_SHOULDER, false)
	_assert(m.input_state["sheet"] > sh2 + 0.02, "RB / R1 viert de grootschoot")
	var js: float = m.input_state["jib_sheet"]
	var sh3: float = m.input_state["sheet"]
	_as(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _wait(25)
	_as(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _wait(3)
	var js1: float = m.input_state["jib_sheet"]
	_assert(js1 < js - 0.02 and absf(m.input_state["sheet"] - sh3) < 0.02, "LT / L2 haalt alleen de fokkenschoot aan")
	_knop(JOY_BUTTON_LEFT_SHOULDER, true)
	await _wait(25)
	_knop(JOY_BUTTON_LEFT_SHOULDER, false)
	await _wait(3)
	var js2: float = m.input_state["jib_sheet"]
	_assert(js2 > js1 + 0.02, "LB / L1 viert de fokkenschoot")
	await _wait(10)
	_assert(is_equal_approx(m.input_state["jib_sheet"], js2), "LB los = schoot blijft staan")
	var jm: String = m.input_state["jib_mode"]
	await _tik(JOY_BUTTON_A)
	_assert(m.input_state["jib_mode"] != jm, "A wisselt de fok")
	var cam: int = m.cam_mode
	await _tik(JOY_BUTTON_Y)
	_assert(m.cam_mode != cam, "Y wisselt de camera")

	var stoot := InputEventMouseMotion.new()
	stoot.relative = Vector2(25, 0)
	Input.parse_input_event(stoot)
	await _wait(3)
	_assert(Pad.actief, "stootje tegen de muis: controller blijft aan")

	print("=== menu, boordpaneel en uitleg ===")
	await _tik(JOY_BUTTON_START)
	_assert(pc.menu.is_open() and paused, "Menu-knop opent het menu en het spel staat stil")
	await _wait(3)
	_assert(_focus_tekst() == "Verder", "eerste knop is gekozen")
	await _tik(JOY_BUTTON_B)
	_assert(not pc.menu.is_open() and not paused, "B sluit het menu, spel loopt weer")
	await _tik(JOY_BUTTON_START)
	_assert(await _zoek("Boordpaneel"), "met de pijltjes naar het boordpaneel")
	await _tik(JOY_BUTTON_A)
	_assert(m.paneel.is_open() and not paused and pc.situatie() == "menu", "boordpaneel open, spel loopt door")
	var kracht: int = m.wind_level
	for kn: Button in m.paneel._lijst.find_children("*", "Button", true, false):
		if kn.text == ">":
			kn.grab_focus()      # eerste regel: windkracht
			break
	await _tik(JOY_BUTTON_A)
	_assert(m.wind_level == kracht + 1, "A verandert de wind (%d -> %d)" % [kracht, m.wind_level])
	m.paneel.toon(Boordpaneel.Tab.BOOT)
	await _wait(3)
	var h0: float = m.input_state["main_hoist"]
	(m.paneel._lijst.find_children("*", "CheckButton", true, false)[0] as Control).grab_focus()
	await _tik(JOY_BUTTON_DPAD_DOWN)
	_assert(root.gui_get_focus_owner() is CheckButton and root.gui_get_focus_owner() != m.paneel._lijst.find_children("*", "CheckButton", true, false)[0], "met de pijltjes naar de volgende schakelaar")
	await _tik(JOY_BUTTON_DPAD_UP)
	await _tik(JOY_BUTTON_A)
	_assert(m.input_state["main_hoist"] != h0 and m.paneel.is_open(), "A strijkt het grootzeil, paneel blijft open")
	# Een lange lijst: met de pijltjes tot de onderste trimschuif, en die moet dan ook in beeld staan
	var rol: ScrollContainer = m.paneel._paneel.find_children("*", "ScrollContainer", true, false)[0]
	for i in 30:
		await _tik(JOY_BUTTON_DPAD_DOWN)
	var onderste: Control = m.paneel._lijst.find_children("*", "HSlider", true, false).back()
	_assert(root.gui_get_focus_owner() == onderste and rol.scroll_vertical > 0 and rol.get_global_rect().encloses(onderste.get_global_rect()), "pijltje omlaag schuift mee tot de laatste trimschuif")
	_as(JOY_AXIS_RIGHT_Y, -1.0)
	await _wait(60)
	_as(JOY_AXIS_RIGHT_Y, 0.0)
	_assert(rol.scroll_vertical == 0, "rechterstick schuift door de lijst")
	await _tik(JOY_BUTTON_B)
	_assert(not m.paneel.is_open() and pc.situatie() == "zeilen", "B sluit het paneel, je stuurt weer")
	await _tik(JOY_BUTTON_BACK)
	_assert(pc.lagen.uitleg_open(), "View toont alle knoppen")
	await _tik(JOY_BUTTON_B)
	_assert(not pc.lagen.uitleg_open(), "B sluit de uitleg")

	print("=== parkoers kiezen en maken ===")
	m.course_mode.open_select()
	await _wait(4)
	_assert(pc.situatie() == "menu" and root.gui_get_focus_owner() != null, "parkoerskeuze: er is een knop gekozen")
	await _tik(JOY_BUTTON_A)
	await _tik(JOY_BUTTON_A)
	await _wait(5)
	_assert(m.course_mode.is_active(), "twee keer A = parkoers kiezen en varen")
	m.course_mode.stop_course()
	m.course_mode.editor.open()
	await _wait(4)
	_assert(pc.situatie() == "aanwijzer", "editor: aanwijzer")
	var muis := pc._muis
	_as(JOY_AXIS_LEFT_X, 1.0)
	await _wait(10)
	_as(JOY_AXIS_LEFT_X, 0.0)
	_assert(pc._muis.x > muis.x + 10.0, "stick beweegt de aanwijzer")
	_assert(Pad.actief, "eigen muisbeweging zet de controller niet uit")
	var punten: int = m.course_mode.editor.draft.points.size()
	await _tik(JOY_BUTTON_A)
	_assert(m.course_mode.editor.draft.points.size() == punten + 1, "A zet een punt op de kaart")
	await _tik(JOY_BUTTON_B)
	_assert(not m.course_mode.editor.active, "B verlaat de editor")

	print("=== RIB ===")
	m._reset_boat()
	await _wait(3)
	await _toets(KEY_F6)
	_assert(not Pad.actief, "toetsenbord aangeraakt = weer toetsteksten")
	var t: TenderMode = m.tender
	_assert(t._hint_tekst().begins_with("W gas"), "RIB-uitleg met toetsen")
	_as(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(90)
	_assert(pc.situatie() == "rib" and t.throttle_cmd > 0.8, "rechter trigger = gas (%.2f)" % t.throttle_cmd)
	_assert(t._hint_tekst().begins_with("RT gas"), "RIB-uitleg met controllerknoppen")
	_as(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _wait(5)
	pc._verbinding(NR, false)
	await _wait(2)
	_assert(pc.menu.is_open() and not Pad.actief, "controller los = spel op pauze")
	await _toets(KEY_ESCAPE)
	_assert(not pc.menu.is_open() and current_scene == m, "Esc sluit de pauze (en gaat niet naar het hoofdmenu)")

	print("=== hoofdmenu, kleding en lab ===")
	gs.back_to_menu()
	await _wait(8)
	_assert(current_scene.name == "MainMenu" and pc.situatie() == "menu", "hoofdmenu")
	await _tik(JOY_BUTTON_DPAD_DOWN)
	var f1 := root.gui_get_focus_owner()
	await _tik(JOY_BUTTON_DPAD_RIGHT)
	_assert(f1 != null and root.gui_get_focus_owner() != f1, "pijltjes lopen door het hoofdmenu")
	current_scene.open_leiding()
	await _wait(4)
	for i in 14:
		await _tik(JOY_BUTTON_DPAD_DOWN)
	_assert(_focus_tekst() == "Meedoen op dit adres", "lange lijst bij Samen zeilen: met de pijltjes tot onderaan")
	current_scene._show_home()
	await _wait(3)
	current_scene._instellingen.open(InstellingenUi.Tab.BESTURING)
	await _wait(3)
	_assert(not current_scene._instellingen._lijst.find_children("*", "HBoxContainer", true, false).filter(func(n: Node) -> bool: return n is ControllerKaart).is_empty(), "Besturing toont de knoppen van de controller")
	change_scene_to_file("res://scenes/menus/wardrobe.tscn")
	await _wait(8)
	await _tik(JOY_BUTTON_A)
	await _tik(JOY_BUTTON_A)
	await _wait(3)
	_assert(root.gui_get_focus_owner() != null, "Jouw zeiler: keuze blijft gemarkeerd na het kiezen")
	# Hier geen B: dat bewaart het uiterlijk en zou de eigen zeiler van de speler overschrijven.
	gs.start(gs.Mode.MANOEUVRE_LAB, "M01")
	await _wait(10)
	if current_scene is ManoeuvreLab:
		_assert(pc.situatie() == "demo", "Manoeuvre-Lab: demo met aanwijzer")
		current_scene.start_practice() if current_scene.has_method("start_practice") else null
		await _wait(3)
		if current_scene.practice_mode:
			_assert(pc.situatie() == "lab", "Nu jij! = zelf zeilen")
			_as(JOY_AXIS_LEFT_X, 1.0)
			await _wait(30)
			_assert(absf(float(current_scene.input_state["player"])) > 0.3, "stick stuurt in het lab")
			_as(JOY_AXIS_LEFT_X, 0.0)
	else:
		_assert(false, "Manoeuvre-Lab laadt")
	print("DONE: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)
