extends SceneTree
## Headless test voor OeverGroen: riet en gras alleen op de ingetekende plekken, niets op het strand, bij steigers,
## havens en in de vaargeul, en vakken komen en gaan met de camera.
## Run: godot --headless --path . --script res://tests/test_oever.gd

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_go.call_deferred()


## Laadt alle vakken rond p, zonder op beelden te wachten.
func _laad(g: OeverGroen, p: Vector2) -> void:
	for i in 400:
		g.ververs(p)
		if g._taak < 0:
			return
		g._wacht_af()
		g._hang(g._bezig, g._uitkomst)


func _go() -> void:
	var lake := LakeData.new()
	lake.load_from_file("res://data/plas.json")
	var site := MaasgroepSite.new(lake)
	var kaal := site.havens.kaal()
	kaal.append_array(Vaarroute.vaargeul())
	var g := OeverGroen.new()
	g.setup(lake, site, kaal, OmgevingData.soort_beeld)
	root.add_child(g)
	g.set_process(false)

	print("== wat waar staat (elk vierde vak)")
	var kaart := OeverGroen.lees_kaart()
	var riet := 0
	var fout := {"strand": 0, "steiger of haven": 0, "vaargeul": 0, "Maasgroep 18": 0, "riet buiten de kaart": 0}
	var nr := 0
	for k: Vector2i in g._vakken:
		nr += 1
		if nr % 4 != 0:
			continue
		var uit := g.plant(k)
		for naam: String in uit:
			var b: PackedFloat32Array = uit[naam]
			for i in range(0, b.size(), 16):
				# midden van de vierkante meter waar de pol in staat
				var p := (Vector2(k) * OeverGroen.VAK + Vector2(b[i + 3], b[i + 11])).floor() + Vector2.ONE * 0.5
				if lake.is_beach(p.x, p.y, lake.land_sdf(p.x, p.y)):
					fout["strand"] += 1
				if not is_nan(site.havens.deck_h(p.x, p.y)):
					fout["steiger of haven"] += 1
				if site.contains(p.x, p.y, 9.9):
					fout["Maasgroep 18"] += 1
				for v: Array in kaal:
					if Geometry2D.get_closest_point_to_segment(p, v[0], v[1]).distance_to(p) < v[2] - 0.01:
						fout["vaargeul"] += 1
						break
				if naam == "riet":
					riet += 1
					var px := Vector2i(p.floor()) + Vector2i.ONE * OeverGroen.HALF
					if kaart.get_pixelv(px).r8 != OeverGroen.RIET:
						fout["riet buiten de kaart"] += 1
	_assert(riet > 1000, "er staat riet (%d pollen)" % riet)
	for f: String in fout:
		_assert(fout[f] == 0, "niets fout: %s (%d)" % [f, fout[f]])

	print("== vakken komen en gaan")
	var dam := Vector2(545, 45)
	_laad(g, dam)
	var n := g.geladen.size()
	_assert(n > 5 and g.aantal("riet") > 500, "riet langs de dam (%d vakken, %d pollen)" % [n, g.aantal("riet")])
	var goed := true
	for k: Vector2i in g.geladen:
		goed = goed and OeverGroen.afstand(k, dam) <= g._ver
	_assert(goed, "alleen binnen de afstand van het beeldniveau")
	var ver := dam + Vector2(5000, 0)
	_laad(g, ver)
	_assert(g.geladen.is_empty(), "ver weg is alles weer opgeruimd")

	print("== zwaarte")
	var drie := func(m: Mesh) -> int: return m.surface_get_array_len(0) / 3
	var r: Array = g._mesh["riet"]
	_assert(drie.call(r[1]) * 2 < drie.call(r[0]) and drie.call(r[2]) * 8 < drie.call(r[0]), "riet verder weg is lichter (%d, %d, %d driehoeken)" % [drie.call(r[0]), drie.call(r[1]), drie.call(r[2])])
	g.free()
	print("DONE: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)
