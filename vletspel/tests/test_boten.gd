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
