extends SceneTree
## Headless Godot 4.8 test suite validating the fused BoatPhysics (VletSim + 6-DOF wave model).
## Run: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_sail.gd

var _failures: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		print("  [PASS] ", msg)
	else:
		print("  [FAIL] ", msg)
		_failures += 1


func _sim(twa_deg: float, sheet: float, jib_sheet: float, wind: float, opts: Dictionary = {}) -> Dictionary:
	var env := EnvState.new()
	env.wind_from = deg_to_rad(225.0)
	env.wind_base_from = env.wind_from
	env.wind_speed = wind
	env.sim_time = 0.0
	env.rebuild_waves()

	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")

	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.set_hull_points(model.get_hull_buoyancy_points(), float(model.meta.get("mastX", 0.895)))

	var h_target := deg_to_rad(225.0 + twa_deg)
	phys.reset_state(0.0, 0.0, h_target)
	if opts.has("v0"):
		phys.u = float(opts["v0"])

	var secs: int = int(opts.get("secs", 40))
	var free_steer: bool = bool(opts.get("free", false))
	var jib_mode: String = str(opts.get("mode", "normal"))
	var board_val: float = float(opts.get("board", 1.0))
	var fixed_rudder: float = float(opts.get("rudder", 0.0))

	var dt := 1.0 / 120.0
	var steps := secs * 120
	var sum_v := 0.0
	var sum_lee := 0.0
	var sum_heel := 0.0
	var sum_spleet := 0.0
	var n_acc := 0
	var max_heel := 0.0
	var turned := 0.0

	for i in range(steps):
		var hdg := phys.get_compass_heading()
		var err := atan2(sin(h_target - hdg), cos(h_target - hdg))
		var rud := fixed_rudder if free_steer else clampf(err * 2.2 - phys.r * 1.4, -1.0, 1.0)
		var out := phys.step({
			"rudder": rud,
			"sheet": sheet,
			"jib_sheet": jib_sheet,
			"jib_mode": jib_mode,
			"board": board_val,
		}, env, null, dt)
		env.sim_time += dt
		max_heel = maxf(max_heel, absf(phys.phi))
		if i > steps / 2:
			sum_v += float(out["speed"])
			sum_lee += phys.leeway
			sum_heel += absf(phys.phi)
			sum_spleet += float(phys.telemetry.get("spleet_factor", 0.0))
			n_acc += 1
		turned = rad_to_deg(atan2(sin(hdg - h_target), cos(hdg - h_target)))

	var v_avg := sum_v / float(max(1, n_acc))
	return {
		"kn": v_avg * 1.94384,
		"v": v_avg,
		"lee": rad_to_deg(sum_lee / float(max(1, n_acc))),
		"heel": rad_to_deg(sum_heel / float(max(1, n_acc))),
		"max_heel": rad_to_deg(max_heel),
		"turned": turned,
		"spleet": sum_spleet / float(max(1, n_acc)),
		"tel": phys.telemetry.duplicate(true),
	}


func _initialize() -> void:
	print("=== Lelievlet Fused Physics Test Suite (Godot 4.8) ===")

	# 1. Speed per course at 4 Bft (6.2 m/s)
	print("\n1. Polar speed at 4 Bft (6.2 m/s):")
	for entry in [[55.0, 2.2, 4.5, 0.12, 0.05], [90.0, 3.0, 5.5, 0.45, 0.55], [135.0, 2.5, 5.2, 0.85, 0.85]]:
		var r := _sim(entry[0], entry[3], entry[4], 6.2)
		var kn: float = r["kn"]
		_assert(not is_nan(kn) and kn > entry[1] and kn < entry[2],
			"TWA %.0f deg: %.2f kn (heel %.1f deg, lee %.1f deg, spleet %.2f, Fn %.2f) expected %.1f-%.1f" % [
				entry[0], kn, r["heel"], r["lee"], r["spleet"], float(r["tel"]["froude"]), entry[1], entry[2]
			])

	# 2. Trim matters on beam reach
	print("\n2. Sail trim sensitivity (beam reach 90 deg):")
	var tight := _sim(90.0, 0.0, 0.0, 6.2)
	var half := _sim(90.0, 0.45, 0.55, 6.2)
	var loose := _sim(90.0, 1.0, 1.0, 6.2)
	_assert(half["kn"] > tight["kn"] + 0.3 and half["kn"] > loose["kn"] + 0.3,
		"tight %.2f kn < half %.2f kn > loose %.2f kn" % [tight["kn"], half["kn"], loose["kn"]])

	# 3. Centreboard up increases leeway close-hauled
	print("\n3. Centreboard leeway close-hauled (55 deg):")
	var down := _sim(55.0, 0.12, 0.05, 6.2, {"board": 1.0})
	var up := _sim(55.0, 0.12, 0.05, 6.2, {"board": 0.0})
	_assert(absf(up["lee"]) > absf(down["lee"]) * 1.5,
		"board down %.1f deg vs board up %.1f deg" % [down["lee"], up["lee"]])

	# 4. Head to wind stops
	print("\n4. Head to wind (in irons):")
	var htw := _sim(0.0, 0.1, 0.1, 6.2, {"secs": 30})
	_assert(htw["kn"] < 1.2, "head to wind speed %.2f kn (< 1.2 kn)" % htw["kn"])

	# 5. Backed jib bears bow away
	print("\n5. Backed jib bears bow away:")
	var bak := _sim(10.0, 1.0, 0.4, 6.2, {"free": true, "secs": 20, "mode": "bak"})
	_assert(absf(bak["turned"]) > 25.0, "backed jib turned bow %.1f deg (> 25 deg)" % bak["turned"])

	# 6. Stability / no capsize in normal 4 Bft breeze
	print("\n6. KN/GZ Stability in 4 Bft:")
	_assert(half["max_heel"] < 40.0, "max heel %.1f deg (< 40 deg)" % half["max_heel"])

	# 7. VletSim naval physics verification: Faltinsen wave drag & slot effect active
	print("\n7. VletSim naval features (ITTC, Delft, Faltinsen, Slot):")
	var tel: Dictionary = half["tel"]
	_assert(float(tel["R_wrijving_N"]) > 1.0 and float(tel["R_golf_N"]) > 1.0,
		"ITTC friction %.1f N + Delft wave drag %.1f N" % [tel["R_wrijving_N"], tel["R_golf_N"]])
	_assert(absf(float(tel["golf_kracht_x_N"])) > 0.01 or absf(float(tel["golf_kracht_y_N"])) > 0.01,
		"Faltinsen/JONSWAP added wave force (%.1f, %.1f) N for Hs=%.2f m" % [tel["golf_kracht_x_N"], tel["golf_kracht_y_N"], tel["golf_Hs"]])

	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)
