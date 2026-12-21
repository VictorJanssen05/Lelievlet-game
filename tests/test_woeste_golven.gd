extends SceneTree
## Woeste golven (scripts/core/golf_spectrum.gd): "Echt" blijft precies hetzelfde, woest is deterministisch,
## water_height past bij gerstner, toppen klappen niet om, en terug naar Echt geeft weer de oude golven.
## godot --headless --path . --script res://tests/test_woeste_golven.gd

var fouten := 0
var totaal := 0


func check(ok: bool, wat: String) -> void:
	totaal += 1
	if ok:
		print("  [PASS] ", wat)
	else:
		fouten += 1
		print("  [FAIL] ", wat)


func _init() -> void:
	print("=== TEST WOESTE GOLVEN ===")
	GolfSpectrum.woest = 0
	var echt := EnvState.new()
	var h_echt := echt.water_height(12.3, -4.7, 3.2)
	var a_echt := float(echt.waves[0]["a"])

	for stand in [1, 2]:
		GolfSpectrum.woest = stand
		for ws in [2.5, 6.2, 11.2]:
			var e1 := EnvState.new()
			var e2 := EnvState.new()
			for e in [e1, e2]:
				e.wind_speed = ws
				e.wind_from = deg_to_rad(225.0)
				e.rebuild_waves()
			check(absf(e1.water_height(12.3, -4.7, 3.2) - e2.water_height(12.3, -4.7, 3.2)) < 1e-9, "stand %d, %.1f m/s: deterministisch" % [stand, ws])
			var g := e1.gerstner(10.0, 10.0, 1.5)
			var fout := absf(e1.water_height(10.0 + g.x, 10.0 + g.z, 1.5) - g.y)
			check(fout < 0.01, "stand %d, %.1f m/s: water_height past bij gerstner (%.4f m)" % [stand, ws, fout])
			var qka := 0.0
			var top := 0.0
			for w in e1.waves:
				qka += float(w["q"]) * float(w["k"]) * float(w["a"])
				top += float(w["a"])
			check(qka <= 0.66, "stand %d, %.1f m/s: som Q*k*a %.2f <= 0,65" % [stand, ws, qka])
			var mee := Vector2(float(e1.waves[0]["dx"]), float(e1.waves[0]["dz"])).dot(e1.wind_vec())
			check(mee > 0.9, "stand %d, %.1f m/s: lange golven lopen met de wind mee" % [stand, ws])
			print("    hoogste top %.2f m, langste golf %.1f m" % [top, TAU / float(e1.waves[0]["k"])])
		var storm := EnvState.new()
		storm.wind_speed = 11.2
		storm.rebuild_waves()
		var top_s := 0.0
		for w in storm.waves:
			top_s += float(w["a"])
		check(top_s > 0.5 if stand == 2 else top_s > 0.25, "stand %d: echt grote golven bij 11,2 m/s (%.2f m)" % [stand, top_s])

	GolfSpectrum.woest = 0
	var terug := EnvState.new()
	check(terug.water_height(12.3, -4.7, 3.2) == h_echt and float(terug.waves[0]["a"]) == a_echt, "terug naar Echt: precies de oude golven")
	echt.rebuild_waves()
	check(echt.water_height(12.3, -4.7, 3.2) == h_echt, "Echt na rebuild_waves ongewijzigd")

	print("=== DONE: %d failure(s) out of %d assertions ===" % [fouten, totaal])
	quit(1 if fouten > 0 else 0)
