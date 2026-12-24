extends SceneTree
## Zegt de les de goede oorzaak als je een grote manoeuvre verknoeit? We varen elke fout met opzet, op de echte natuurkunde, en
## kijken welk punt de speler te zien krijgt. Run: godot --headless --path . --script res://tests/test_oorzaak.gd
## Eén proef: -- --proef=hard

const DT := 1.0 / 60.0
## naam: [les, soort opdracht, oorzaken die goed zijn]
const PROEVEN := {
	"hard1": ["W1-08", "aanleg", ["HW-SPD-SHEETS", "HW-SPD-APPROACH", "HW-SPD-BROAD"]],
	"hard2": ["W2-08", "aanleg", ["HW-SPD-SHEETS", "HW-SPD-APPROACH", "HW-SPD-BROAD"]],
	"hard3": ["W3-06", "aanleg", ["HW-SPD-SHEETS", "HW-SPD-APPROACH", "HW-SPD-BROAD", "HW-SPD-LATE-TACK"]],
	"grootzeil": ["W3-07", "aanleg", ["LW-SPD-MAIN", "LW-RC-MAIN"]],
	"laat_schieten": ["W4-05", "aanleg", ["OPS-LAAT"]],
	"ver_door": ["W4-06", "drenkeling", ["MOB-WIDE"]],
	"langzaam_draaien": ["W2-03", "overstag", ["OV-VAART"]],
	"losse_schoot": ["W2-03", "overstag", ["OV-SCHOOT"]],
	"te_vroeg_recht": ["W2-03", "overstag", ["OV-LOS"]],
	"klapgijp": ["W2-04", "gijp", ["GY-SCHOOT"]],
	"klapgijp_zeiler": ["W4-EX", "gijp", ["GY-SCHOOT"]],
}
var _fout := 0


func _assert(ok: bool, t: String) -> void:
	print("  [PASS] " if ok else "  [FAIL] ", t)
	_fout += 0 if ok else 1


func _initialize() -> void:
	var alleen := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--proef="):
			alleen = a.get_slice("=", 1)
	if alleen == "":
		_teksten()
	for p: String in PROEVEN:
		if alleen in ["", p]:
			_proef(p)
	print("Klaar, %d fout" % _fout)
	quit(1 if _fout > 0 else 0)


## Elke oorzaak bestaat in Caspers analyse of in LesOorzaak, en is kort genoeg voor een kind.
func _teksten() -> void:
	var bron := FileAccess.get_file_as_string("res://scripts/academy/root_cause_analyzer.gd") + FileAccess.get_file_as_string("res://scripts/academy/wsa/les_oorzaak.gd")
	var vreemd := []
	var lang := []
	for id: String in LesOorzaak.teksten():
		if not bron.contains("\"%s\"" % id):
			vreemd.append(id)
		var t: Dictionary = LesOorzaak.teksten()[id]
		for n: String in t:
			for zin: String in t[n]:
				if zin.split(" ").size() > 20 or zin.contains("°") or zin.contains("m/s"):
					lang.append(zin)
		for zin: String in t.get("makkelijk", []):
			for woord: String in ["verlijer", "bak", "loef", "vier", "fok", "aan de wind", "overstag gaan"]:
				if zin.contains(woord):
					lang.append("%s: %s" % [woord, zin])
	_assert(vreemd.is_empty(), "elke oorzaak bestaat in de analyse %s" % [vreemd])
	_assert(lang.is_empty(), "teksten zijn kort, zonder getallen, en makkelijk voor WSA 1 en 2 %s" % [lang])


func _proef(naam: String) -> void:
	var p: Array = PROEVEN[naam]
	var l: Dictionary = Leerlijn.les(p[0]).duplicate(true)
	l["opdrachten"] = (l["opdrachten"] as Array).filter(func(o: Dictionary) -> bool: return o["soort"] == p[1]).slice(0, 1)
	if naam == "klapgijp_zeiler":
		l["start"] = {"op": [-10, 40], "koers": 125, "vaart": 1.3}
	if naam == "langzaam_draaien":
		l["start"]["vaart"] = 0.6
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	var env := EnvState.new()
	env.wind_speed = float(l["wind"])
	env.wind_base_from = deg_to_rad(225.0)
	env.wind_from = env.wind_base_from
	env.gust_enabled = false
	env.reset_rng(7)
	env.rebuild_waves()
	var loop := LesLoop.new(l, Oefenveld.new(Vector2.ZERO, env.wind_base_from, Leerlijn.STRAAL))
	phys.obstacles = loop.obstakels()
	phys.impact.connect(func(v: float, _s: String, _w: Vector2) -> void: loop.stoot(v))
	var inp := {"rudder": 0.0, "player": 0.0, "sheet": 0.45, "jib_sheet": 0.45, "jib_mode": "normal", "board": 1.0, "main_hoist": 1.0, "jib_hoist": 1.0,
		"crew_count": 2, "auto_hike": true, "free_helm": false}
	loop.begin(phys, env, inp)
	var robot := LesRobot.new()
	var spoor := OS.get_cmdline_user_args().has("--spoor")
	var t := 0.0
	while not loop.af and not loop.opdracht().mislukt and not loop.opdracht().oorzaak.get("id", "") in p[2] and t < 240.0:
		loop.hulp.voor(inp)
		loop.stand.lees(phys, env, loop.veld, inp)
		var kr := _verknoei(naam, robot.stuur(inp, loop.opdracht(), loop.stand, phys, DT), inp, loop, phys, t)
		inp["player"] = kr
		inp["rudder"] = kr
		loop.hulp.na(inp, kr, loop.stand, phys, DT, INF, true)      # zonder de rem: we willen juist fout varen
		phys.step(inp, env, null, DT)
		phys.meld_stoten()
		env.sim_time += DT
		t += DT
		loop.stap(phys, env, inp, DT)
		if spoor and fmod(t, 3.0) < DT:
			var s := loop.stand
			print("    %5.1f p(%.0f,%.0f) rel %.0f u %.2f v %.2f roer %.2f s%.2f %s %s" % [t, s.p.x, s.p.y, s.rel, s.u, s.v, phys.rudder, s.schoot, loop.opdracht().oorzaak.get("id", ""), loop.opdracht().fouten])
	var w := loop.opdrachten[0].oorzaak
	_assert(w.get("id", "") in p[2], "%s (%s): %s" % [naam, p[0], "%s, %.0f s. %s Volgende keer: %s" % [w["id"], t, w["wat"], w["beter"]] if not w.is_empty()
		else "geen oorzaak na %.0f s, fouten %s, mislukt %s" % [t, loop.opdrachten[0].fouten, loop.opdrachten[0].mislukt]])


## De robot vaart goed; hier gaat het met opzet mis.
func _verknoei(naam: String, kr: float, inp: Dictionary, loop: LesLoop, phys: BoatPhysics, t: float) -> float:
	var s := loop.stand
	var naar := s.peiling(loop.opdracht().doel()) if loop.opdracht().heeft_doel() else 0.0
	match naam:
		"hard1", "hard2", "hard3":      # zeilen vol laten trekken tot de steiger
			if s.p.distance_to(loop.opdracht().doel()) < 25.0:
				inp["sheet"] = LesStand.goede_schoot(s.hoek)
				inp["jib_sheet"] = inp["sheet"]
		"grootzeil":      # met alles op naar de wal
			inp["main_hoist"] = 1.0
			inp["jib_hoist"] = 1.0
			inp["sheet"] = 0.9
			if s.p.x > loop.opdracht().doel().x - 6.0:
				return LesRobot.new()._houd(clampf(naar, -175.0, 175.0), s, phys, DT)
		"laat_schieten":      # doorvaren en pas vlak voor de steiger de wind in
			inp["sheet"] = LesStand.goede_schoot(s.hoek)
			inp["jib_sheet"] = inp["sheet"]
			if absf(s.p.x) > 7.0 and t < 60.0:
				return LesRobot.new()._houd(s.peiling(Vector2(-6.0, -4.0)) if s.p.x < 0.0 else 60.0, s, phys, DT)
			return LesRobot.new()._houd(0.0, s, phys, DT)
		"ver_door":      # te lang voor de wind
			if s.p.y > -45.0 and t < 60.0:
				return LesRobot.new()._houd(150.0, s, phys, DT)
		"langzaam_draaien", "losse_schoot":
			inp["sheet"] = 0.9 if naam == "losse_schoot" else 0.2
			return -0.5 if s.rel > -40.0 else 0.0
		"te_vroeg_recht":      # begint goed en laat dan los
			inp["sheet"] = 0.15
			return -0.4 if s.hoek > 30.0 and t < 12.0 else 0.0
		"klapgijp", "klapgijp_zeiler":
			inp["sheet"] = 0.95
			return 0.35
	return kr
