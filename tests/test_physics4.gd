extends SceneTree
## Parity test for the 4-DOF physics port (scripts/physics4/): the GDScript version must give the same numbers as
## the JavaScript reference (web version, src/physics/). Golden values: tests/physics4_golden.json, made with
## tools/physics4_golden.mjs. Plus the sign checks from the plan (fase 1-4).
## Run: godot --headless --path . --script res://tests/test_physics4.gd

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _near(a: float, b: float, tol_rel: float, tol_abs: float) -> bool:
	return absf(a - b) <= maxf(tol_abs, tol_rel * absf(b))


func _sail(d: Dictionary) -> Dictionary:
	return {"delta_main": d.deltaMain, "omega_main": d.omegaMain, "delta_jib": d.deltaJib, "omega_jib": d.omegaJib}


func _ctl(d: Dictionary) -> Dictionary:
	return {"tiller": d.tillerAngle, "main_sheet_max": d.mainSheetMax, "jib_sheet_max": d.jibSheetMax, "jib_mode": d.jibMode, "board_depth": d.boardDepth}


func _schedule(kind: String, t: float) -> Dictionary:
	if kind == "tack":
		return {"rudder": -1.0 if t > 4.0 and t < 14.0 else 0.0, "sheet": 0.12, "jib_sheet": 0.15, "jib_mode": "normal", "board": 1.0}
	return {"rudder": 0.0, "sheet": 0.5, "jib_sheet": 0.45, "jib_mode": "normal", "board": 1.0}


func _init() -> void:
	print("=== 4-DOF physics port: sign checks ===")
	var phi := deg_to_rad(30.0)
	var mast := P4Math.body_to_level(Vector3(0, 0, -2.1), phi)
	_assert(_near(mast.y, 1.05, 1e-4, 1e-4) and _near(mast.z, -1.8187, 1e-3, 1e-3), "mast point at phi +30 -> (0, +1.05, -1.82)")
	var st := {"u": 2.0, "v": 0.0, "p": 0.0, "r": 0.0, "phi": 0.0}
	var rud := P4Foil.compute(P4Hull.rudder_element(deg_to_rad(-10.0)), st, Vector3.ZERO, P4Hull.rudder_pt_vel(st))
	_assert(rud.F_0.y < 0.0 and rud.N > 0.0, "rudder, tiller to port going ahead: Fy < 0, N > 0 (bow to SB)")
	var back := {"u": -1.0, "v": 0.0, "p": 0.0, "r": 0.0, "phi": 0.0}
	var rud2 := P4Foil.compute(P4Hull.rudder_element(deg_to_rad(-10.0)), back, Vector3.ZERO, P4Hull.rudder_pt_vel(back))
	_assert(rud2.F_0.y > 0.0 and rud2.N < 0.0, "same tiller going astern: Fy > 0, N < 0 (reversed)")
	var lon := P4Hull.longitudinal(2.7, 0.0, 0.25)
	_assert(_near(lon.R_fric + lon.R_wave, 508.0, 0.01, 1.0), "hull resistance at 2.7 m/s ~508 N (%.1f)" % (lon.R_fric + lon.R_wave))
	_assert(P4Stab.flooding(deg_to_rad(41.0), 225.0).is_flooding and not P4Stab.flooding(deg_to_rad(40.0), 225.0).is_flooding, "flooding at ~40.8 deg with 225 kg crew")

	print("=== parity with the JavaScript reference ===")
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/physics4_golden.json"))
	for c in g.forces:
		var s := PackedFloat64Array(c.s)
		var env := {"wind_x": c.wind[0], "wind_y": c.wind[1], "fleet": c.get("fleet", [])}
		var f := P4Solver.forces(s, _sail(c.sail), _ctl(c.ctl), env, P4Const.default_crew())
		var o: Dictionary = c.out
		var ok := _near(f.sum_fx, o.fx, 1e-4, 1e-3) and _near(f.sum_fy, o.fy, 1e-4, 1e-3) and _near(f.sum_k, o.k, 1e-4, 1e-3) \
			and _near(f.sum_n, o.n, 1e-4, 1e-3) and _near(f.sails.tau_main, o.tauMain, 1e-4, 1e-3) and _near(f.sails.tau_jib, o.tauJib, 1e-4, 1e-3) \
			and _near(f.sails.gamma_aw, o.gamma, 1e-5, 1e-6)
		_assert(ok, "forces '%s': Fx %.2f/%.2f Fy %.2f/%.2f K %.1f/%.1f N %.2f/%.2f" % [c.name, f.sum_fx, o.fx, f.sum_fy, o.fy, f.sum_k, o.k, f.sum_n, o.n])

	for run in g.runs:
		var b := P4Solver.new({"psi": float(run.psi0), "u": 1.2})
		var ctl_map := P4Ctl.new()
		var env := {"wind_x": float(run.windX), "wind_y": float(run.windY)}
		var last: Dictionary = {}
		var n := int(round(float(run.secs) * 60.0))
		var worst := 0.0
		var worst_at := ""
		var k := 0
		for i in range(1, n + 1):
			var t := i / 60.0
			var ctl := ctl_map.game_controls(_schedule(run.schedule, t), b.phi, last, 1.0 / 60.0)
			last = b.advance(ctl, env, 1.0 / 60.0)
			if i % 60 == 0:
				var ref: Dictionary = run.samples[k]
				k += 1
				for key in ["X", "Y", "psi", "phi", "u", "v"]:
					var mine: float = b.get(key)
					var e := absf(mine - float(ref[key]))
					if e > worst:
						worst = e
						worst_at = "%s at %d s (%.5f vs %.5f)" % [key, int(t), mine, float(ref[key])]
		_assert(worst < 2e-3, "run '" + str(run.name) + "' (" + str(int(run.secs)) + " s): largest difference " + str(snappedf(worst, 1e-9)) + " " + worst_at)

	print("=== game bridge (BoatPhysics4, Godot axes) ===")
	var envs := EnvState.new()
	envs.wind_from = 0.0          # wind from the north
	envs.wind_base_from = 0.0
	envs.wind_speed = 5.2
	envs.rebuild_waves()
	var bp := BoatPhysics4.new()
	bp.reset_state(0.0, 0.0, deg_to_rad(90.0))  # bow east, beam reach
	_assert(absf(bp.yaw) < 1e-9, "compass 90 deg (east) -> Godot yaw 0 (bow +X)")
	var out: Dictionary = {}
	for i in 60 * 30:
		out = bp.step({"rudder": 0.0, "sheet": 0.5, "jib_sheet": 0.45, "jib_mode": "normal", "board": 1.0}, envs, null, 1.0 / 60.0)
		envs.sim_time += 1.0 / 60.0
	_assert(out.speed > 1.0 and out.speed < 2.5, "beam reach in 10 kn wind after 30 s from standstill: %.2f m/s (gust x%.2f)" % [out.speed, out.gust])
	_assert(bp.pos.x > 10.0 and absf(bp.pos.z) < 0.5 * bp.pos.x, "sails east (+X): pos (%.1f, %.1f)" % [bp.pos.x, bp.pos.z])
	_assert(bp.solver.phi > 0.0, "wind from port (north) heels the boat to SB: %.1f deg" % rad_to_deg(bp.solver.phi))
	_assert(out.awa < 0.0, "apparent wind from port: awa %.0f deg" % rad_to_deg(out.awa))
	_assert(bp.pitch > -0.2 and bp.pitch < 0.2 and absf(bp.pos.y) < 0.5, "heave/pitch follow the waves")

	print("=== opstarter (automatische update) ===")
	var launcher: GDScript = load("res://scripts/launcher/launcher.gd")
	_assert(launcher != null and launcher.can_instantiate(), "launcher.gd compiles")
	_assert(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/launcher.tscn", "game starts with the launcher")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
