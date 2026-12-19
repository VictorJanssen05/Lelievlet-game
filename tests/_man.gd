extends SceneTree
## WP-1.2 — Headless test voor ManoeuvreDetector op de echte 6-DOF BoatPhysics.
## Draaien: godot --headless --path . --script res://tests/test_manoeuvres.gd
##
## Elk scenario stuurt de boot met een eenvoudige stuurautomaat langs een reeks
## doel-windhoeken (TWA, + = wind van stuurboord) en controleert welke manoeuvres
## de detector herkent. Wind: 4 Bft uit het zuidwesten, zonder vlagen (reproduceerbaar),
## behalve de "geen valse meldingen"-test, die juist mét vlagen vaart.

const WIND_FROM_DEG := 225.0
const DT := 1.0 / 60.0

var _failures: int = 0
var _checks: int = 0
var verbose := false


func _assert(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("  [PASS] ", msg)
	else:
		print("  [FAIL] ", msg)
		_failures += 1


func _make(wind: float, gusts: bool) -> Dictionary:
	var env := EnvState.new()
	env.wind_from = deg_to_rad(WIND_FROM_DEG)
	env.wind_base_from = env.wind_from
	env.wind_speed = wind
	env.gust_enabled = gusts
	env.sim_time = 0.0
	env.rebuild_waves()
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	return {"env": env, "phys": phys}


## Zeilt een reeks segmenten. Elk segment: {secs, twa, sheet, jib, mode, turn (°/s), rudder (vast roer, optioneel), v0}
## Geeft alle events terug (en drukt een spoor af als verbose aan staat).
func _run(name: String, segs: Array, opts: Dictionary = {}) -> Array:
	var ctx := _make(float(opts.get("wind", 6.2)), bool(opts.get("gusts", false)))
	var env: EnvState = ctx["env"]
	var phys: BoatPhysics = ctx["phys"]
	var det := ManoeuvreDetector.new()
	var first: Dictionary = segs[0]
	var tw := deg_to_rad(WIND_FROM_DEG)
	var twa_cmd := float(first["twa"])
	phys.reset_state(0.0, 0.0, tw - deg_to_rad(twa_cmd))
	phys.u = float(opts.get("v0", 1.5))
	var events: Array = []
	var err_i := 0.0
	var tt := 0.0
	for seg in segs:
		var secs: float = float(seg["secs"])
		var target: float = float(seg["twa"])
		var rate: float = float(seg.get("turn", 12.0))
		var inp := {
			"rudder": 0.0, "sheet": float(seg.get("sheet", 0.5)), "jib_sheet": float(seg.get("jib", seg.get("sheet", 0.5))),
			"jib_mode": str(seg.get("mode", "normal")), "board": float(seg.get("board", 1.0)),
			"piekeval": 0.55, "outhaul": 0.5, "jib_lead": 0.45, "crew_trim_x": 0.0, "crew_hike_z": 0.0,
			"crew_count": 2, "auto_hike": true, "bailing": false,
		}
		var n := int(secs / DT)
		for i in n:
			# Doelkoers rustig (met max. draaisnelheid) naar de nieuwe TWA laten lopen
			# kortste weg: van +165 naar -165 gaat via 180 (gijp), van +50 naar -50 via 0 (overstag)
			var d := wrapf(target - twa_cmd, -180.0, 180.0)
			twa_cmd = wrapf(twa_cmd + clampf(d, -rate * DT, rate * DT), -180.0, 180.0)
			var h_target := tw - deg_to_rad(twa_cmd)
			var hdg := phys.get_compass_heading()
			var err := wrapf(h_target - hdg, -PI, PI)
			err_i = clampf(err_i + err * DT, -0.6, 0.6)
			var rud := clampf(err * 2.6 + err_i * 1.1 - phys.r * 1.4, -1.0, 1.0)
			if seg.has("rudder"):
				rud = float(seg["rudder"]) * float(OS.get_environment("TK")) / 28.0
			inp["rudder"] = rud * BoatPhysics.HELM_HARD_OVER
			# "Fok bak" net na de wind: zo helpt de fok de boeg op de nieuwe boeg te duwen
			if seg.has("bak_na_wind"):
				inp["jib_mode"] = "bak" if (det.twa_deg < 0.0 and det.twa_deg > -40.0) else "normal"
			phys.step(inp, env, null, DT)
			env.sim_time += DT
			tt += DT
			if name == "overstag" and i % 60 == 0: print("t %.1f twa %.1f cmd %.1f u %.2f r %.3f delta %.1f aoa %.1f heel %.1f" % [tt, det.twa_deg, twa_cmd, phys.u, phys.r, rad_to_deg(phys.rudder_delta), phys.rudder_aoa_deg, rad_to_deg(phys.phi)])
			if is_nan(phys.u) or is_nan(phys.boom):
				_assert(false, "%s: physics liep vast (NaN) op t=%.1f s" % [name, tt])
				return events
			det.update_from_physics(phys, env, DT, inp)
			for e in det.pop_events():
				events.append(e)
				if verbose:
					print("      t=%5.1f  %-17s %s" % [e["t"], e["type"], str(e)])
			if verbose and i % 60 == 0:
				print("    t=%5.1f twa=%6.1f v=%4.2f boom=%6.1f jolt=%6.0f koers=%s" % [tt, det.twa_deg, det.snelheid_ms, rad_to_deg(phys.boom), absf(phys.main_cloth.gybe_roll_Nm), ManoeuvreDetector.koers_naam(det.koers)])
	print("  %s → %s" % [name, str(events.map(func(e): return e["type"]))])
	return events


static func _types(events: Array) -> Array:
	return events.map(func(e): return str(e["type"]))


static func _count(events: Array, type: String) -> int:
	return _types(events).count(type)


func _init() -> void:
	verbose = OS.get_cmdline_user_args().has("--verbose")
	var t0 := Time.get_ticks_msec()
	print("=== ManoeuvreDetector (WP-1.2) ===")

	# 1. Synthetisch: koersgrenzen en boeg los van physics
	print("-- 1. Koersen en boeg (synthetisch) --")
	var cases := [[0.0, 0], [-30.0, 0], [50.0, 1], [-60.0, 1], [90.0, 2], [-100.0, 2], [130.0, 3], [-140.0, 3], [170.0, 4], [-180.0, 4]]
	for c in cases:
		var d := ManoeuvreDetector.new()
		# heading zo kiezen dat TWA = c[0]
		d.update_sample({"heading": deg_to_rad(WIND_FROM_DEG - c[0]), "wind_from": deg_to_rad(WIND_FROM_DEG), "speed": 2.0}, DT)
		d.update_sample({"heading": deg_to_rad(WIND_FROM_DEG - c[0]), "wind_from": deg_to_rad(WIND_FROM_DEG), "speed": 2.0}, DT)
		_assert(d.koers == int(c[1]), "TWA %+.0f° = %s (verwacht %s)" % [c[0], ManoeuvreDetector.koers_naam(d.koers), ManoeuvreDetector.koers_naam(int(c[1]))])
	var dh := ManoeuvreDetector.new()
	dh.update_sample({"heading": deg_to_rad(WIND_FROM_DEG - 45.0), "wind_from": deg_to_rad(WIND_FROM_DEG)}, DT)
	_assert(dh.wind_van_stuurboord, "TWA +45° = wind van stuurboord")
	dh.update_sample({"heading": deg_to_rad(WIND_FROM_DEG + 45.0), "wind_from": deg_to_rad(WIND_FROM_DEG)}, DT)
	_assert(not dh.wind_van_stuurboord, "TWA -45° = wind van bakboord")
	# Hysterese: rond de grens 70° heen en weer wiebelen mag geen koerswissels geven
	var dw := ManoeuvreDetector.new()
	var wissels := [0]
	dw.koers_gewijzigd.connect(func(_n, _o): wissels[0] += 1)
	for i in 200:
		var twa := 68.0 + 3.0 * sin(i * 0.3)
		dw.update_sample({"heading": deg_to_rad(WIND_FROM_DEG - twa), "wind_from": deg_to_rad(WIND_FROM_DEG), "speed": 2.0}, DT)
	_assert(wissels[0] == 0, "Hysterese: wiebelen rond 70° geeft geen koerswissels (%d)" % wissels[0])

	# 2. Echte physics: 5 koersen stabiel gevaren
	print("-- 2. Vijf koersen op de 6-DOF physics --")
	var koers_cases := [[25.0, 0.1, 0], [55.0, 0.16, 1], [90.0, 0.58, 2], [135.0, 0.85, 3], [168.0, 0.96, 4]]
	for c in koers_cases:
		var ctx := _make(6.2, false)
		var env: EnvState = ctx["env"]
		var phys: BoatPhysics = ctx["phys"]
		var det := ManoeuvreDetector.new()
		phys.reset_state(0.0, 0.0, deg_to_rad(WIND_FROM_DEG - c[0]))
		phys.u = 1.5
		var err_i := 0.0
		for i in 8 * 60:
			var err := wrapf(deg_to_rad(WIND_FROM_DEG - c[0]) - phys.get_compass_heading(), -PI, PI)
			err_i = clampf(err_i + err * DT, -0.6, 0.6)
			phys.step({"rudder": clampf(err * 2.6 + err_i * 1.1 - phys.r * 1.4, -1.0, 1.0) * BoatPhysics.HELM_HARD_OVER, "sheet": c[1], "jib_sheet": c[1], "jib_mode": "normal", "board": 1.0, "crew_count": 2, "auto_hike": true}, env, null, DT)
			env.sim_time += DT
			det.update_from_physics(phys, env, DT)
		_assert(det.koers == int(c[2]), "TWA %.0f° gevaren → %s" % [c[0], ManoeuvreDetector.koers_naam(det.koers)])

	# 3. Overstag (vaart opbouwen, vlot door de wind, fok even bak zoals op de vlet geleerd)
	print("-- 3. Overstag --")
	var ev := _run("overstag", [
		{"secs": 10.0, "twa": 60.0, "sheet": 0.25},
		{"secs": 10.0, "twa": 60.0, "sheet": 0.25, "rudder": 1.0, "bak_na_wind": true},
		{"secs": 12.0, "twa": -55.0, "sheet": 0.25, "turn": 20.0},
	])
	_assert(_count(ev, "overstag") == 1, "Overstag van stuurboord- naar bakboordwind herkend (1×)")
	_assert(_count(ev, "gijp") + _count(ev, "klapgijp") == 0, "Overstag wordt niet als gijp gezien")
	var ov := ev.filter(func(e): return e["type"] == "overstag")
	if ov.size() > 0:
		print("    overstag duurde %.1f s, min. snelheid %.2f m/s" % [ov[0]["duur_s"], ov[0]["min_snelheid_ms"]])

	# 4. Afgebroken overstag (synthetisch spoor): net door de wind en weer terugvallen.
	#    Op de huidige 6-DOF physics valt de vlet na het passeren van de wind bijna stil en draait
	#    dan altijd door; daarom testen we dit pad met een gescript koersverloop.
	print("-- 4. Mislukte overstag (synthetisch) --")
	var dm := ManoeuvreDetector.new()
	var spoor := [[3.0, 55.0, 55.0, 1.6], [3.0, 55.0, -8.0, 0.6], [1.0, -8.0, -8.0, 0.2], [4.0, -8.0, 50.0, 0.4], [2.0, 50.0, 50.0, 0.8]]
	var evm: Array = []
	for st in spoor:
		var n := int(float(st[0]) / DT)
		for i in n:
			var twa: float = lerpf(st[1], st[2], float(i) / n)
			dm.update_sample({"heading": deg_to_rad(WIND_FROM_DEG - twa), "wind_from": deg_to_rad(WIND_FROM_DEG), "speed": st[3], "boom": deg_to_rad(-20.0 if twa > 0 else 20.0)}, DT)
			evm.append_array(dm.pop_events())
	print("  mislukt spoor → %s" % str(_types(evm)))
	_assert(_count(evm, "overstag_mislukt") == 1 and _count(evm, "overstag") == 0, "Terugvallen op de oude boeg = mislukte overstag")
	# Blijven hangen in de wind (in irons) is ook mislukt
	var di := ManoeuvreDetector.new()
	var evi: Array = []
	for i in int(32.0 / DT):
		var twa2: float = 40.0 - minf(i * DT * 10.0, 45.0)   # van +40 naar -5 en daar blijven
		di.update_sample({"heading": deg_to_rad(WIND_FROM_DEG - twa2), "wind_from": deg_to_rad(WIND_FROM_DEG), "speed": 0.1}, DT)
		evi.append_array(di.pop_events())
	_assert(_count(evi, "overstag_mislukt") == 1, "In de wind blijven hangen (in irons) = mislukte overstag")

	# 5. Gecontroleerde gijp op de physics: eerst ruim, grootschoot binnen, rustig door de wind
	print("-- 5. Gecontroleerde gijp --")
	var evg := _run("gijp", [
		{"secs": 8.0, "twa": 120.0, "sheet": 0.7},
		{"secs": 6.0, "twa": 160.0, "sheet": 0.7, "turn": 8.0},
		{"secs": 4.0, "twa": 165.0, "sheet": 0.15, "turn": 8.0},
		{"secs": 7.0, "twa": -165.0, "sheet": 0.15, "turn": 8.0},
		{"secs": 6.0, "twa": -130.0, "sheet": 0.75, "turn": 8.0},
	])
	_assert(_count(evg, "gijp") == 1, "Gecontroleerde gijp herkend (1×)")
	_assert(_count(evg, "klapgijp") == 0, "Geen klapgijp als de grootschoot binnen is")
	_assert(_count(evg, "overstag") == 0, "Gijp wordt niet als overstag gezien")

	# 6. Klapgijp op de physics: grootschoot blijft ver uit
	print("-- 6. Klapgijp --")
	var evk := _run("klapgijp", [
		{"secs": 8.0, "twa": 120.0, "sheet": 0.7},
		{"secs": 6.0, "twa": 160.0, "sheet": 0.7, "turn": 8.0},
		{"secs": 8.0, "twa": -150.0, "sheet": 0.7, "turn": 20.0},
	])
	_assert(_count(evk, "klapgijp") == 1, "Klapgijp herkend bij gevierde grootschoot")
	_assert(_count(evk, "gijp") == 0, "Klapgijp wordt niet als nette gijp gezien")

	# 7. Oploeven & afvallen
	print("-- 7. Oploeven & afvallen --")
	var evo := _run("oploeven/afvallen", [
		{"secs": 10.0, "twa": 120.0, "sheet": 0.75},
		{"secs": 12.0, "twa": 60.0, "sheet": 0.25, "turn": 10.0},
		{"secs": 12.0, "twa": 120.0, "sheet": 0.75, "turn": 10.0},
	])
	_assert(_types(evo) == ["oploeven", "afvallen"], "Eerst oploeven, dan afvallen (%s)" % str(_types(evo)))
	var op := evo.filter(func(e): return e["type"] == "oploeven")
	if op.size() > 0:
		_assert(op[0]["van_koers"] == "ruime wind" and op[0]["naar_koers"] == "aan de wind", "Oploeven: van ruime wind naar aan de wind (%s → %s)" % [op[0]["van_koers"], op[0]["naar_koers"]])

	# 8. Opstoppen (in de wind schieten)
	print("-- 8. Opstoppen --")
	var evs := _run("opstoppen", [
		{"secs": 10.0, "twa": 70.0, "sheet": 0.3},
		{"secs": 16.0, "twa": 0.0, "sheet": 1.0, "jib": 1.0, "turn": 25.0},
	])
	_assert(_count(evs, "opstoppen") == 1, "In de wind schieten tot stilstand = opstoppen")

	# 9. Bijliggen
	print("-- 9. Bijliggen --")
	var evb := _run("bijliggen", [
		{"secs": 8.0, "twa": 60.0, "sheet": 0.25},
		{"secs": 20.0, "twa": 60.0, "sheet": 1.0, "jib": 0.25, "mode": "bak", "rudder": 0.6},
		{"secs": 10.0, "twa": 90.0, "sheet": 0.58},
	])
	_assert(_count(evb, "bijliggen") == 1, "Fok bak + grootschoot los = bijliggen")
	_assert(_count(evb, "bijliggen_einde") == 1, "Wegvaren beëindigt het bijliggen")

	# 10. Geen valse meldingen: rechtdoor halve wind mét vlagen
	print("-- 10. Geen valse meldingen --")
	var evn := _run("rechtdoor met vlagen", [{"secs": 60.0, "twa": 90.0, "sheet": 0.58}], {"gusts": true})
	_assert(evn.is_empty(), "60 s halve wind met vlagen: geen manoeuvres gemeld")

	print("=== DONE: %d failure(s) out of %d checks (%.1f s) ===" % [_failures, _checks, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(1 if _failures > 0 else 0)
