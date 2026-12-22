extends SceneTree
## De echte omgeving mag alleen het beeld en het land veranderen: diepte van het water (golven, wind, fysica) blijft precies gelijk.

var fouten := 0

func _ok(goed: bool, tekst: String) -> void:
	print("[PASS] " if goed else "[FAIL] ", tekst)
	fouten += 0 if goed else 1

func _initialize() -> void:
	var lake := LakeData.new()
	lake.load_from_file()
	_ok(OmgevingData.klaar(), "hoogtekaart geladen")
	var punten: Array[Vector2] = []
	for j in range(-1190, 1191, 14):
		for i in range(-1190, 1191, 14):
			if lake.land_sdf(i, j) < 0.0:
				punten.append(Vector2(i, j))
	var met := PackedFloat64Array()
	for p in punten:
		met.append(lake.ground_h(p.x, p.y, lake.land_sdf(p.x, p.y)))
	var gat := 0
	var laag := INF
	var hoog := -INF
	for j in range(-1190, 1191, 14):
		for i in range(-1190, 1191, 14):
			var h := OmgevingData.hoogte(i, j)
			gat += 0 if is_finite(h) else 1
			laag = minf(laag, h)
			hoog = maxf(hoog, h)
	_ok(gat == 0 and laag > -9.0 and hoog < 20.0, "echte hoogtes zonder gaten (%.1f tot %.1f m)" % [laag, hoog])
	var bewaard := OmgevingData.fijn
	OmgevingData.fijn = PackedFloat32Array()
	var anders := 0
	for k in punten.size():
		anders += 0 if lake.ground_h(punten[k].x, punten[k].y, lake.land_sdf(punten[k].x, punten[k].y)) == met[k] else 1
	OmgevingData.fijn = bewaard
	_ok(punten.size() > 1000 and anders == 0, "diepte onder water gelijk aan de oude omgeving (%d punten, %d anders)" % [punten.size(), anders])
	for naam in ["gebouwen.bin", "groen.bin", "bouwwerken.bin", "beeld.bin"]:
		var t := Time.get_ticks_msec()
		var d := OmgevingData.lees(naam)
		_ok(not d.is_empty() and d["delen"].size() > 0, "%s leesbaar (%d ms)" % [naam, Time.get_ticks_msec() - t])
	var o := Omgeving.new()
	root.add_child(o)
	var t1 := Time.get_ticks_msec()
	o.bouw_gebouwen()
	_ok(o.panden > 3000 and o.has_node("KleineWerken"), "%d gebouwen en de kleine werken staan er (%d ms)" % [o.panden, Time.get_ticks_msec() - t1])
	_steigers(lake)
	print("DONE fouten=", fouten)
	quit(1 if fouten else 0)


## Tegen de losse steigers rond de plas bots je, en je kunt erop lopen.
func _steigers(lake: LakeData) -> void:
	var h := Havens.new()
	var lijst: Array = JSON.parse_string(FileAccess.get_file_as_string(Havens.ECHT))["steigers"]
	var env := EnvState.new()
	env.wind_speed = 0.5
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var ph := BoatPhysics.new()
	ph.load_config("res://data/vlet_physics.json")
	ph.init_geometry(model)
	ph.havens = h
	var getest := 0
	var geraakt := 0
	var dek := 0
	for s: Array in lijst:
		var m := Vector2(s[0] + s[2], s[1] + s[3]) * 0.5
		dek += 1 if absf(h.deck_h(m.x, m.y) - 0.55) < 0.2 else 0
		if getest >= 5 or m.distance_to(Vector2(s[0], s[1])) < 3.0:
			continue
		var n := Vector2(s[2] - s[0], s[3] - s[1]).normalized().orthogonal()
		for k: float in [1.0, -1.0]:
			var van := m + n * k * 8.0
			if lake.land_sdf(van.x, van.y) > -5.0 or lake.land_sdf(m.x, m.y) > -3.0 or not h.bij(van.x, van.y).all(func(c: Dictionary) -> bool:
					return Geometry2D.get_closest_point_to_segment(van, c["a"], c["b"]).distance_to(van) > 4.0 + float(c["r"])):
				continue
			var d := -n * k
			ph.reset_state(van.x, van.y, atan2(d.x, -d.y))
			ph.u = 1.2
			var voor := ph.impact_count
			for i in 360:
				ph.step({"rudder": 0.0, "sheet": 1.0}, env, lake, 1.0 / 60.0)
			var over := (Vector2(ph.pos.x, ph.pos.z) - m).dot(d)
			getest += 1
			geraakt += 1 if ph.impact_count > voor and over < 0.0 else 0
			break
	_ok(dek == lijst.size(), "op alle %d steigerstroken kun je lopen" % lijst.size())
	_ok(getest >= 3 and geraakt == getest, "de vlet botst tegen de steigers en vaart er niet doorheen (%d van %d)" % [geraakt, getest])
