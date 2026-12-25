extends SceneTree
## Headless test voor het land rond de plas: kruiden en gazon alleen waar ze horen (OnderGroei), het land houdt op bij de
## beschoeiing (Walkant), bankjes en prullenbakken staan op het droge (Meubels) en alle boommodellen zijn er (tools/bomen).
## Run: godot --headless --path . --script res://tests/test_landgroen.gd

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var lake := LakeData.new()
	lake.load_from_file("res://data/plas.json")
	var site := MaasgroepSite.new(lake)
	var kaal := site.havens.kaal()
	kaal.append_array(Vaarroute.vaargeul())

	print("== begroeiing van het land")
	OmgevingData.beelden()      # leest ook de soort ondergrond
	for wat: int in [OnderGroei.Wat.KRUIDEN, OnderGroei.Wat.GAZON]:
		var g := OnderGroei.new()
		g.setup(wat, lake, site, kaal, OmgevingData.soort_beeld)
		root.add_child(g)
		g.set_process(false)
		var maat: float = OnderGroei.VAK[wat]
		var totaal := 0
		var fout := {"water": 0, "strand": 0, "steiger of haven": 0, "Maasgroep 18": 0}
		# een raster van vakken over de hele plas, plus het eilandje voor Maasgroep 18
		var plekken: Array[Vector2] = [Vector2(-492, -36)]
		for x in range(-900, 901, 150):
			for z in range(-900, 901, 150):
				plekken.append(Vector2(x, z))
		for plek in plekken:
			var k := Vector2i((plek / maat).floor())
			var uit := g.plant(k)
			for naam: String in uit:
				var b: PackedFloat32Array = uit[naam]
				totaal += b.size() / 16
				for i in range(0, b.size(), 16):
					var p := (Vector2(k) * maat + Vector2(b[i + 3], b[i + 11])).floor() + Vector2.ONE * 0.5
					var s := lake.land_sdf(p.x, p.y)
					fout["water"] += int(s < 0.0)
					fout["strand"] += int(lake.is_beach(p.x, p.y, s))
					fout["steiger of haven"] += int(not is_nan(site.havens.deck_h(p.x, p.y)))
					fout["Maasgroep 18"] += int(site.contains(p.x, p.y, 0.0))
		_assert(totaal > 500, "%s: %d planten in de steekproef" % [g.name, totaal])
		for waar: String in fout:
			_assert(fout[waar] == 0, "%s: niets op %s (%d)" % [g.name, waar, fout[waar]])
		g.free()

	print("== beschoeiing")
	var wal := Walkant.new()
	_assert(wal.lijnen.size() > 100, "%d stukken beschoeiing" % wal.lijnen.size())
	var hoogte := PackedFloat32Array()
	hoogte.resize(OmgevingData.FIJN_N * OmgevingData.FIJN_N)
	hoogte.fill(0.5)
	wal.verlaag(hoogte, site, lake)
	var buiten := 0
	var land := 0
	for i in hoogte.size():
		if hoogte[i] < 0.0:
			buiten += 1
			var p := Vector2(i % OmgevingData.FIJN_N, i / OmgevingData.FIJN_N) * OmgevingData.FIJN_STAP - Vector2.ONE * OmgevingData.FIJN_HALF
			land += int(lake.land_sdf(p.x, p.y) > 6.0)
	_assert(buiten > 1000, "grond buiten de planken zakt weg (%d punten)" % buiten)
	_assert(land == 0, "nergens midden op het land (%d punten)" % land)

	print("== bankjes, prullenbakken en bordjes")
	var meubels := Meubels.new()
	meubels.bouw(lake, site)
	for soort: String in ["bank", "bak", "wijzer"]:
		_assert(meubels.aantal[soort] > 20, "%s: %d stuks" % [soort, meubels.aantal[soort]])
	meubels.free()

	print("== boommodellen")
	for naam: String in Bos.SOORTEN:
		var vorige := INF
		var goed := true
		for t in BosDichtbij.TREDEN.size():
			var m: ArrayMesh = load(BosDichtbij.MODELLEN + "%s_%d.res" % [naam, t])
			var n := (m.surface_get_array_index_len(0) + m.surface_get_array_index_len(1)) / 3 if m != null and m.get_surface_count() == 2 else 0
			goed = goed and n > 1000 and n < vorige
			vorige = n
		_assert(goed, "%s: stam en blad, elke trede lichter" % naam)
	for naam: String in OnderGroei.KRUIDEN:
		var m: ArrayMesh = load(BosDichtbij.MODELLEN + naam + ".res")
		_assert(m != null and absf(m.get_aabb().end.y - 1.0) < 0.01, "%s is 1 m hoog" % naam)

	print("DONE: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)
