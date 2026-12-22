extends "res://tests/test_sail.gd"
## Pompen met het roer (scripts/core/boat_physics.gd), vlet en lelieschouw, windstil en zonder zeil:
## heen en weer halen geeft een beetje vaart, nooit zoveel als wrikken met een riem (tests/test_wrikken.gd, ~1 m/s);
## een vastgehouden roer drijft de boot niet aan; en het blad duwt altijd tegen zijn eigen beweging in,
## ook als het water van achteren komt.
## Run: godot --headless --path . --script res://tests/test_roer_pompen.gd

const STAP := 1.0 / 60.0
var _fout := 0


func _ok(goed: bool, tekst: String) -> void:
	print("  [%s] %s" % ["PASS" if goed else "FAIL", tekst])
	_fout += 0 if goed else 1


func _boot(soort: String, vaart: float) -> BoatPhysics:
	var p := BoatPhysics.new()
	p.load_config(BootType.van(soort)["config"])
	p.init_geometry(BootType.model(soort))
	p.reset_state(0.0, 0.0, 0.0)
	p.u = vaart
	return p


func _stap(p: BoatPhysics, env: EnvState, roer: float) -> void:
	env.sim_time += STAP
	p.step({"rudder": roer, "sheet": 1.0, "jib_sheet": 1.0, "main_hoist": 0.0, "jib_hoist": 0.0, "board": 1.0}, env, null, STAP)


func _initialize() -> void:
	for soort: String in [BootType.VLET, BootType.SCHOUW]:
		print("-- %s --" % soort)
		# 1. A en D om de beurt, met de demping van het toetsenbord (main.gd: 3/s)
		for half: float in [0.35, 0.6, 1.0]:
			var env: EnvState = _make_sim(0.01)["env"]
			var p := _boot(soort, 0.0)
			var knop := 0.0
			var kracht := 0.0; var draai := 0.0; var arbeid := 0.0
			for i in 60 * 12:
				knop = lerpf(knop, 1.0 if fmod(i * STAP, 2.0 * half) < half else -1.0, 3.0 * STAP)
				_stap(p, env, knop)
				kracht = maxf(kracht, Vector2(p.telemetry["roer_Fx_N"], p.telemetry["roer_Fport_N"]).length())
				draai = maxf(draai, absf(rad_to_deg(p.r)))
				arbeid += absf(p.rudder_stock_moment_Nm * p.rudder_rate) * STAP / 12.0
			_ok(absf(p.u) < 0.65 and draai < 15.0 and kracht < 600.0 and arbeid < 120.0,
					"pompen, %.2f s per slag: na 12 s %.2f m/s, draait hooguit %.0f gr/s, piek %.0f N, %.0f W aan de helmstok" % [half, p.u, draai, kracht, arbeid])

		# 2. stilliggend het roer dwars trekken en vasthouden: een duwtje dat langzaam uitdooft
		var env2: EnvState = _make_sim(0.01)["env"]
		var q := _boot(soort, 0.0)
		var top := 0.0; var weg := 0.0; var vorig := q.yaw
		for i in 60 * 20:
			_stap(q, env2, minf(1.0, i * STAP * 2.0))
			top = maxf(top, absf(rad_to_deg(q.r)))
			weg += rad_to_deg(wrapf(q.yaw - vorig, -PI, PI)); vorig = q.yaw
		_ok(top < 10.0 and absf(rad_to_deg(q.r)) < 0.85 * top and absf(q.u) < 0.1,
				"roer vast uit stilstand: top %.1f gr/s, na 20 s %.1f gr/s, %.2f m/s, %.0f gr gedraaid" % [top, absf(rad_to_deg(q.r)), q.u, absf(weg)])

		# 3. met vaart werkt het roer gewoon
		var env3: EnvState = _make_sim(0.01)["env"]
		var s := _boot(soort, 1.5)
		var begin := s.get_compass_heading()
		for i in 60 * 4:
			_stap(s, env3, 0.5)
		_ok(rad_to_deg(angle_difference(begin, s.get_compass_heading())) > 30.0,
				"met vaart en half roer: %.0f gr in 4 s" % rad_to_deg(angle_difference(begin, s.get_compass_heading())))

		# 4. het water remt de zwaai, ook als de boot achteruit gaat
		for vaart: float in [0.0, 1.0, -1.0]:
			var env4: EnvState = _make_sim(0.01)["env"]
			var b := _boot(soort, vaart)
			var c := _boot(soort, vaart)
			for i in 6:
				_stap(b, env4, 0.0)
				_stap(c, env4, 0.0)
			b.rudder_rate = 1.0; b._prev_roer_rate = 1.0
			b._prev_roer_vs -= STAP      # 1 rad/s, zonder versnelling
			b.step({"rudder": b.rudder, "free_helm": true, "sheet": 1.0, "jib_sheet": 1.0, "main_hoist": 0.0, "jib_hoist": 0.0, "board": 1.0}, env4, null, STAP)
			c.step({"rudder": c.rudder, "free_helm": true, "sheet": 1.0, "jib_sheet": 1.0, "main_hoist": 0.0, "jib_hoist": 0.0, "board": 1.0}, env4, null, STAP)
			var verschil := BoatPhysics.ROER_CP_DRAAI * (b.rudder_stock_moment_Nm - c.rudder_stock_moment_Nm)
			_ok(verschil * b.rudder_rate < 0.0, "bij %.0f m/s remt het water de zwaai (%.0f Nm bij %.1f rad/s)" % [vaart, verschil, b.rudder_rate])

		# 5. roer plat vastgehouden: geen verplaatst water, geen pompkracht, en de boot krijgt er geen energie bij,
		#    of hij nu stilligt, vaart, deinst of om zijn as draait
		for geval: Array in [[0.0, 0.0], [1.0, 0.0], [-0.5, 0.0], [0.0, 0.5]]:
			var env5: EnvState = _make_sim(0.01)["env"]
			var d := _boot(soort, 0.0)
			for i in 60 * 6:
				_stap(d, env5, 1.0)
			d.u = geval[0]; d.v = 0.0; d.r = geval[1]
			var pomp := 0.0; var water := 0.0; var werk := 0.0
			for i in 60 * 10:
				_stap(d, env5, 1.0)
				pomp = maxf(pomp, d.roer_pompkracht.length())
				water = maxf(water, d.roer_water_m3s)
				werk += (float(d.telemetry["roer_Fx_N"]) * d.u + float(d.telemetry["roer_Fport_N"]) * d.v + float(d.telemetry["roer_gier_Nm"]) * d.r) * STAP
			_ok(pomp < 0.5 and water < 1e-3 and werk < 0.1,
					"roer plat, vaart %.1f m/s, draai %.1f rad/s: pompkracht %.2f N, water %.3f l/s, arbeid op de boot %.1f J" % [geval[0], geval[1], pomp, water * 1000.0, werk])
		var env6: EnvState = _make_sim(0.01)["env"]
		var z := _boot(soort, 0.0)
		var meest := 0.0; var liter := 0.0
		for i in 60:
			_stap(z, env6, 1.0)
			meest = maxf(meest, z.roer_pompkracht.length()); liter = maxf(liter, z.roer_water_m3s * 1000.0)
		_ok(meest > 20.0 and liter > 10.0, "roer verplaatsen geeft wel kracht: %.0f N bij hooguit %.0f l/s" % [meest, liter])
	print("DONE %s" % ("FAIL" if _fout > 0 else "OK"))
	quit(1 if _fout > 0 else 0)
