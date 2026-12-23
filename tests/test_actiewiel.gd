extends SceneTree
## Headless test: het actiewiel van de controller (scripts/input/actiewiel.gd, wiel_bladen.gd). Bootst een gamepad na:
## L3 vasthouden, rechterstick wijst, loslaten doet het. In de vlet, op de Thor en in de RIB.
## Run: godot --headless --path . --script res://tests/test_actiewiel.gd

const NR := 7
var _failures := 0
var _iconen := FileAccess.get_file_as_string("res://scripts/input/wiel_iconen.gd")
var m: Node
var pc: PadController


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


func _open() -> void:
	_knop(JOY_BUTTON_LEFT_STICK, true)
	await _wait(20)
	for b: Dictionary in pc.wiel.bladen:
		for k: Dictionary in b["knoppen"]:
			if not _iconen.contains('"%s"' % k.get("icoon", "?")):
				_assert(false, "icoon ontbreekt voor " + str(k["naam"]))


func _los() -> void:
	_knop(JOY_BUTTON_LEFT_STICK, false)
	await _wait(6)


## Blader naar de knop met deze naam en wijs hem met de rechterstick aan; de stick gaat daarna terug naar het midden.
func _wijs(naam: String) -> bool:
	for b in pc.wiel.bladen.size():
		var lijst := pc.wiel.knoppen()
		for i in lijst.size():
			if str(lijst[i]["naam"]) == naam:
				var r := Vector2.from_angle(-PI * 0.5 + TAU * i / lijst.size())
				_as(JOY_AXIS_RIGHT_X, r.x)
				_as(JOY_AXIS_RIGHT_Y, r.y)
				await _wait(3)
				_as(JOY_AXIS_RIGHT_X, 0.0)
				_as(JOY_AXIS_RIGHT_Y, 0.0)
				await _wait(3)
				return pc.wiel.gekozen().get("naam", "") == naam
		await _tik(JOY_BUTTON_DPAD_RIGHT)
	return false


## Hele beweging: openen, aanwijzen, loslaten.
func _kies(naam: String) -> void:
	await _open()
	_assert(await _wijs(naam), "in het wiel: " + naam)
	await _los()


func _run() -> void:
	Engine.max_fps = 60
	root.size = Vector2i(1280, 720)
	var gs: Node = root.get_node("GameState")
	gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(10)
	m = current_scene
	pc = root.get_node("PadController")
	var st: Dictionary = m.input_state

	print("=== te voet ===")
	await _tik(JOY_BUTTON_A)
	await _open()
	_assert(not pc.wiel.is_open(), "te voet geen wiel (L3 = rennen)")
	await _los()

	print("=== in de vlet ===")
	m.walker._board()
	await _wait(5)
	_assert(pc.situatie() == "zeilen" and m.walker.moor != null, "aan boord, vast aan de steiger")
	_assert(Pad.tekst(m.hud._flash_text).contains("L3 vasthouden = losgooien") and not Pad.tekst(m.hud._flash_text).contains("9 ="), "de tip noemt het wiel")
	var auto: bool = st["auto_hike"]
	await _tik(JOY_BUTTON_LEFT_STICK)
	_assert(st["auto_hike"] != auto and not pc.wiel.is_open(), "L3 kort = vanzelf uitzitten, zoals eerst")
	auto = st["auto_hike"]
	await _open()
	_assert(pc.wiel.is_open() and not paused, "L3 vasthouden = wiel open, spel loopt door")
	await _los()
	_assert(not pc.wiel.is_open() and st["auto_hike"] == auto and m.walker.moor != null, "niets aangewezen = er gebeurt niets")

	var yaw: float = m.cam_yaw
	await _open()
	_assert(await _wijs("Losgooien"), "in het wiel: Losgooien")
	_assert(is_equal_approx(m.cam_yaw, yaw), "de camera draait niet mee tijdens het kiezen")
	await _los()
	_assert(m.walker.moor == null, "losgegooid")
	_assert(st["main_hoist"] == 0.0 and st["jib_hoist"] == 0.0, "aan de steiger zijn de zeilen gestreken")
	await _kies("Grootzeil hijsen")
	_assert(st["main_hoist"] == 1.0, "grootzeil gehesen")
	await _kies("Grootzeil strijken")
	_assert(st["main_hoist"] == 0.0, "en weer gestreken")
	await _kies("Fok hijsen")
	_assert(st["jib_hoist"] == 1.0, "fok gehesen")
	await _kies("Wrikken")
	_assert(bool(st["wrikstand"]), "klaar om te wrikken")
	_as(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(5)
	_assert(float(st["wrik"]) > 0.9, "RT wrikt")
	_as(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_as(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _wait(5)
	_assert(float(st["wrik"]) < -0.9, "LT wrikt achteruit")
	_as(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _kies("Stoppen met wrikken")
	_assert(st["main_hoist"] == 1.0 and st["jib_hoist"] == 1.0, "zeilen weer op")
	await _kies("Water hozen")
	_assert(bool(st["bailing"]), "hozen")

	print("=== bladen, trim en annuleren ===")
	await _open()
	var voor: float = st["sheet"]
	_as(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_as(JOY_AXIS_LEFT_X, 0.9)
	await _wait(25)
	_as(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_as(JOY_AXIS_LEFT_X, 0.0)
	_assert(float(st["sheet"]) < voor - 0.02 and absf(float(st["player"])) > 0.1, "met het wiel open blijf je sturen en de schoot aantrekken")
	await _tik(JOY_BUTTON_RIGHT_SHOULDER)
	_assert(pc.wiel.blad == 1, "RB = volgend blad")
	await _tik(JOY_BUTTON_LEFT_SHOULDER)
	await _tik(JOY_BUTTON_DPAD_LEFT)
	_assert(pc.wiel.blad == pc.wiel.bladen.size() - 1, "links bladeren gaat rond")
	_assert(await _wijs("Piekeval"), "in het wiel: Piekeval")
	var piek: float = st["piekeval"]
	var schoot: float = st["sheet"]
	_as(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(20)
	_as(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _wait(2)
	_assert(float(st["piekeval"]) > piek + 0.05 and is_equal_approx(st["sheet"], schoot), "RT trimt de piekeval (%.2f -> %.2f), de schoot blijft staan" % [piek, st["piekeval"]])
	_assert(await _wijs("Uitzitten"), "in het wiel: Uitzitten")
	_as(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _wait(20)
	_as(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _wait(2)
	_assert(float(st["crew_hike_z"]) < -0.05 and not bool(st["auto_hike"]), "LT = uitzitten naar bakboord")
	await _los()
	await _open()
	_assert(await _wijs("Grafieken"), "in het wiel: Grafieken")
	await _tik(JOY_BUTTON_A)
	_assert(m.hud.meetpaneel == 2 and pc.wiel.is_open(), "A = doen, wiel blijft open")
	await _los()
	_assert(m.hud.meetpaneel == 2, "loslaten doet het niet nog een keer")
	await _open()
	await _wijs("Druk op het zeil")
	await _tik(JOY_BUTTON_B)
	await _los()
	_assert(not m.heatmap_on and not pc.wiel.is_open(), "B = toch niet")
	await _kies("Uitlegpijlen")
	_assert(m.explain.active, "uitlegpijlen aan")
	var kracht: int = m.wind_level
	await _kies("Meer wind")
	_assert(m.wind_level == kracht + 1, "meer wind")
	await _kies("Boordpaneel")
	_assert(m.paneel.is_open() and pc.situatie() == "menu", "boordpaneel open")
	await _tik(JOY_BUTTON_B)
	await _open()
	await _tik(JOY_BUTTON_START)
	_assert(pc.menu.is_open() and not pc.wiel.is_open(), "Menu-knop gaat voor: wiel dicht")
	await _los()
	await _tik(JOY_BUTTON_B)

	print("=== motorboten ===")
	await _kies("Naar de RIB")
	_assert(m.tender.driving and pc.situatie() == "rib", "in de RIB")
	_as(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(30)
	await _open()
	_assert(await _wijs("Motor uittrimmen") and m.tender.throttle_cmd > 0.5, "wiel open: het gas blijft staan")
	_as(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _los()
	await _wait(5)
	_assert(is_equal_approx(m.tender.rib.trim, 1.0), "motor uitgetrimd")
	await _kies("RIB opruimen")
	_assert(not m.tender.driving, "uit de RIB")
	for sm: Node in [m.thor, m.wachtschip]:
		if sm == null:
			_assert(false, "motorschip aanwezig")
			continue
		sm._neem_wiel()
		await _wait(5)
		await _kies("Motor starten")
		_assert(sm.ship.running, "motor loopt")
		_assert(pc.lagen._tip.visible, "de melding is te zien, ook zonder zeil-HUD")
		await _kies("Trossen losgooien")
		_assert(not sm.moored, "trossen los")
		await _kies("Scheepshoorn")
		await _wait(5)
		_assert(sm._hoorn, "hoorn klinkt")
		await _wait(90)
		_assert(not sm._hoorn, "en stopt vanzelf")
		if sm == m.wachtschip:
			_assert(sm.lijnen.aantal_vast() == 0, "alle landvasten los")
			for i in 4:
				var lijn: String = ["Voorlijn", "Voorspring", "Achterspring", "Achterlijn"][i]
				await _kies(lijn + " vast")
				_assert(sm.lijnen.vast[i] and sm.lijnen.aantal_vast() == 1, "alleen de %s vast" % lijn.to_lower())
				await _kies(lijn + " los")
				_assert(not sm.lijnen.vast[i], "en weer los")
			await _kies("Stuurhut omlaag")
			_assert(sm.hut_doel > 0.5, "stuurhut gaat omlaag")
		await _kies("Motor stoppen")
		_assert(not sm.ship.running, "motor uit")
		await _kies("Stuurwiel loslaten")
		_assert(not sm.driving and m.walker.on_foot, "stuurwiel los")
	print("DONE: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)
