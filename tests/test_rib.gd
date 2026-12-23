extends SceneTree
## Headless test: RIB-tender (2,5 m, 25 pk) — RibPhysics.
## Drijven in rust, in planee komen, topsnelheid ~50 km/u, sturen, achteruit, stabiliteit, vliegen, wheelie,\n## overpowered gedrag (schroefkoppel, doorslaan in bochten, chine walk, stampen).
## Run: godot --headless --path . --script res://tests/test_rib.gd

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _sim(env: EnvState, rib: RibPhysics, secs: float, cb: Callable = Callable()) -> void:
	var n := int(secs * 60.0)
	for i in n:
		if cb.is_valid():
			cb.call(i)
		rib.step(env, null, 1.0 / 60.0)
		env.sim_time += 1.0 / 60.0


## Planeert eerst rustig (~25 km/u), geeft dan een gasstoot. "hold" = vol gas houden,
## "ctrl" = gas doseren op de boeghoek (zoals een speler doet), "low_trim" = vol gas met trim 0,4.
func _wheelie_run(env: EnvState, mode: String) -> Dictionary:
	var rib := RibPhysics.new()
	rib.reset_state(0.0, 0.0, 0.0, 0.0)
	_sim(env, rib, 4.0)
	rib.trim = 0.4
	rib.throttle = 0.35
	_sim(env, rib, 8.0)
	rib.trim = 0.4 if mode == "low_trim" else 1.0
	_sim(env, rib, 2.0)
	var st := {"thr": 0.35, "min": 99.0, "max": 0.0, "peak": 0.0, "t_up": 0.0, "cap": false}
	_sim(env, rib, 6.0, func(i: int) -> void:
		var want := 1.0
		var p := rad_to_deg(rib.trim_angle)
		if mode == "ctrl" and i > 30:
			want = clampf(0.55 + (25.0 - p) * 0.03 - rad_to_deg(rib.omega.dot(rib.basis.z)) * 0.012, 0.0, 1.0)
		st["thr"] = move_toward(st["thr"], want, (1.6 if want > st["thr"] else 2.5) / 60.0)
		rib.throttle = st["thr"]
		st["peak"] = maxf(st["peak"], p)
		if i > 120:   # na 2 s: de gasstoot zelf schiet altijd even door
			st["min"] = minf(st["min"], p)
			st["max"] = maxf(st["max"], p)
		if p > 10.0:
			st["t_up"] += 1.0 / 60.0
		if rib.is_capsized():
			st["cap"] = true)
	st["v"] = rib.speed * 3.6
	return st


## Vol gas rechtuit vanuit stilstand met een vaste trim; meet 0-40, rol en stampen na 10 s.
func _top_run(env: EnvState, trim: float) -> Dictionary:
	var rib := RibPhysics.new()
	rib.reset_state(0.0, 0.0, 0.0, 0.0)
	_sim(env, rib, 4.0)
	rib.trim = trim
	rib.throttle = 1.0
	var st := {"t40": -1.0, "rmin": 99.0, "rmax": -99.0, "pmin": 99.0, "pmax": -99.0, "rib": rib}
	_sim(env, rib, 20.0, func(i: int) -> void:
		if float(st["t40"]) < 0.0 and rib.speed * 3.6 >= 40.0:
			st["t40"] = float(i) / 60.0
		if i > 600:
			var r := rad_to_deg(asin(clampf(rib.basis.z.y, -1.0, 1.0)))   # + = naar bakboord
			var p := rad_to_deg(rib.trim_angle)
			st["rmin"] = minf(st["rmin"], r); st["rmax"] = maxf(st["rmax"], r)
			st["pmin"] = minf(st["pmin"], p); st["pmax"] = maxf(st["pmax"], p))
	return st


func _initialize() -> void:
	print("=== RIB-tender: glijboot-fysica ===")
	var env := EnvState.new()
	env.wind_speed = 2.0
	env.rebuild_waves()
	var rib := RibPhysics.new()

	# 1. In rust: drijft op een kleine diepgang, ligt recht
	rib.reset_state(0.0, 0.0, 0.0, 0.3)
	_sim(env, rib, 6.0)
	var draft := env.water_height(rib.pos.x, rib.pos.z, env.sim_time) - (rib.pos.y - 0.18)
	_assert(absf(rib.vel.y) < 0.15 and rib.pos.y > -0.2 and rib.pos.y < 0.2, "drijft stil (y = %.3f m, vy = %.3f)" % [rib.pos.y, rib.vel.y])
	_assert(draft > 0.02 and draft < 0.2, "diepgang %.0f cm" % (draft * 100.0))
	_assert(absf(rib.basis.y.dot(Vector3.UP) - 1.0) < 0.02, "ligt recht in rust")

	# 2. Vol gas rechtuit: snelheid, planeren, topsnelheid
	rib.trim = 0.5
	rib.throttle = 1.0
	var st := {"t_plane": -1.0, "max_trim": 0.0}   # lambda's vangen waarden, dus state in een Dictionary
	var log := []
	_sim(env, rib, 25.0, func(i: int) -> void:
		if st["t_plane"] < 0.0 and rib.planing:
			st["t_plane"] = float(i) / 60.0
		st["max_trim"] = maxf(st["max_trim"], rib.trim_angle)
		if i % 120 == 0:
			log.append("t=%4.1fs v=%5.1f km/u trim=%4.1f° nat=%3d%% stuw=%4.0f N" % [float(i) / 60.0, rib.speed * 3.6, rad_to_deg(rib.trim_angle), int(rib.wet_frac * 100.0), rib.thrust]))
	for l in log:
		print("     ", l)
	var vtop := rib.speed * 3.6
	var t_plane: float = st["t_plane"]
	var max_trim: float = st["max_trim"]
	_assert(t_plane > 0.0 and t_plane < 6.0, "komt snel in planee (na %.1f s)" % t_plane)
	_assert(vtop > 44.0 and vtop < 56.0, "topsnelheid ~50 km/u (%.1f km/u)" % vtop)
	_assert(rib.wet_frac < 0.6, "planeert: maar %d%% van de bodem nat" % int(rib.wet_frac * 100.0))
	_assert(max_trim > deg_to_rad(2.0), "boeg komt omhoog bij het opplaneren (max %.1f°)" % rad_to_deg(max_trim))
	_assert(not rib.is_capsized(), "blijft rechtop op topsnelheid")
	var hdg0 := rib.get_compass_heading()
	# 25 pk op 2,5 m: het schroefkoppel laat hem overhellen naar bakboord en zachtjes die kant op trekken
	# (je moet een beetje bijsturen), maar hij slingert niet alle kanten op
	var hdg_w := rad_to_deg(atan2(sin(hdg0), cos(hdg0)))
	_assert(hdg_w < 0.0 and hdg_w > -40.0, "schroefkoppel trekt zachtjes naar bakboord (koers %.1f° na 25 s zonder bijsturen)" % hdg_w)

	# 3. Sturen: D (steer +) draait de boeg naar stuurboord (kompaskoers neemt toe)
	rib.steer = 1.0
	_sim(env, rib, 1.0)
	var dh := atan2(sin(rib.get_compass_heading() - hdg0), cos(rib.get_compass_heading() - hdg0))
	_assert(dh > 0.2, "stuurboord-uitslag draait naar stuurboord (%.0f° in 1 s)" % rad_to_deg(dh))
	_sim(env, rib, 6.0)
	_assert(not rib.is_capsized(), "volle bocht op snelheid: niet omgeslagen")
	rib.steer = 0.0

	# 4. Gas eraf: valt van plane en stopt
	rib.throttle = 0.0
	_sim(env, rib, 15.0)
	print("     na 15 s uitlopen: vel=%s omega=%s nat=%d%%" % [rib.vel, rib.omega, int(rib.wet_frac * 100.0)])
	_assert(rib.speed < 1.0, "zonder gas komt hij tot stilstand (%.2f m/s)" % rib.speed)

	# 5. Achteruit
	rib.throttle = -1.0
	_sim(env, rib, 4.0)
	_assert(rib.vel.dot(rib.basis.x) < -0.5, "achteruit varen (%.2f m/s)" % rib.vel.dot(rib.basis.x))
	rib.throttle = 0.0

	# 6. Vliegen: met topsnelheid van een golfrug af (opwaartse snelheid) komt hij los van het water
	rib.reset_state(0.0, 0.0, 0.0, 0.0)
	rib.vel = Vector3(0.0, 2.6, -13.5)
	rib.pos.y = 0.15
	var air := {"max": 0.0}
	_sim(env, rib, 4.0, func(_i: int) -> void:
		air["max"] = maxf(air["max"], rib.air_time))
	var max_air: float = air["max"]
	_assert(max_air > 0.2, "kan vliegen (%.2f s los van het water)" % max_air)
	_assert(not rib.is_capsized() and not is_nan(rib.pos.x), "landt weer heel")

	# 7. Wheelie: met de motor uitgetrimd een gasstoot geven tilt de boeg hoog uit het water;
	#    door het gas te doseren hou je hem daar (labiel evenwicht, net als op een fiets)
	var wh := _wheelie_run(env, "hold")
	_assert(float(wh["peak"]) > 45.0, "vol gas vasthouden na een gasstoot: boeg schiet steil omhoog (max %.0f°)" % float(wh["peak"]))
	var wc := _wheelie_run(env, "ctrl")
	print("     wheelie gedoseerd: %.0f°..%.0f°, %.1f s boven 10°, eind %.0f km/u" % [float(wc["min"]), float(wc["max"]), float(wc["t_up"]), float(wc["v"])])
	_assert(float(wc["min"]) > 5.0 and float(wc["max"]) < 40.0, "met gas doseren blijft de boeg tussen 5° en 40° (stampen op topsnelheid tikt hem soms even omlaag)")
	_assert(float(wc["t_up"]) > 3.0 and not bool(wc["cap"]), "wheelie %.1f s volgehouden zonder om te slaan" % float(wc["t_up"]))
	var wl := _wheelie_run(env, "low_trim")
	_assert(float(wl["peak"]) < 22.0, "met de motor half ingetrimd geen wheelie (max %.0f°)" % float(wl["peak"]))

	# 8. Overpowered (25 pk op 2,5 m, fabrikanten keuren 6-10 pk): koppel, doorslaan, chine walk
	var o4 := _top_run(env, 0.4)
	var o1 := _top_run(env, 1.0)
	print("     trim 0,4: 0-40 in %.2f s, rol %.1f°..%.1f°  ·  trim 1,0: rol %.1f°..%.1f°, stampen %.1f°..%.1f°" % [float(o4["t40"]), float(o4["rmin"]), float(o4["rmax"]), float(o1["rmin"]), float(o1["rmax"]), float(o1["pmin"]), float(o1["pmax"])])
	_assert(float(o4["t40"]) > 0.0 and float(o4["t40"]) < 3.0, "beest van een motor: 0-40 km/u in %.1f s" % float(o4["t40"]))
	_assert(float(o4["rmin"]) > 0.3, "schroefkoppel laat hem naar bakboord hellen (min %.1f°)" % float(o4["rmin"]))
	var r4: float = float(o4["rmax"]) - float(o4["rmin"])
	var r1: float = float(o1["rmax"]) - float(o1["rmin"])
	_assert(r1 > 2.0 * r4 and r1 > 8.0, "chine walk op topsnelheid met de motor uitgetrimd (rolt %.0f° heen en weer, ingetrimd %.0f°)" % [r1, r4])
	_assert(float(o1["pmax"]) - float(o1["pmin"]) > 5.0, "stampt (porpoising) met de motor uitgetrimd (%.0f°)" % (float(o1["pmax"]) - float(o1["pmin"])))
	var rb: RibPhysics = o4["rib"]
	rb.steer = 1.0
	var bend := {"vent": 0.0, "yr": 0.0}
	_sim(env, rb, 2.0, func(_i: int) -> void:
		bend["vent"] = maxf(bend["vent"], rb.vent)
		bend["yr"] = maxf(bend["yr"], absf(rb.omega.y)))
	_assert(float(bend["vent"]) > 0.15, "vol gas in een krappe bocht: schroef slaat door (%.2f)" % float(bend["vent"]))
	_assert(rad_to_deg(float(bend["yr"])) > 90.0, "en de spiegel breekt uit (draait %.0f°/s)" % rad_to_deg(float(bend["yr"])))
	rb.steer = 0.0
	rb.throttle = 0.3
	_sim(env, rb, 1.5)
	_assert(rb.vent < 0.05, "gas terug: schroef pakt weer (%.2f)" % rb.vent)
	# 8b. In de bocht leunt hij naar binnen, naar beide kanten en meer bij meer snelheid
	for kant: float in [-1.0, 1.0]:
		var leun := []
		for gas: float in [0.25, 0.75]:
			var bo := RibPhysics.new()
			bo.reset_state(0.0, 0.0, 0.0, 0.0)
			bo.trim = 0.4
			bo.throttle = gas
			_sim(env, bo, 10.0)
			bo.steer = 0.4 * kant
			_sim(env, bo, 3.0)
			leun.append(-rad_to_deg(asin(clampf(bo.basis.z.y, -1.0, 1.0))) * kant)
		_assert(leun[0] > 0.5 and leun[1] > 9.0 and leun[1] < 25.0 and leun[1] > leun[0] + 3.0, "bocht naar %s: leunt naar binnen, rustig %.0f°, hard %.0f°" % ["stuurboord" if kant > 0.0 else "bakboord", leun[0], leun[1]])
	# 9. Gevoel: 0-40-stopwatch en waarschuwingen (RibFeel, zonder camera)
	var fr := RibPhysics.new()
	var feel := RibFeel.new()
	fr.reset_state(0.0, 0.0, 0.0, 0.0)
	_sim(env, fr, 3.0, func(_i: int) -> void: feel.update(1.0 / 60.0, fr, null, 0.0))
	fr.throttle = 1.0
	_sim(env, fr, 5.0, func(_i: int) -> void: feel.update(1.0 / 60.0, fr, null, 1.0))
	_assert(feel.last_040 > 1.5 and feel.last_040 < 3.5 and feel.stopwatch_text().begins_with("0–40"), "stopwatch: %s" % feel.stopwatch_text())
	_assert(feel.warning(fr) == "", "rustig rechtuit: geen waarschuwing")
	fr.vent = 0.8
	_assert(feel.warning(fr).begins_with("SCHROEF"), "waarschuwing bij doorslaan: %s" % feel.warning(fr))

	# 10. Turbo (ontwikkeloptie, 100 pk): ongeveer 130 km/u, blijft recht en luistert naar het roer, ook met golven
	for wind: float in [1.0, 8.0]:
		env.wind_speed = wind
		env.rebuild_waves()
		var tb := RibPhysics.new()
		tb.turbo = true
		tb.trim = 1.0
		tb.reset_state(0.0, 0.0, 0.0, 0.0)
		tb.throttle = 1.0
		var scheef := {"max": 0.0}
		_sim(env, tb, 15.0, func(_i: int) -> void: scheef["max"] = maxf(scheef["max"], rad_to_deg(tb.basis.y.angle_to(Vector3.UP))))
		_assert(tb.speed * 3.6 > 120.0 and tb.speed * 3.6 < 145.0, "turbo bij %.0f m/s wind: %.0f km/u" % [wind, tb.speed * 3.6])
		var k0 := tb.get_compass_heading()
		tb.steer = 1.0
		_sim(env, tb, 2.0, func(_i: int) -> void: scheef["max"] = maxf(scheef["max"], rad_to_deg(tb.basis.y.angle_to(Vector3.UP))))
		var bocht := rad_to_deg(wrapf(tb.get_compass_heading() - k0, -PI, PI))
		_assert(bocht > 20.0 and bocht < 120.0, "  stuurt op topsnelheid (%.0f° in 2 s)" % bocht)
		_assert(float(scheef["max"]) < 12.0, "  blijft recht liggen (hooguit %.0f° scheef)" % float(scheef["max"]))

	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)
