extends SceneTree
## Zeilschool Harderhaven: losgooien, achteruit de box uit duwen, de neus met één lijn aan de paal en daar de zeilen hijsen.
## Run: godot --headless --path . --script res://tests/test_paal_lijn.gd

const DT := 1.0 / 60.0
var _fouten := 0
var m: Node
var w: Walker


func _check(goed: bool, t: String) -> void:
	print("  [PASS] " if goed else "  [FAIL] ", t)
	_fouten += 0 if goed else 1


func _initialize() -> void:
	_run.call_deferred()


func _knop(code: Key, neer: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = neer
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _toets(code: Key) -> void:
	_knop(code, true)
	await process_frame
	_knop(code, false)
	await process_frame


## Laat het spel sec seconden lopen, of tot tot() waar is. Geeft de seconden terug.
func _speel(sec: float, tot := Callable()) -> float:
	var n := 0
	while n < sec * 60.0 and not (tot.is_valid() and tot.call()):
		m._process(DT)
		n += 1
		if n % 60 == 0:
			await process_frame
	return n * DT


func _neus() -> Vector2:
	var b: Vector3 = m.phys.get_boat_transform() * Sleep.BOEG
	return Vector2(b.x, b.z)


func _uit_de_wind() -> float:
	return absf(rad_to_deg(angle_difference(m.env.wind_from, m.phys.get_compass_heading())))


func _lijn() -> float:
	var l: Dictionary = w.neuslijn
	return NeusLijn.paal(l).distance_to(m.phys.get_boat_transform() * Sleep.BOEG) - float(l["lang"])


func _run() -> void:
	print("=== Met de neus aan de paal ===")
	var gs: Node = root.get_node("GameState")
	gs.start(gs.Mode.VRIJ_VAREN)
	gs.kaart = Kaart.HARDERHAVEN
	change_scene_to_file("res://scenes/main.tscn")
	for i in 8:
		await process_frame
	m = current_scene
	m.set_process(false)
	w = m.walker
	var site: MaasgroepSite = m.world_builder.site
	_check(site is HarderhavenSite and site.palen().size() >= 9, "Harderhaven met %d palen" % site.palen().size())
	# aflandig: de wind waait van de steiger naar de palen
	var af := -site.v
	m._set_wind(3)
	m._set_wind_van(atan2(-af.x, af.y))
	var goed := true
	for b: Dictionary in site.berths.filter(func(q: Dictionary) -> bool: return q["kind"] == "vlet"):
		var p := VlootHaven.plek_box(site, b)
		var neus := Vector2(p["x"], p["z"]) + Vector2(sin(p["hdg"]), -cos(p["hdg"])) * 3.4
		goed = goed and not is_nan(site.deck_h(neus.x, neus.y))
	_check(goed, "alle negen Bootjes liggen met de neus naar de steiger")

	w.toggle_board()
	await _speel(0.5)
	_check(m.in_vlet() and w.moor != null, "aan boord, vast in de box")
	_check(w.paal_lijn.keus() == Vector2.INF, "in de box nog geen lijn naar de paal")
	await _toets(KEY_9)
	_check(w.moor == null and w.neuslijn == null and "achteruit" in m.hud._flash_text, "losgegooid, met de tip om achteruit te duwen")
	var stoten: int = m.phys.impact_count
	_knop(KEY_S, true)
	var t := await _speel(40.0, func() -> bool: return w.paal_lijn.keus() != Vector2.INF)
	_check(w.paal_lijn.keus() != Vector2.INF, "S: in %.0f s achteruit tot de neus bij de paal is" % t)
	await _speel(1.0)
	_knop(KEY_S, false)
	await _toets(KEY_9)
	_check(w.neuslijn != null and w.moor == null, "9: de lijn zit om de paal")
	_check(m.phys.impact_count == stoten, "zonder iets te raken")
	_check(w.paal_lijn.vrij(Vector2(w.neuslijn["x"], w.neuslijn["z"])), "met deze wind ligt hij daar vrij")
	await _speel(40.0)
	_check(w.neuslijn != null and _lijn() < 0.3 and _uit_de_wind() < 30.0, "na 40 s ligt hij met de neus in de wind (%.0f graden ernaast), lijn strak (%.2f m rek)" % [_uit_de_wind(), _lijn()])
	m.input_state["sheet"] = 1.0
	m.input_state["jib_sheet"] = 1.0
	await _toets(KEY_Z)
	await _toets(KEY_7)
	await _toets(KEY_8)
	await _speel(8.0)
	var ergst := 0.0
	var rek := 0.0
	for i in 40:
		await _speel(1.0)
		ergst = maxf(ergst, _uit_de_wind())
		rek = maxf(rek, _lijn()) if w.neuslijn != null else 99.0
	_check(float(m.phys.main_hoist) > 0.95 and float(m.phys.jib_hoist) > 0.95 and float(m.input_state["board"]) < 0.5, "zeilen gehesen, zwaard op")
	_check(ergst < 80.0 and rek < 0.4, "en hij blijft aan de paal hangen (hoogstens %.0f graden uit de wind)" % ergst)
	await _toets(KEY_9)
	_check(w.neuslijn == null, "9: weer los van de paal")
	var p0: Vector3 = m.phys.pos
	await _speel(15.0)
	_check(m.phys.trek.is_empty() and m.phys.pos.distance_to(p0) > 2.0, "en hij is vrij (%.1f m)" % m.phys.pos.distance_to(p0))
	m._set_wind_van(atan2(af.x, -af.y))
	_check(not w.paal_lijn.vrij(site.palen()[3]), "aanlandige wind: het spel waarschuwt dat je hier niet vrij ligt")
	w.neuslijn = {"x": m.phys.pos.x, "z": m.phys.pos.z, "lang": 3.0}
	w.start_on_jetty()
	await _speel(1.0)
	_check(w.neuslijn == null and w.moor != null and w.on_foot, "terug naar de steiger: lijn weg, boot in de box")
	print("\n=== DONE: %d failure(s) ===" % _fouten)
	quit(1 if _fouten else 0)
