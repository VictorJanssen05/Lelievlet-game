extends SceneTree
## Meet de schaderegels van Godot, voor zeilkern/spel/test_schade.cpp: klappen uit losse contacten, wat die achterlaten, het klussen aan een plek,
## en de vorm van een deuk.
## Run: godot --headless --path . --script res://unreal/gereedschap/meet_schade.gd -- uit=/tmp/zeilkern

const STOF := ["hout", "staal", "beton", "vlet", "boot", "rubber", "grond", "steen"]
const ZONE := ["rood", "geel", "beige", "lak"]
const SOORT := ["schram", "kras", "schuur"]
var _f: FileAccess
var _rng := RandomNumberGenerator.new()

func _initialize() -> void:
	_go.call_deferred()

func _rij(naam: String, w: Array) -> void:
	_f.store_line(naam + " " + " ".join(w.map(func(x: Variant) -> String: return "%.7f" % x if x is float else str(int(x)))))

func _v(a: Variant) -> Array:
	return [float(a[0]), float(a[1]), float(a[2])]

func _go() -> void:
	var map := "/tmp/zeilkern"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("uit="): map = a.trim_prefix("uit=")
	_f = FileAccess.open(map + "/schade_godot.txt", FileAccess.WRITE)
	_rng.seed = 12
	_meter()
	_regels()
	_klussen()
	await _deuken()
	_f.close()
	print("schade gemeten")
	quit()

func _meter() -> void:
	for proef in 40:
		var m := SchadeMeter.new()
		var stof := _rng.randi_range(0, 7)
		var v := _rng.randf_range(0.1, 2.5)
		var langs := _rng.randf_range(-1.0, 1.0)
		_rij("meter", [stof, v, langs])
		for i in 400:
			if i % 200 < 120:
				var f := _rng.randf_range(0.0, 4000.0)
				var c := [Vector2(_rng.randf_range(-2.5, 2.5), 0.9), Vector2(0.1, -0.99), -v * cos(i * 0.03), langs, f, 0.5, 1.0 / 60.0]
				_rij("c", [c[0].x, c[0].y, c[1].x, c[1].y, c[2], c[3], c[4]])
				m.contact("a", STOF[stof], c[0], c[1], c[2], c[3], c[4], c[5], c[6])
			else:
				_rij("los", [])
			m.stap(1.0 / 60.0)
		for k in m.haal():
			_rij("klap", [k["soort"] == "schuur", k["x"], k["z"], k["nx"], k["nz"], float(k.get("e", 0.0)), float(k.get("v", 0.0)), float(k["vt"]), float(k.get("druk", 0.0)), float(k.get("weg", 0.0))])
		_rij("einde", [])

func _regels() -> void:
	for proef in 12:
		var staat := {"plekken": [], "deuken": []}
		_rij("staat", [])
		for i in 60:
			var schuur := _rng.randf() < 0.3
			var stof := _rng.randi_range(0, 6)
			var k := {"soort": "schuur" if schuur else "klap", "mat": STOF[stof], "x": _rng.randf_range(-2.7, 2.7), "z": _rng.randf_range(-0.9, 0.9), "nx": _rng.randf_range(-1.0, 1.0), "nz": 0.0, "stoot": _rng.randf() < 0.3,
				"wal": _rng.randf() < 0.1, "e": pow(_rng.randf(), 3.0) * 4000.0, "v": _rng.randf_range(0.1, 2.5), "vt": _rng.randf_range(-2.0, 2.0), "druk": _rng.randf_range(100.0, 3000.0), "weg": _rng.randf_range(0.1, 0.5)}
			k["nz"] = sqrt(1.0 - k["nx"] * k["nx"]) * signf(k["z"])
			# zoals SchadeSysteem.verwerk het uitrekent
			var zaad := absi(hash([snappedf(k["x"], 0.01), snappedf(k["z"], 0.01), staat["plekken"].size(), staat["deuken"].size(), i])) % 100000
			var n := SchadeSysteem.niveau(SchadeSysteem.verwerk(staat, k, i))
			_rij("doe", [schuur, stof, k["x"], k["z"], k["nx"], k["nz"], k["stoot"], k["wal"], k["e"], k["v"], k["vt"], k["druk"], k["weg"], i, zaad, n])
		if not staat["deuken"].is_empty():
			SchadeSysteem.verbrand(staat, staat["deuken"][0], 99)
		for p: Dictionary in staat["plekken"]:
			_rij("plek", [p["id"], ZONE.find(p["zone"]), SOORT.find(p["soort"]), p["zaad"], float(p["r"]), float(p["ernst"]), float(p["hoek"])] + _v(p["p"]) + _v(p["n"]))
		for d: Dictionary in staat["deuken"]:
			_rij("deuk", [d["id"], d["zaad"], float(d["r"]), float(d["diep"])] + _v(d["p"]) + _v(d["n"]))
		_rij("einde", [])

func _klussen() -> void:
	for proef in 12:
		var zone := proef % 4
		var gaaf := proef % 5 == 4
		var ernst := 0.9 if proef % 3 == 0 else 0.4
		var k := KlusPlek.maak(ZONE[zone], Vector3(0.4, 0.42, 0.8), Vector3(0.05, 0.1, 1.0), 0.14 + 0.005 * proef, 100 + proef)
		k.soort = SOORT[proef % 3]
		k.gaaf = gaaf
		k.ernst = ernst
		k.vul()
		_rij("klus", [zone, proef % 3, gaaf, ernst, k.r, k.zaad, k.grootte()])
		_rij("vorm", Array(k.vorm).map(func(w: float) -> float: return w))
		var keuze := "p80" if proef % 2 == 0 else "p150"
		if zone == 3 and proef > 6: keuze = "p120"
		var stappen := 0
		while k.stap != KlusPlek.Stap.KLAAR and stappen < 6000:
			stappen += 1
			var nodig := k.nodig()
			var id := keuze if k.stap == KlusPlek.Stap.SCHUREN else (nodig[0] if not nodig.is_empty() else "water")
			if k.stap == KlusPlek.Stap.SCHUREN and zone == 3 and stappen > 900: id = "p240"
			var op := Vector2(0.5 + 0.46 * sin(stappen * 0.11), 0.5 + 0.46 * sin(stappen * 0.073))
			var u := k.werk(id, op, 1.0 / 60.0)
			k.wacht(1.0 / 60.0)
			if stappen % 50 == 0 or u == "stap":
				_rij("w", [stappen, int(k.stap), k.grootte(), k.voortgang(), k.erbij(), k.krassen()])
		_rij("einde", [stappen])

func _deuken() -> void:
	var boot: Dictionary = BootType.bouwer(BootType.VLET, Vector3(0, -1, 0)).build_lelievlet({"fsi": true, "crew": false})
	var grp: Node3D = boot["group"]
	root.add_child(grp)
	await process_frame
	var romp := SchadeVel.romp(grp)
	for z in 3:
		var n := 0
		for vak: Array in romp[ZONE[z]]: n += vak[0].size() / 3
		_rij("romp", [z, n])
	var deuken := [{"id": 1, "p": [0.5, 0.33, 0.84], "n": [0.1, 0.0, 1.0], "r": 0.27, "diep": 0.035, "zaad": 311}, {"id": 2, "p": [2.3, 0.4, -0.36], "n": [0.4, 0.0, -0.9], "r": 0.33, "diep": 0.05, "zaad": 77}]
	var kuil := RompVorm.kuilen(deuken)
	for i in 300:
		var w: Array = deuken[i % 2]["p"]
		var q := Vector3(w[0], w[1], w[2]) + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.1, 0.1))
		var n := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
		var h := RompVorm.duw(q, n, kuil)
		_rij("duw", _v(q) + _v(n) + _v(h[0]) + _v(h[1]))
	for z in 3:
		var h := SchadeSysteem.op_huid(ZONE[z], 0.5, 1.0, 0.6)
		var d := SchadeVel.driehoeken(romp[ZONE[z]], h[0], h[1], 0.2)
		var vel := RompVorm.op_huid(d[0], d[1], kuil, 0.003)
		var som := Vector3.ZERO
		for q: Vector3 in vel[0]: som += q
		_rij("vel", [z] + _v(h[0]) + _v(h[1]) + [d[0].size() / 3, vel[0].size() / 3] + _v(som / maxi(1, vel[0].size())))
	for w: Dictionary in RompVorm.werk(grp):
		if w["mi"].name != "vhull" and w["mi"].name != "Berghout": continue
		var a: Array = w["vlak"][0]
		var uit := RompVorm.vervorm("proef" + str(w["mi"].name), a, kuil)
		_rij("vervorm", [0 if w["mi"].name == "vhull" else 1, a[Mesh.ARRAY_INDEX].size() / 3, uit[Mesh.ARRAY_INDEX].size() / 3])
