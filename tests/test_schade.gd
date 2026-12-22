extends SceneTree
## Schade: echte botsingen in de fysica (hoe harder, hoe erger; hout zachter dan staal; stootwillen helpen; ertegenaan
## liggen telt niet door), de spelregels van SchadeSysteem en de vorm van deuken.
## Run: godot --headless --path . --script res://tests/test_schade.gd

var _fails := 0


func _check(ok: bool, wat: String) -> void:
	print("  [PASS] " if ok else "  [FAIL] ", wat)
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


## Vaar met snelheid v tegen een obstakel. hoek 0 = recht ervoor met de boeg, 90 = met de zij.
func _bots(v: float, mat: String, hoek: float, sec := 6.0, stoot := false, boei := Vector2.ZERO) -> Dictionary:
	var ph := BoatPhysics.new()
	ph.load_config("res://data/vlet_physics.json")
	ph.init_geometry(BootType.model("vlet"))
	ph.meter = SchadeMeter.new()
	ph.meter.stootwillen = stoot
	var env := EnvState.new()
	env.wind_speed = 0.0
	env.rebuild_waves()
	ph.reset_state(0.0, 0.0, 0.0)
	var f := ph.get_forward_xz()
	var s := Vector3(-f.z, 0, f.x)
	var ri := f * cos(deg_to_rad(hoek)) + s * sin(deg_to_rad(hoek))      # hierheen beweegt de boot
	var af := lerpf(3.1, 1.25, sin(deg_to_rad(hoek)))
	var m := Vector2(ri.x, ri.z) * (af + 0.3)
	var langs := Vector2(-ri.z, ri.x) * 6.0
	ph.static_obstacles = [{"a": m - langs, "b": m + langs, "r": 0.3, "mat": mat}]
	ph.u = v * cos(deg_to_rad(hoek))
	ph.v = -v * sin(deg_to_rad(hoek))
	var inp := {"rudder": 0.0, "player": 0.0, "sheet": 1.0, "jib_sheet": 1.0, "main_hoist": 0.0, "jib_hoist": 0.0, "board": 0.0, "crew_count": 2}
	var staat := {"plekken": [], "deuken": []}
	var klappen := 0
	var e := 0.0
	var niveau := 0
	for i in int(sec * 60.0):
		if boei != Vector2.ZERO:      # iets duwt hem ertegenaan en erlangs
			ph.v -= boei.x / 60.0
			ph.u = move_toward(ph.u, boei.y, 0.01)
		ph.step(inp, env, null, 1.0 / 60.0)
		for k in ph.meter.haal():
			if k["soort"] == "klap":
				klappen += 1
				e = maxf(e, k["e"])
			niveau = maxi(niveau, SchadeSysteem.niveau(SchadeSysteem.verwerk(staat, k, i)))
	return {"staat": staat, "klappen": klappen, "e": e, "niveau": niveau}


func _run() -> void:
	print("=== Botsen ===")
	var tabel := {}
	for mat: String in ["hout", "beton", "staal"]:
		for v: float in [0.15, 0.4, 0.8, 1.5, 2.5]:
			for hoek: float in [0.0, 90.0]:
				var b := _bots(v, mat, hoek)
				tabel[[mat, v, hoek]] = b
				var diep := 0.0
				for d: Dictionary in b["staat"]["deuken"]:
					diep = maxf(diep, d["diep"])
				print("    %-5s %.2f m/s %s: %5.0f J, %d klap(pen), niveau %d, %d plekken, deuk %.0f mm" % [mat, v, "boeg" if hoek == 0.0 else "zij ", b["e"], b["klappen"], b["niveau"], b["staat"]["plekken"].size(), diep * 1000.0])
	_check(tabel[["hout", 0.15, 90.0]]["niveau"] == 0 and tabel[["beton", 0.15, 90.0]]["niveau"] == 0, "zacht aanleggen geeft geen schade")
	_check(tabel[["hout", 0.4, 90.0]]["niveau"] <= 1, "0,4 m/s tegen een houten steiger: hoogstens een krasje")
	_check(tabel[["staal", 1.5, 0.0]]["staat"]["deuken"].size() >= 1, "1,5 m/s met de boeg tegen staal: een echte deuk")
	_check(tabel[["hout", 1.5, 0.0]]["niveau"] < tabel[["staal", 2.5, 0.0]]["niveau"], "hout is milder dan staal")
	for hoek: float in [0.0, 90.0]:
		_check(tabel[["staal", 0.4, hoek]]["e"] < tabel[["staal", 0.8, hoek]]["e"] and tabel[["staal", 0.8, hoek]]["e"] < tabel[["staal", 1.5, hoek]]["e"], "harder varen = meer energie (%s)" % ("boeg" if hoek == 0.0 else "zij"))
	var a := _bots(0.9, "beton", 90.0)
	var b := _bots(0.9, "beton", 90.0, 6.0, true)
	_check(b["niveau"] < a["niveau"], "stootwillen helpen: niveau %d in plaats van %d" % [b["niveau"], a["niveau"]])
	var lig := _bots(0.1, "hout", 90.0, 30.0, false, Vector2(0.15, 0.0))
	_check(lig["staat"]["plekken"].is_empty(), "30 s tegen de steiger liggen geeft geen schade")
	var schuur := _bots(0.15, "beton", 90.0, 20.0, false, Vector2(0.5, 0.3))
	print("    grootste klap daarbij: %.0f J" % schuur["e"])
	print("    20 s langs beton schuren: ", schuur["staat"]["plekken"].size(), " plekken, ", schuur["staat"]["deuken"].size(), " deuken")
	_check(schuur["staat"]["plekken"].size() > 0 and schuur["staat"]["plekken"].size() < 14 and schuur["staat"]["deuken"].size() <= 1, "lang schuren geeft krassen en geen stapel deuken (hooguit van de eerste klap)")

	print("=== Regels ===")
	var staat := {"plekken": [], "deuken": []}
	var k := {"soort": "klap", "mat": "staal", "x": 0.5, "z": 0.9, "nx": 0.0, "nz": 1.0, "e": 900.0, "imp": 900.0, "v": 1.2, "vt": 0.0, "stoot": false}
	SchadeSysteem.verwerk(staat, k, 1)
	var een := JSON.stringify(staat)
	_check(staat["deuken"].size() == 1 and staat["plekken"].size() >= 1, "harde klap: deuk met lakschade")
	var weer := {"plekken": [], "deuken": []}
	SchadeSysteem.verwerk(weer, k, 1)
	_check(JSON.stringify(weer) == een, "dezelfde klap geeft precies dezelfde schade")
	var diep0: float = staat["deuken"][0]["diep"]
	SchadeSysteem.verwerk(staat, k, 1)
	_check(staat["deuken"].size() == 1 and staat["deuken"][0]["diep"] > diep0, "nog eens op dezelfde plek: de deuk wordt dieper, er komt er geen bij")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 500:
		k["x"] = rng.randf_range(-2.7, 2.7); k["z"] = rng.randf_range(-0.9, 0.9); k["e"] = rng.randf_range(10.0, 3000.0)
		SchadeSysteem.verwerk(staat, k, i)
	_check(staat["plekken"].size() <= SchadeSysteem.MAX_PLEKKEN and staat["deuken"].size() <= SchadeSysteem.MAX_DEUKEN, "na 500 klappen: %d plekken, %d deuken, %d bytes" % [staat["plekken"].size(), staat["deuken"].size(), JSON.stringify(staat).length()])
	var ids := {}
	for p: Dictionary in staat["plekken"] + staat["deuken"]:
		ids[int(p["id"])] = true
	_check(ids.size() == staat["plekken"].size() + staat["deuken"].size(), "elke schade heeft een eigen nummer")
	_check(JSON.stringify(SchadeSysteem.keur(JSON.parse_string(JSON.stringify(staat)))["deuken"]).length() > 100, "bewaren en teruglezen")
	var rot := SchadeSysteem.keur({"plekken": [{"zone": "rood", "p": [99, 0, 0], "n": [0, 0, 1]}, 7, {"zone": "paars"}, {"zone": "rood", "p": [NAN, 0, 0], "n": [0, 0, 1]}], "deuken": [{"p": [0, 0.3, 0.9], "n": [0, 0, 1], "diep": 5.0, "r": 9.0}]})
	_check(rot["plekken"].is_empty() and rot["deuken"][0]["diep"] <= SchadeSysteem.DIEP_MAX, "onzin van buiten valt weg of wordt begrensd")

	print("=== Deuken ===")
	var g: Node3D = BoatBuilder.new(BootType.model("vlet"), Vector3.UP).build_lelievlet({"crew": false, "opgedoekt": true, "romp_naam": "Zeemeeuw"})["group"]
	var ander: Node3D = BoatBuilder.new(BootType.model("vlet"), Vector3.UP).build_lelievlet({"crew": false, "opgedoekt": true})["group"]
	var hull := g.get_node("vhull") as MeshInstance3D
	var gaaf := hull.mesh
	var deuk := {"p": [0.2, 0.3, 0.9], "n": [0.0, 0.0, 1.0], "r": 0.3, "diep": 0.04, "zaad": 5}
	var w := RompVorm.werk(g)
	RompVorm.reken(w, [deuk])
	RompVorm.zet(w)
	_check(hull.mesh != gaaf and (ander.get_node("vhull") as MeshInstance3D).mesh == gaaf, "alleen deze vlet krijgt een deuk, de andere houdt de gave romp")
	var v0: PackedVector3Array = gaaf.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var a1 := hull.mesh.surface_get_arrays(0)
	var v1: PackedVector3Array = a1[Mesh.ARRAY_VERTEX]
	var n1: PackedVector3Array = a1[Mesh.ARRAY_NORMAL]
	var ver := 0.0
	var diepst := 0.0
	for i in v0.size():
		var d := v0[i].distance_to(v1[i])
		if v0[i].distance_to(Vector3(0.2, 0.3, 0.9)) > 0.31:
			ver = maxf(ver, d)
	for i in range(v0.size(), v1.size()):
		diepst = maxf(diepst, 0.0)
	for q in v1:
		if q.distance_to(Vector3(0.2, 0.3, 0.87)) < 0.1 and q.z > 0.5:
			diepst = maxf(diepst, 0.9 - q.z)
	_check(ver < 1e-5, "buiten de straal beweegt er niets")
	_check(diepst > 0.02 and diepst < 0.09, "de romp is echt ingedeukt (%.0f mm onder het vlak)" % (diepst * 1000.0))
	_check(Array(n1).all(func(n: Vector3) -> bool: return absf(n.length() - 1.0) < 0.02), "alle normalen kloppen")
	_check(_open_randen(a1) <= _open_randen(gaaf.surface_get_arrays(0)), "geen gaten in de romp")
	RompVorm.reken(w, [])
	RompVorm.zet(w)
	_check(hull.mesh == gaaf, "uitgedeukt: weer precies de oude romp")
	g.free()
	ander.free()
	print("DONE %s" % ("FAIL (%d)" % _fails if _fails > 0 else "OK"))
	quit(1 if _fails > 0 else 0)


## Randen die bij maar één driehoek horen, gemeten op plek (de huid is per plaat los).
func _open_randen(a: Array) -> int:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var tel := {}
	for t in range(0, ix.size(), 3):
		for e in 3:
			var p := Vector3i((v[ix[t + e]] * 20000.0).round())
			var q := Vector3i((v[ix[t + (e + 1) % 3]] * 20000.0).round())
			if p == q:
				continue
			var k := [p, q] if p < q else [q, p]
			tel[k] = int(tel.get(k, 0)) + 1
	var uit := 0
	for k: Array in tel:
		if tel[k] == 1:
			uit += 1
	return uit
