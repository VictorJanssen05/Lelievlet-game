extends SceneTree
## Headless test: de jachthavens ten zuiden van Maasgroep 18 (Havens) en de blauw-witte boten van Stella Maris.
## Run: godot --headless --path . --script res://tests/test_havens.gd

const DT := 1.0 / 60.0
var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_run.call_deferred()


## Kleinste vrije ruimte (m) tussen punt p en alles in de havens.
func _vrij(h: Havens, p: Vector2) -> float:
	var best := INF
	for c: Dictionary in h.bij(p.x, p.y):
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, c["a"], c["b"]).distance_to(p) - float(c["r"]))
	return best


## Vaar vanaf `van` recht op `naar` af; geeft [botsingen, kleinste afstand van het rompmidden tot naar].
func _ram(ph: BoatPhysics, env: EnvState, lake: LakeData, van: Vector2, naar: Vector2, vaart: float) -> Array:
	var d := (naar - van).normalized()
	ph.reset_state(van.x, van.y, atan2(d.x, -d.y))
	ph.u = vaart
	var n := ph.impact_count
	var dicht := INF
	for i in 240:
		ph.step({"rudder": 0.0, "sheet": 1.0}, env, lake, DT)
		dicht = minf(dicht, Vector2(ph.pos.x, ph.pos.z).distance_to(naar))
	return [ph.impact_count - n, dicht]


func _run() -> void:
	print("=== Jachthavens en Stella Maris ===")
	var lake := LakeData.new()
	lake.load_from_file()
	var site := MaasgroepSite.new(lake)
	var h := site.havens
	_assert(h.steigers.size() > 150 and h.boten.size() > 250, "%d steigerdelen en %d boten geladen" % [h.steigers.size(), h.boten.size()])

	# Boten in het water liggen in het water, boten op de kant op de kant
	var fout_water := 0
	var fout_wal := 0
	for b: Dictionary in h.boten:
		var p: Vector2 = b["p"]
		var sdf := lake.land_sdf(p.x, p.y)
		if b["wal"] == 0 and sdf > 0.0:
			fout_water += 1
		elif b["wal"] == 1 and sdf < 0.0:
			fout_wal += 1
	_assert(fout_water == 0 and fout_wal == 0, "geen boot half op de kant (%d) of met zijn bok in het water (%d)" % [fout_water, fout_wal])

	# De vakken geven alles wat binnen bereik ligt
	var mist := 0
	for k in range(0, h.boten.size(), 7):
		var b: Dictionary = h.boten[k]
		if b["wal"] != 0:
			continue
		for hoek in 8:
			var p: Vector2 = b["p"] + Vector2.from_angle(TAU * hoek / 8.0) * (Havens.BEREIK - 0.1)
			var c := Havens.capsule(b)
			var gevonden := false
			for o: Dictionary in h.bij(p.x, p.y):
				gevonden = gevonden or ((o["a"] as Vector2).is_equal_approx(c["a"]) and (o["b"] as Vector2).is_equal_approx(c["b"]))
			mist += int(not gevonden)
	_assert(mist == 0, "elke boot binnen %.0f m staat in het vak (%d gemist)" % [Havens.BEREIK, mist])

	# Lopen over een steiger, niet ernaast
	var st: Dictionary = h.steigers[0]
	var mid: Vector2 = (st["a"] + st["b"]) * 0.5
	var dwars := ((st["b"] - st["a"]) as Vector2).normalized().orthogonal() * (float(st["r"]) + 0.3)
	_assert(absf(site.deck_h(mid.x, mid.y) - Havens.DEK_H) < 1e-4 and site.on_jetty(mid.x, mid.y), "op een steiger in de jachthaven kun je lopen")
	var naast := mid + dwars
	_assert(is_nan(h.deck_h(naast.x, naast.y)) or h.deck_h(naast.x, naast.y) == Havens.DEK_H, "naast de steiger is water of een andere steiger")

	# Vrij houden: eigen ligplaatsen, de vaargeul naar de botenhelling, de parkoersen
	var krap := INF
	for b: Dictionary in site.berths:
		krap = minf(krap, _vrij(h, site.to_world(b["a"], b["d"])))
	_assert(krap > 4.0, "onze ligplaatsen liggen vrij van de buren (%.1f m)" % krap)
	krap = INF
	for d in range(-10, 60):
		krap = minf(krap, _vrij(h, site.to_world(20.5, d)))
	_assert(krap > 2.0, "vaargeul naar de botenhelling is vrij (%.1f m)" % krap)
	for c: Dictionary in CourseLoader.load_all(lake, CourseLoader.COURSE_DIR, ""):
		krap = INF
		var p: Vector2 = c["start"]["pos"]
		for g: Dictionary in c["gates"]:      # rechte lijn van punt naar punt
			var q: Vector2 = g["center"]
			var n := maxi(1, int(p.distance_to(q) / 3.0))
			for i in n + 1:
				krap = minf(krap, _vrij(h, p.lerp(q, float(i) / n)))
			p = q
		_assert(krap > 5.0, "parkoers %s ligt vrij van de jachthavens" % c["id"])

	# Botsen met een afgemeerde boot en met een steiger, midden op het water ervoor
	var env := EnvState.new()
	env.wind_speed = 0.5
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var ph := BoatPhysics.new()
	ph.load_config("res://data/vlet_physics.json")
	ph.init_geometry(model)
	ph.havens = h
	var geraakt := 0
	var getest := 0
	for b: Dictionary in h.boten:
		if b["wal"] != 0 or b["soort"] != "m" or getest >= 4:
			continue
		var boeg := Vector2(cos(float(b["yaw"])), -sin(float(b["yaw"])))
		var van: Vector2 = b["p"] + boeg * (float(b["lengte"]) * 0.5 + 7.0)
		if lake.land_sdf(van.x, van.y) > -4.0 or _vrij(h, van) < 3.2:
			continue
		getest += 1
		var r := _ram(ph, env, lake, van, b["p"], 2.5)
		if int(r[0]) > 0 and float(r[1]) > float(b["breed"]) * 0.5 + 1.5:
			geraakt += 1
	_assert(getest == 4 and geraakt == 4, "op %d van de %d boten gebotst, nergens doorheen" % [geraakt, getest])
	_assert(is_finite(ph.pos.x), "fysica blijft stabiel")

	# Stella Maris: blauwe vletten, sleepboot en kajuitzeilboot, en je botst ertegen
	var soorten := {}
	for b: Dictionary in site.berths:
		soorten[b["kind"]] = int(soorten.get(b["kind"], 0)) + 1
	_assert(soorten.get("blauw") == 5 and soorten.get("sleper") == 1 and soorten.get("kajuit") == 1, "Stella Maris: 5 blauwe vletten, een sleepboot en een kajuitzeilboot")
	var vast := site.obstacles()
	var raak := 0
	for i in vast.size():
		for j in i:
			var q := BoatPhysics.closest_points_segments(vast[i]["a"], vast[i]["b"], vast[j]["a"], vast[j]["b"])
			var l := site.to_local(((q[0] + q[1]) * 0.5).x, ((q[0] + q[1]) * 0.5).y)
			# alleen de boten van Stella Maris (straal van een boot, noordkant)
			if l.x < 1.5 and l.y > 0.3 and float(vast[i]["r"]) != float(vast[j]["r"]) and i >= vast.size() - _boten(site) \
					and (q[0] as Vector2).distance_to(q[1]) < float(vast[i]["r"]) + float(vast[j]["r"]) - 0.01:
				raak += 1
				print("    raakt: ", vast[i], " ", vast[j])
	_assert(raak == 0, "geen boot van Stella Maris door een steiger, kade of andere boot (%d)" % raak)

	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)


func _boten(site: MaasgroepSite) -> int:
	return site.berths.filter(func(b: Dictionary) -> bool: return not b.has("boot")).size()
