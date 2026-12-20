extends SceneTree
## Headless test: RIB-tender (2,5 m, 25 pk) — RibPhysics.
## Drijven in rust, in planee komen, topsnelheid ~50 km/u, sturen, achteruit, stabiliteit, vliegen.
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
	_assert(absf(atan2(sin(hdg0), cos(hdg0))) < 0.15, "vaart rechtdoor (koers %.1f°)" % rad_to_deg(hdg0))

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

	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)
