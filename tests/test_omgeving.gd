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
	print("DONE fouten=", fouten)
	quit(1 if fouten else 0)
