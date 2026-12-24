extends SceneTree
## De drie palen bij het eilandje voor Maasgroep 18: plek, botsing, één vletlengte vaarwater, en met één lijn vanaf de neus
## vastliggen om de zeilen te hijsen.
## Run: godot --headless --path . --script res://tests/test_eilandpalen.gd

const DT := 1.0 / 60.0
var _fouten := 0
var m: Node
var w: Walker


func _check(goed: bool, t: String) -> void:
	print("  [PASS] " if goed else "  [FAIL] ", t)
	_fouten += 0 if goed else 1


func _initialize() -> void:
	_run.call_deferred()


func _toets(code: Key) -> void:
	for neer: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = neer
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame


func _speel(sec: float) -> void:
	for n in int(sec * 60.0):
		m._process(DT)
		if n % 60 == 0:
			await process_frame


## Zet de vlet stil neer met de neus op deze plek; koers = kompas.
func _leg(neus: Vector2, koers: float) -> void:
	var p := neus - Vector2(sin(koers), -cos(koers)) * Sleep.BOEG.x
	m.phys.reset_state(p.x, p.y, koers)


func _uit_de_wind() -> float:
	return absf(rad_to_deg(angle_difference(m.env.wind_from, m.phys.get_compass_heading())))


func _run() -> void:
	print("=== De drie palen bij het eilandje ===")
	var gs: Node = root.get_node("GameState")
	gs.start(gs.Mode.VRIJ_VAREN)
	gs.kaart = Kaart.PLAS
	change_scene_to_file("res://scenes/main.tscn")
	for i in 8:
		await process_frame
	m = current_scene
	m.set_process(false)
	w = m.walker
	var site: MaasgroepSite = m.world_builder.site
	var palen := MaasgroepSite.EILANDPALEN
	var goed := true
	for p in palen:
		goed = goed and site.palen().has(p) and m.lake.land_sdf(p.x, p.y) < -3.0 and site.havens.bij(p.x, p.y).all(func(o: Dictionary) -> bool:
			return Geometry2D.get_closest_point_to_segment(p, o["a"], o["b"]).distance_to(p) > float(o["r"]) + 2.0)
		goed = goed and m.phys.static_obstacles.any(func(o: Dictionary) -> bool: return o["a"] == p and o["b"] == p)
	_check(palen.size() == 3 and goed, "drie palen vrij in het water, en je botst ertegen")
	var gat: float = -m.lake.land_sdf(palen[0].x, palen[0].y)
	_check(absf(gat - 2.0 * MaasgroepSite.VLET_HALF_LEN) < 0.8, "tussen het eilandje en de eerste paal: %.1f m, een vletlengte" % gat)

	w.toggle_board()
	await _speel(0.5)
	await _toets(KEY_9)      # los uit de box
	# tussen het eilandje en de eerste paal door
	var weg: Vector2 = m.lake.land_grad(palen[0].x, palen[0].y).normalized()
	var midden := palen[0] + weg * (gat - 3.1)
	var langs := Vector2(-weg.y, weg.x)
	m._set_wind(1)
	var stoten: int = m.phys.impact_count
	_leg(midden - langs * 5.0, atan2(langs.x, -langs.y))
	m.phys.u = 1.5
	await _speel(9.0)
	var gevaren := (Vector2(m.phys.pos.x, m.phys.pos.z) - midden).dot(langs)
	_check(gevaren > 0.0 and m.phys.impact_count == stoten, "een vlet kan ertussendoor zonder iets te raken (%.1f m voorbij de paal)" % gevaren)

	# westenwind: aan de middelste paal
	m._set_wind(3)
	m._set_wind_van(deg_to_rad(270.0))
	_leg(palen[1] + Vector2(1.6, 0.0), deg_to_rad(270.0))
	await _speel(0.2)
	_check(w.paal_lijn.keus() == palen[1], "met de neus bij de middelste paal kan de lijn eromheen")
	_check(w.paal_lijn.vrij(palen[1]), "met westenwind ligt hij daar vrij")
	stoten = m.phys.impact_count
	await _toets(KEY_9)
	_check(w.neuslijn != null and w.moor == null, "9: de lijn zit om de paal")
	m.input_state["sheet"] = 1.0
	m.input_state["jib_sheet"] = 1.0
	m.input_state["board"] = 0.0
	await _toets(KEY_7)
	await _toets(KEY_8)
	var ergst := 0.0
	for i in 45:
		await _speel(1.0)
		ergst = maxf(ergst, _uit_de_wind())
	_check(float(m.phys.main_hoist) > 0.95 and float(m.phys.jib_hoist) > 0.95, "zeilen gehesen")
	_check(w.neuslijn != null and ergst < 80.0, "en hij blijft aan de paal hangen (hoogstens %.0f graden uit de wind)" % ergst)
	_check(m.phys.impact_count == stoten, "zonder een paal of het eilandje te raken")
	await _toets(KEY_9)
	_check(w.neuslijn == null, "9: weer los")
	m._set_wind_van(deg_to_rad(200.0))
	_check(not w.paal_lijn.vrij(palen[0]), "zuidzuidwestenwind: het spel waarschuwt dat je tegen het eilandje drijft")
	m._set_wind_van(deg_to_rad(0.0))
	_check(not w.paal_lijn.vrij(palen[0]) and w.paal_lijn.vrij(palen[2]), "noordenwind: alleen aan de zuidelijke paal lig je vrij")
	print("\n=== DONE: %d failure(s) ===" % _fouten)
	quit(1 if _fouten else 0)
