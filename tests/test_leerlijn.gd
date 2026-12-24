extends SceneTree
## De WSA-leerlijn: alle lessen en examens zijn compleet, en de voorvaarder haalt ze met de hulp die erbij hoort, op de echte
## natuurkunde. Zo weten we dat elke les te halen is. Run: godot --headless --path . --script res://tests/test_leerlijn.gd
## Zonder iets erbij alleen de inhoud en drie korte lessen (voor de bouw). De nachtronde vaart alles: test_leerlijn_wsa1..4.
## Eén les: -- --les=W1-05   Eén niveau: -- --niveau=2   Alles: -- --niveau=alles   Meekijken: -- --spoor=1

const DT := 1.0 / 60.0
const KORT := ["W1-02", "W1-05", "W2-04"]
var niveau_vast := ""       # gezet door test_leerlijn_wsa1..4
var max_s := 700.0          # s vaartijd per les
var _fout := 0


func _assert(ok: bool, t: String) -> void:
	print("  [PASS] " if ok else "  [FAIL] ", t)
	if not ok:
		_fout += 1


func _arg(naam: String, anders: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % naam):
			return a.get_slice("=", 1)
	return anders


func _initialize() -> void:
	max_s = float(_arg("max", "700"))
	var alleen := _arg("les", "")
	var niv := _arg("niveau", niveau_vast)
	if alleen == "" and niv in ["", "alles"]:
		_inhoud()
		_voortgang()
	for w: Dictionary in Leerlijn.alle():
		for l: Dictionary in w["lessen"]:
			if l.has("opdrachten") and _mee(l, alleen, niv):
				_vaar(l)
	print("Klaar, %d fout" % _fout)
	quit(1 if _fout > 0 else 0)


func _mee(l: Dictionary, alleen: String, niv: String) -> bool:
	if alleen != "":
		return l["id"] == alleen
	return l["id"] in KORT if niv == "" else niv in ["alles", str(l["niveau"])]


func _inhoud() -> void:
	var ids := {}
	var lang := []
	var plaatjes := FileAccess.get_file_as_string("res://scripts/ui/menu_iconen.gd")
	for w: Dictionary in Leerlijn.alle():
		_assert((w["lessen"] as Array).filter(func(l: Dictionary) -> bool: return l.get("examen", false)).size() == 1, "%s heeft één examen" % w["naam"])
		for l: Dictionary in w["lessen"]:
			_assert(not ids.has(l["id"]), "%s is uniek" % l["id"])
			ids[l["id"]] = true
			_assert(plaatjes.contains("\"%s\":" % l["icoon"]), "%s: plaatje %s bestaat" % [l["id"], l["icoon"]])
			_assert((l["uitleg"] as Array).size() in [2, 3] and (l.has("opdrachten") or l.has("vragen")), "%s heeft uitleg en iets om te doen" % l["id"])
			for u: Dictionary in l["uitleg"]:
				if (u["tekst"] as String).split(" ").size() > 20:
					lang.append(u["tekst"])
			for v: Dictionary in l.get("vragen", []):
				_assert(int(v["juist"]) < (v["opties"] as Array).size() and v["uitleg"] != "", "%s: vraag klopt" % l["id"])
	_assert(lang.is_empty(), "elke uitlegkaart is hooguit 20 woorden %s" % [lang])


func _voortgang() -> void:
	SpelerProfiel.vergeet()
	SpelerProfiel.ontvang("Testboot", "12", SpelerProfiel.KLEUREN[0], 0)
	_assert(Leerlijn.niveau_open(1) and not Leerlijn.niveau_open(2), "je begint bij WSA 1, WSA 2 is dicht")
	_assert(not Leerlijn.les_open(Leerlijn.examen(1)), "examen dicht tot je alle lessen hebt")
	for l: Dictionary in Leerlijn.oefeningen(1):
		Leerlijn.bewaar(l, 2, true)
	_assert(Leerlijn.les_open(Leerlijn.examen(1)) and Leerlijn.volgende(1).get("examen", false), "alle lessen gehaald: examen open")
	_assert(not Leerlijn.bewaar(Leerlijn.examen(1), 1, false) and not Leerlijn.niveau_open(2), "gezakt: WSA 2 blijft dicht")
	_assert(Leerlijn.bewaar(Leerlijn.examen(1), 2, true) and Leerlijn.niveau_open(2) and Leerlijn.bezig_met() == 2, "geslaagd: diploma, en WSA 2 gaat open")
	SpelerProfiel.vergeet()


func _vaar(l: Dictionary) -> void:
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	var env := EnvState.new()
	env.wind_speed = float(l["wind"])
	env.wind_base_from = deg_to_rad(225.0)
	env.wind_from = env.wind_base_from
	env.gust_enabled = bool(l.get("vlagen", false))
	env.reset_rng(7)
	env.rebuild_waves()
	var veld := Oefenveld.new(Vector2.ZERO, env.wind_base_from, 110.0)
	var loop := LesLoop.new(l, veld)
	phys.obstacles = loop.obstakels()
	phys.impact.connect(func(v: float, _s: String, _w: Vector2) -> void: loop.stoot(v))
	var inp := {"rudder": 0.0, "player": 0.0, "sheet": 0.45, "jib_sheet": 0.45, "jib_mode": "normal", "board": 1.0, "main_hoist": 1.0, "jib_hoist": 1.0,
		"crew_count": 2, "auto_hike": true, "free_helm": false}
	loop.begin(phys, env, inp)
	var robot := LesRobot.new()
	var t := 0.0
	var pogingen := 0
	var t0 := 0.0
	var verst := 0.0
	var spoor := _arg("spoor", "") != ""
	while not loop.af and t < max_s:
		if loop.opdracht().mislukt:
			pogingen += 1
			print("    te hard bij %s, opnieuw" % loop.opdracht().soort)
			loop.opnieuw(phys, env, inp)
		var i := loop.nu
		var o := loop.opdracht()
		loop.hulp.voor(inp)
		loop.stand.lees(phys, env, veld, inp)
		var kr := robot.stuur(inp, o, loop.stand, phys, DT)
		inp["player"] = kr
		inp["rudder"] = kr
		loop.hulp.na(inp, kr, loop.stand, phys, DT, loop.tot_steiger(), loop.stil_mag())
		phys.step(inp, env, null, DT)
		phys.meld_stoten()
		env.sim_time += DT
		t += DT
		loop.stap(phys, env, inp, DT)
		verst = maxf(verst, loop.stand.p.length())
		if spoor and fmod(t, float(_arg("spoor", "4"))) < DT:
			var s := loop.stand
			print("    %5.1f %-9s f%d p(%.0f,%.0f) rel %.0f u %.2f v %.2f giek %.0f s%.2f/%.2f af %.1f deel %.2f %s" % [t, o.soort, robot._fase, s.p.x, s.p.y, s.rel, s.u, s.v, s.giek, s.schoot, s.fok, minf(loop.tot_steiger(), 99), o.deel, loop.hulp.bezig])
		if loop.nu != i or loop.af:
			print("    %-10s %5.0f s  %d punten %s" % [o.soort, t - t0, o.punten, ", ".join(o.fouten) if not o.fouten.is_empty() else o.tip])
			if not o.oorzaak.is_empty():
				print("               oorzaak bij %s: %s %s" % [o.oorzaak["fout"], o.oorzaak["id"], o.oorzaak["wat"]])
			t0 = t
	var ok := loop.af and (loop.geslaagd() if l.get("examen", false) else true)
	_assert(ok, "%s %s: %s in %.0f s, gemiddeld %.1f, %d keer te hard, tot %.0f m van het midden%s" % [l["id"], l["titel"], "gehaald" if ok else "NIET gehaald", t, loop.gemiddeld(), pogingen, verst,
		"" if loop.af else " (vast bij %d: %s)" % [loop.nu + 1, loop.opdracht().soort]])
	if ok:
		_assert(verst < Leerlijn.STRAAL, "%s blijft binnen het oefenveld" % l["id"])
