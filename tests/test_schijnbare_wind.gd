extends SceneTree
## Ware en schijnbare wind zoals het kompas ze toont. Run: godot --headless --path . --script res://tests/test_schijnbare_wind.gd

var _fouten := 0


func _assert(goed: bool, t: String) -> void:
	print("  [PASS] " if goed else "  [FAIL] ", t)
	if not goed:
		_fouten += 1


## Eén stap met deze koers t.o.v. de ware wind en deze snelheid; geeft [ware hoek, schijnbare hoek] in graden (+ = stuurboord).
func _hoeken(env: EnvState, p: BoatPhysics, plek: Vector2, twa: float, u: float, naar_lij: float) -> Array:
	var w := env.wind_vec_at(plek.x, plek.y, env.sim_time)
	p.reset_state(plek.x, plek.y, atan2(-w.x, w.y) - deg_to_rad(twa))
	p.u = u
	p.v = naar_lij      # wind van stuurboord: lij is bakboord
	p.step({"sheet": 1.0, "jib_sheet": 1.0, "main_hoist": 0.0, "jib_hoist": 0.0}, env, null, 1.0 / 600.0)
	return [rad_to_deg(angle_difference(p.get_compass_heading(), p.wind_van)), rad_to_deg(p.schijn_hoek)]


func _initialize() -> void:
	print("=== Schijnbare wind ===")
	var env := EnvState.new()
	env.wind_speed = 6.2
	env.gust_enabled = true
	env.rebuild_waves()
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var p := BoatPhysics.new()
	p.load_config()
	p.init_geometry(model)
	var ergst := 0.0
	var oud := 0.0
	for i in 60:
		env.sim_time = i * 7.0
		var plek := Vector2(sin(i * 2.4), cos(i * 1.7)) * 500.0
		var h := _hoeken(env, p, plek, 30.0 + i * 2.0, 0.0, 0.0)
		ergst = maxf(ergst, absf(angle_difference(deg_to_rad(h[0]), deg_to_rad(h[1]))))
		oud = maxf(oud, absf(angle_difference(env.wind_from, p.wind_van)))
	_assert(rad_to_deg(ergst) < 1.0, "stil liggend wijzen ware en schijnbare wind hetzelfde aan (ergst %.2f graden)" % rad_to_deg(ergst))
	print("     de wind bij de boot staat tot %.0f graden anders dan het gemiddelde van de plas" % rad_to_deg(oud))
	env.gust_enabled = false
	for twa: float in [50.0, 90.0, 130.0]:
		var rij: Array[float] = []
		for u: float in [0.0, 0.5, 1.0, 1.5, 2.0]:
			var h := _hoeken(env, p, Vector2.ZERO, twa, u, 0.0)
			rij.append(h[0] - h[1])
		var stijgt := true
		for i in range(1, rij.size()):
			stijgt = stijgt and rij[i] > rij[i - 1] + 1.0
		_assert(stijgt, "TWA %d: hoe harder je vaart, hoe verder schijnbaar naar voren komt (%s graden bij 0 / 1 / 2 / 3 / 4 kn)" % [twa, " / ".join(rij.map(func(x: float) -> String: return "%.0f" % x))])
	for twa: float in [50.0, 90.0]:
		var zonder := _hoeken(env, p, Vector2.ZERO, twa, 1.2, 0.0)
		var met := _hoeken(env, p, Vector2.ZERO, twa, 1.2, 0.8)
		_assert(met[0] - met[1] > zonder[0] - zonder[1] + 0.5, "TWA %d: met veel drift nog verder (%.1f -> %.1f graden)" % [twa, zonder[0] - zonder[1], met[0] - met[1]])
	print("DONE: %d failures" % _fouten)
	quit(1 if _fouten > 0 else 0)
