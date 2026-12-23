extends SceneTree
## Headless test: de boten uit het vletspel varen ook los, zonder de Kralingse Plas.
## Draait na elke overname uit het vletspel (tools/haal_vletspel.py); is hij rood, dan gaat de overname niet door.
## Run: godot --headless --path vletspel --script res://tests/test_boten.gd

const DT := 1.0 / 60.0
var _fouten := 0


func _check(goed: bool, tekst: String) -> void:
	print("  [PASS] " if goed else "  [FAIL] ", tekst)
	if not goed:
		_fouten += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("=== Boten uit het vletspel ===")
	_check(not FileAccess.file_exists("res://data/plas.json"), "de kaart van de Kralingse Plas is niet meegekomen")
	for soort: String in [BootType.VLET, BootType.SCHOUW]:
		_zeil(soort)
		var boot: Dictionary = BootType.bouwer(soort, Vector3(0.4, 0.8, 0.2).normalized()).build_lelievlet()
		_check(boot.get("group") is Node3D and (boot["group"] as Node3D).get_child_count() > 5, "%s: is te tekenen" % soort)
		(boot["group"] as Node3D).free()
	_avontuur()
	_licht()
	_piraat()
	print("Resultaat: %s (%d fout)" % ["GROEN" if _fouten == 0 else "ROOD", _fouten])
	quit(1 if _fouten > 0 else 0)


func _omgeving(wind: float) -> EnvState:
	var e := EnvState.new()
	e.wind_speed = wind
	e.gust_enabled = false
	e.rebuild_waves()
	return e


## 20 seconden halve wind bij 3 Bft: hij moet varen, overeind blijven en geen onzin uitrekenen.
func _zeil(soort: String) -> void:
	var e := _omgeving(4.5)
	var p := BoatPhysics.new()
	p.load_config(BootType.van(soort)["config"])
	p.init_geometry(BootType.model(soort))
	var koers := e.wind_from + PI / 2.0
	p.reset_state(0.0, 0.0, koers)
	for i in 1200:
		var fout := angle_difference(p.get_compass_heading(), koers)
		e.sim_time += DT
		p.step({"sheet": 0.45, "jib_sheet": 0.45, "board": 1.0, "rudder": clampf(fout * 1.5 + p.r * 0.8, -0.6, 0.6)}, e, null, DT)
	_check(p.pos.is_finite() and is_finite(p.phi), "%s: rekent zonder fouten" % soort)
	_check(p.u > 0.5 and p.u < 4.0, "%s: vaart %.2f m/s op halve wind" % [soort, p.u])
	_check(absf(p.phi) < 0.6 and absf(p.pos.y) < 0.6, "%s: drijft en blijft overeind (helling %.0f graden)" % [soort, rad_to_deg(p.phi)])


func _avontuur() -> void:
	var e := _omgeving(2.0)
	var s := WachtschipPhysics.new()
	s.reset_state(0.0, 0.0, 0.0)
	_check(s.start_engine(), "avontuur: motor start")
	s.lever = 1.0
	for i in 2400:
		e.sim_time += DT
		s.step(e, null, DT)
	_check(s.u > 0.5 and s.u < 4.0, "avontuur: vaart %.2f m/s na 40 s vol vooruit" % s.u)


## De lichte vaarphysics (de basis voor kern/) vaart twee vaste tochten precies zoals de referentie.
func _licht() -> void:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/physics4_golden.json"))
	for tocht: Dictionary in g.runs:
		var b := P4Solver.new({"psi": float(tocht.psi0), "u": 1.2})
		var bediening := P4Ctl.new()
		var wind := {"wind_x": float(tocht.windX), "wind_y": float(tocht.windY)}
		var vorige := {}
		var ergst := 0.0
		for i in range(1, int(tocht.secs) * 60 + 1):
			var t := i / 60.0
			var stand := {"rudder": 0.0, "sheet": 0.5, "jib_sheet": 0.45, "jib_mode": "normal", "board": 1.0}
			if tocht.schedule == "tack":
				stand.merge({"rudder": -1.0 if t > 4.0 and t < 14.0 else 0.0, "sheet": 0.12, "jib_sheet": 0.15}, true)
			vorige = b.advance(bediening.game_controls(stand, b.phi, vorige, DT), wind, DT)
			if i % 60 == 0:
				var hoort: Dictionary = tocht.samples[i / 60 - 1]
				for naam in ["X", "Y", "psi", "phi", "u", "v"]:
					ergst = maxf(ergst, absf(float(b.get(naam)) - float(hoort[naam])))
		_check(ergst < 2e-3, "lichte physics: tocht '%s' klopt (grootste verschil %.6f)" % [tocht.name, ergst])


## Een piraat jaagt op een vlet die een vaste ronde zeilt. Hij moet binnen kanonafstand (40 m) komen, met dezelfde wind.
func _piraat() -> void:
	var e := _omgeving(5.5)
	var prooi := AISkipper.new()
	prooi.setup([Vector2(0, 0), Vector2(200, 0), Vector2(200, 200), Vector2(0, 200)] as Array[Vector2], 0, e)
	var piraat := AISkipper.new()
	piraat.setup([Vector2(-60, 120), Vector2.ZERO] as Array[Vector2], 0, e)
	var binnen := -1.0
	var dichtst := INF
	var stap := 1.0 / 30.0
	for i in 30 * 300:
		e.sim_time += stap
		# niet naar de prooi sturen maar naar waar hij straks is: anders vaart een even snelle vlet er eeuwig achteraan
		var straks := minf(piraat.pos2().distance_to(prooi.pos2()) / 2.0, 60.0)
		var doel := prooi.pos2() + prooi.velocity() * straks
		piraat.marks = [doel, doel] as Array[Vector2]
		prooi.step(e, null, [], stap)
		piraat.step(e, null, [], stap)
		var d := piraat.pos2().distance_to(prooi.pos2())
		dichtst = minf(dichtst, d)
		if d < 40.0 and binnen < 0.0:
			binnen = i * stap
			break
	_check(binnen >= 0.0, "piraat: binnen 40 m na %.0f s, dichtst bij %.0f m" % [binnen, dichtst])
