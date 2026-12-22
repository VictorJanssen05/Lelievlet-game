extends SceneTree
## Headless test: boxpalen (meerpalen) staan als botsbare ronde obstakels in MaasgroepSite.obstacles(),
## overlappen geen ligplaats, en BoatPhysics stopt/kaatst af tegen een paal (ook dwars tussen twee contourpunten
## door en als de paal ooit binnen de rompcontour terechtkomt).
## Run: godot --headless --path . --script res://tests/test_boxpalen.gd

const DT := 1.0 / 60.0
var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("=== Boxpalen botsing ===")
	var lake := LakeData.new()
	lake.load_from_file("res://data/plas.json")
	var site := MaasgroepSite.new(lake)
	var obs := site.obstacles(true)

	# 1. Elke boxpaal zit in static_obstacles en ligt vrij van alle boten in hun box
	var palen: Array[Vector2] = []
	for b: Dictionary in site.berths:
		var paal: Variant = MaasgroepSite.box_paal(b, site.berths)
		if paal == null:
			continue
		var pw := site.to_world((paal as Vector2).x, (paal as Vector2).y)
		palen.append(pw)
		var gevonden := obs.any(func(o: Dictionary) -> bool:
			return (o["a"] as Vector2).distance_to(pw) < 1e-4 and (o["b"] as Vector2).distance_to(pw) < 1e-4 and absf(float(o["r"]) - MaasgroepSite.PAAL_R) < 1e-4
		)
		_assert(gevonden, "paal bij %s (a %.2f, d %.2f) staat in site.obstacles()" % [b["kind"], (paal as Vector2).x, (paal as Vector2).y])
	_assert(palen.size() >= 10, "aantal boxpalen >= 10 (%d)" % palen.size())

	var min_speling := INF
	for b: Dictionary in site.berths:
		var kind: String = b["kind"]
		if kind == "wachtschip":
			continue
		var hb := MaasgroepSite.SCHOUW_BREED if kind == "schouw" else (1.495 if kind == "thor" else MaasgroepSite.VLET_HALF_BEAM)
		var hl := 3.05 if kind == "schouw" else (3.885 if kind == "thor" else MaasgroepSite.VLET_HALF_LEN)
		var dir: Vector2 = b["dir"]
		var p_a := site.to_world(float(b["a"]) - dir.x * (hl - hb), float(b["d"]) - dir.y * (hl - hb))
		var p_b := site.to_world(float(b["a"]) + dir.x * (hl + 3.0), float(b["d"]) + dir.y * (hl + 3.0))
		for pw: Vector2 in palen:
			var dist := Geometry2D.get_closest_point_to_segment(pw, p_a, p_b).distance_to(pw)
			min_speling = minf(min_speling, dist - hb - MaasgroepSite.PAAL_R)
	_assert(min_speling > 0.05, "alle boxpalen liggen vrij van elke boot die recht zijn box uitvaart (min. speling %.3f m)" % min_speling)

	# 2. Meetkundige test van BoatPhysics._paal_hull_hit (ook omgekeerde winding en paal binnenin)
	var vierkant := PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)])
	var h_out := BoatPhysics._paal_hull_hit(vierkant, Vector2(0.0, 1.05), 0.11)
	_assert(not h_out.is_empty() and (h_out["n"] as Vector2).y < -0.9 and absf(float(h_out["pen"]) - 0.06) < 1e-4, "paal op het midden van een rand wordt geraakt en duwt naar binnen")
	var h_in := BoatPhysics._paal_hull_hit(vierkant, Vector2(0.0, 0.94), 0.11)
	_assert(not h_in.is_empty() and (h_in["n"] as Vector2).y < -0.9 and absf(float(h_in["pen"]) - 0.17) < 1e-4, "paal binnenin de rand duwt nog steeds naar buiten")
	var h_mis := BoatPhysics._paal_hull_hit(vierkant, Vector2(0.0, 1.15), 0.11)
	_assert(h_mis.is_empty(), "paal buiten bereik geeft geen botsing")
	var vierkant_rev := PackedVector2Array([Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)])
	var h_rev := BoatPhysics._paal_hull_hit(vierkant_rev, Vector2(0.0, 0.94), 0.11)
	_assert(not h_rev.is_empty() and (h_rev["n"] as Vector2).y < -0.9, "omgekeerde winding duwt ook de goede kant op")

	# 3. Echte BoatPhysics recht op een boxpaal af (boeg) en dwars tussen twee contourpunten door
	var env := EnvState.new()
	env.wind_speed = 0.0
	var phys := BoatPhysics.new()
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	var paal_pos := Vector2(10.0, 0.0)
	phys.static_obstacles = [{"a": paal_pos, "b": paal_pos, "r": MaasgroepSite.PAAL_R}]
	var inp := {"rudder": 0.0, "sheet": 1.0, "jib_sheet": 1.0, "main_hoist": 0.0, "jib_hoist": 0.0, "board": 0.0}

	# 3a. Met de boeg recht op de paal af (boeg op x = 2.875)
	phys.reset_state(5.5, 0.0, PI * 0.5)   # boeg naar Oost (+X)
	phys.u = 2.2
	var min_u_boeg := 2.2
	var diepste_binnen := 0.0
	for i in 240:
		phys.step(inp, env, null, DT)
		min_u_boeg = minf(min_u_boeg, phys.u)
		var f3 := Vector2(sin(phys.get_compass_heading()), -cos(phys.get_compass_heading()))
		var s3 := Vector2(-f3.y, f3.x)
		var hw := PackedVector2Array()
		for lp in phys.hull_outline:
			hw.append(Vector2(phys.pos.x + f3.x * lp.x + s3.x * lp.y, phys.pos.z + f3.y * lp.x + s3.y * lp.y))
		if Geometry2D.is_point_in_polygon(paal_pos, hw):
			var d_rand := INF
			for k in hw.size():
				d_rand = minf(d_rand, Geometry2D.get_closest_point_to_segment(paal_pos, hw[k], hw[(k + 1) % hw.size()]).distance_to(paal_pos))
			diepste_binnen = maxf(diepste_binnen, d_rand)
	_assert(phys.impact_count > 0, "boeg tegen boxpaal: botsing geregistreerd (%d)" % phys.impact_count)
	_assert(min_u_boeg < 0.6 and diepste_binnen < 0.25, "boeg remt hard af op de paal en glijdt erlangs (u min = %.2f m/s, max in romp = %.2f m)" % [min_u_boeg, diepste_binnen])
	_assert(not is_nan(phys.pos.x), "fysica blijft stabiel na boegbotsing")

	# 3b. Dwars op de paal af, precies tussen twee contourpunten in (x = 0.25 -> midden tussen 0.0 en 0.5!)
	var paal_dwars := Vector2(0.25, 2.2)
	phys.static_obstacles = [{"a": paal_dwars, "b": paal_dwars, "r": MaasgroepSite.PAAL_R}]
	phys.reset_state(0.0, 0.0, PI * 0.5)   # boeg naar +X, stuurboord naar +Z
	phys.v = -1.6                          # in BoatPhysics is v langs port (-Z), dus -1.6 = naar stuurboord (+Z)
	phys.impact_count = 0
	var max_z := 0.0
	for i in 240:
		phys.step(inp, env, null, DT)
		max_z = maxf(max_z, phys.pos.z)
	_assert(phys.impact_count > 0, "dwars tussen twee contourpunten: botsing geregistreerd (%d)" % phys.impact_count)
	_assert(max_z + 0.93 < paal_dwars.y + 0.05, "boot glijdt dwars niet door de boxpaal heen (SB max z = %.2f vs paal %.2f)" % [max_z + 0.93, paal_dwars.y])
	_assert(not is_nan(phys.pos.z), "fysica blijft stabiel na dwarsbotsing")

	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)
