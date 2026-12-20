extends SceneTree
## Zeilen strijken en hijsen: inputs "main_hoist" / "jib_hoist" (1 = gehesen, 0 = gestreken) in BoatPhysics.
## Controleert snelheid van strijken/hijsen, dat een gestreken zeil geen kracht meer geeft,
## dat de vlet op alleen de fok nog vaart, en dat er nergens NaN ontstaat.

var _failures: int = 0
var _n: int = 0


func _assert(cond: bool, msg: String) -> void:
	_n += 1
	if cond:
		print("  [PASS] ", msg)
	else:
		print("  [FAIL] ", msg)
		_failures += 1


func _make(wind: float) -> Dictionary:
	var env := EnvState.new()
	env.wind_from = deg_to_rad(225.0)
	env.wind_base_from = env.wind_from
	env.wind_speed = wind
	env.gust_enabled = false
	env.sim_time = 0.0
	env.rebuild_waves()
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	return {"env": env, "phys": phys}


## Vaart op vaste ware-windhoek; geeft gemiddelde snelheid over de tweede helft en controleert op NaN.
func _run(twa_deg: float, sheet: float, main_h: float, jib_h: float, wind: float, secs: float, jib_mode: String = "normal", pre: Dictionary = {}, board: float = 1.0) -> Dictionary:
	var ctx := _make(wind)
	var env: EnvState = ctx["env"]
	var phys: BoatPhysics = ctx["phys"]
	var h_target := deg_to_rad(225.0 + twa_deg)
	phys.reset_state(0.0, 0.0, h_target)
	phys.u = 1.4
	var dt := 1.0 / 60.0
	var steps := int(secs * 60.0)
	var err_i := 0.0
	var sum_v := 0.0; var sum_u := 0.0; var n := 0
	var nan := false
	var pre_steps := int(float(pre.get("secs", 0.0)) * 60.0)
	for i in range(pre_steps + steps):
		var hdg := phys.get_compass_heading()
		var err := atan2(sin(h_target - hdg), cos(h_target - hdg))
		err_i = clampf(err_i + err * dt, -0.6, 0.6)
		var rud := phys.pilot_helm(err * 2.6 + err_i * 1.1 + phys.r * 1.4)
		var in_pre := i < pre_steps
		var out := phys.step({
			"rudder": rud, "sheet": sheet, "jib_sheet": 0.4, "jib_mode": jib_mode, "board": 1.0 if in_pre else board,
			"main_hoist": 1.0 if in_pre else main_h, "jib_hoist": 1.0 if in_pre else jib_h,
		}, env, null, dt)
		env.sim_time += dt
		var spd := float(out["speed"])
		if is_nan(spd) or is_nan(phys.pos.x) or is_nan(phys.phi):
			nan = true
			break
		if i >= pre_steps + steps / 2:
			sum_v += spd; sum_u += phys.u; n += 1
	return {"v": sum_v / maxf(1.0, float(n)), "u": sum_u / maxf(1.0, float(n)), "nan": nan, "phys": phys}


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	print("=== Zeilen strijken & hijsen ===")

	# 1. Snelheid van strijken / hijsen (los van de rest van de fysica).
	var h := 1.0
	for i in range(60):
		h = BoatPhysics._hoist_toward(h, 0.0, 1.0 / 60.0)
	_assert(absf(h - 0.5) < 0.02, "Strijken gaat ~2 s: na 1 s half gestreken (%.2f)" % h)
	for i in range(70):
		h = BoatPhysics._hoist_toward(h, 0.0, 1.0 / 60.0)
	_assert(h == 0.0, "Na ruim 2 s helemaal gestreken")
	for i in range(120):
		h = BoatPhysics._hoist_toward(h, 1.0, 1.0 / 60.0)
	_assert(absf(h - 0.5) < 0.02, "Hijsen gaat ~4 s: na 2 s half gehesen (%.2f)" % h)

	# 2. Halve wind, 3 Bft: alles op vs. alleen fok vs. niets.
	var full := _run(90.0, 0.45, 1.0, 1.0, 4.4, 30.0)
	var jib_only := _run(90.0, 0.45, 0.0, 1.0, 4.4, 30.0)
	# Alleen grootzeil wordt eerlijk getrimd: halve wind zonder fok wil de giek verder uit (0,45 is te strak).
	var main_only := _run(90.0, 0.45, 1.0, 0.0, 4.4, 30.0)
	var main_eased := _run(90.0, 0.60, 1.0, 0.0, 4.4, 30.0)
	if float(main_eased["v"]) > float(main_only["v"]):
		main_only = main_eased
	# Voor top en takel met het zwaard op (zoals bij aanleggen aan lager wal): je drijft vooral zijwaarts af.
	var bare := _run(90.0, 0.45, 0.0, 0.0, 4.4, 80.0, "normal", {}, 0.0)
	print("  halve wind 3 Bft: alles %.2f · alleen fok %.2f · alleen groot %.2f · voor top en takel %.2f m/s (vooruit %.2f)" % [full["v"], jib_only["v"], main_only["v"], bare["v"], bare["u"]])
	_assert(not (full["nan"] or jib_only["nan"] or main_only["nan"] or bare["nan"]), "Geen NaN met gestreken zeilen")
	_assert(float(full["v"]) > 1.2, "Met beide zeilen vaart hij normaal (> 1,2 m/s)")
	# Fok = 4,0 m2 (zeilen.fok in vlet_physics.json, was 2,6 m2): halve wind trekt hij alleen nog een flink eind.
	_assert(float(jib_only["v"]) < float(full["v"]) * 0.9 and float(jib_only["v"]) > 0.3, "Op alleen de fok nog vaart, maar duidelijk minder")
	_assert(float(main_only["v"]) < float(full["v"]) and float(main_only["v"]) > 0.5 * float(full["v"]), "Alleen grootzeil: trager dan vol, maar nog goed varen (%.2f m/s)" % float(main_only["v"]))
	_assert(absf(float(bare["u"])) < float(full["v"]) * 0.3, "Voor top en takel, zwaard op: hooguit 30%% van de normale vaart vooruit (%.2f m/s)" % float(bare["u"]))
	var pb: BoatPhysics = bare["phys"]
	_assert(pb.main_hoist == 0.0 and pb.jib_hoist == 0.0 and pb.main_f == 0.0 and pb.jib_f == 0.0, "Gestreken zeilen geven 0 N zeilkracht")

	# 3. Eerst varen, dan strijken: de vaart loopt er langzaam uit (een vlet glijdt lang door). Daarna weer hijsen: vaart komt terug.
	var struck := _run(90.0, 0.45, 0.0, 0.0, 4.4, 80.0, "normal", {"secs": 20.0}, 0.0)
	_assert(absf(float(struck["u"])) < float(full["v"]) * 0.3, "Na strijken (zwaard op) loopt de vaart eruit (vooruit %.2f m/s)" % float(struck["u"]))
	var ps: BoatPhysics = struck["phys"]
	ps.reset_state(0.0, 0.0, deg_to_rad(315.0))
	_assert(ps.main_hoist == 1.0 and ps.jib_hoist == 1.0, "Reset hijst de zeilen weer")

	# 4. Ruime wind 4 Bft met gevierde schoot (bekend lastig gebied) en fok bak + gestreken grootzeil.
	var broad := _run(140.0, 0.8, 0.0, 1.0, 6.7, 20.0)
	_assert(not broad["nan"], "Ruime wind 4 Bft op alleen de fok: geen NaN (%.2f m/s)" % float(broad["v"]))
	var bak := _run(120.0, 0.8, 0.0, 1.0, 6.7, 20.0, "bak")
	_assert(not bak["nan"], "Fok bak met gestreken grootzeil: geen NaN (%.2f m/s)" % float(bak["v"]))

	print("=== DONE: %d failure(s) out of %d assertions (%.1f s) ===" % [_failures, _n, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(1 if _failures > 0 else 0)
