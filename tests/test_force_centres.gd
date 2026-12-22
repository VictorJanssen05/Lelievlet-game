extends SceneTree
## Unit tests for force-resultant locations (CE and CLR).
## Run: godot --headless --path . --script res://tests/test_force_centres.gd

var failures := 0


func _assert(condition: bool, message: String) -> void:
	print("  [PASS] " if condition else "  [FAIL] ", message)
	if not condition:
		failures += 1


func _init() -> void:
	print("=== Resultant centre of effort (CE) ===")
	# F_port = -F_z = 200 N. M_y = 600 Nm about CG.
	# CG=(0.2, z=0.1), sail plane z=0:
	# x_CE = 0.2 + (600 + 0.1*100)/200 = 3.25 m.
	var ce := BoatPhysics.resultant_lateral_centre_x(
		0.2, 0.1, Vector3(100.0, 0.0, -200.0), Vector3(0.0, 600.0, 0.0), 9.0
	)
	_assert(bool(ce["defined"]) and absf(float(ce["x"]) - 3.25) < 1e-6,
		"CE follows the resultant force and yaw moment, including CG lateral offset")

	# A reversed lateral force and reversed moment must preserve the same line of action.
	var ce_reverse := BoatPhysics.resultant_lateral_centre_x(
		0.2, 0.1, Vector3(-100.0, 0.0, 200.0), Vector3(0.0, -600.0, 0.0), 9.0
	)
	_assert(bool(ce_reverse["defined"]) and absf(float(ce_reverse["x"]) - 3.25) < 1e-6,
		"CE is invariant when the complete force system reverses")

	var ce_zero := BoatPhysics.resultant_lateral_centre_x(
		0.2, 0.1, Vector3(100.0, 0.0, 0.0), Vector3.ZERO, 7.0
	)
	_assert(not bool(ce_zero["defined"]) and absf(float(ce_zero["x"]) - 7.0) < 1e-6,
		"CE is reported undefined when lateral resultant is near zero")

	print("=== Resultant centre of lateral resistance (CLR) ===")
	# x_CLR = x_G + (N + Σ(y_i F_x,i))/ΣF_port,i
	var clr := BoatPhysics.lateral_resistance_centre_x(2.85, 200.0, 300.0, 100.0, 2.85)
	_assert(bool(clr["defined"]) and absf(float(clr["x"]) - 4.85) < 1e-6,
		"CLR includes the yaw moment contribution from longitudinal force at lateral offset")

	var clr_zero := BoatPhysics.lateral_resistance_centre_x(2.85, 0.2, 300.0, 100.0, 2.85)
	_assert(not bool(clr_zero["defined"]) and absf(float(clr_zero["x"]) - 2.85) < 1e-6,
		"CLR is reported undefined when lateral resultant is near zero")

	print("=== Instantaneous centre of rotation (ICR) ===")
	var icr := BoatPhysics.instantaneous_centre_of_rotation(2.0, 0.5, 0.25)
	_assert(bool(icr["defined"]) and absf(float(icr["x"]) + 2.0) < 1e-6
		and absf(float(icr["y_port"]) - 8.0) < 1e-6
		and absf(float(icr["radius"]) - sqrt(4.25) / 0.25) < 1e-6,
		"ICR follows rigid-body velocity kinematics relative to CG")

	var icr_straight := BoatPhysics.instantaneous_centre_of_rotation(2.0, 0.0, 0.001)
	_assert(not bool(icr_straight["defined"]), "ICR is undefined at near-zero yaw rate")

	# +/-85 degrees at the stock can be only +/-25 relative to the water.
	for side in [-1.0, 1.0]:
		var alpha := BoatPhysics.rudder_incidence(1.0, -side * sqrt(3.0), side * deg_to_rad(85.0), 0.0)
		_assert(absf(rad_to_deg(alpha) - side * 25.0) < 1e-5, "Local incidence follows lateral inflow on either tack")

	var boat := BoatPhysics.new()
	var model := ModelData.new()
	var water := EnvState.new()
	water.wind_speed = 0.0
	water.gust_enabled = false
	water.rebuild_waves()
	if not model.load_from_file() or not boat.load_config():
		quit(1)
		return
	boat.init_geometry(model)
	boat.reset_state(0.0, 0.0, 0.0)
	var peak_force := 0.0
	for frame in range(150):   # the arm eases into the stop, so allow 2.5 s
		# Hold all six velocities at zero, including heave and pitch.
		boat.u = 0.0; boat.v = 0.0; boat.vy = 0.0
		boat.p_roll = 0.0; boat.q_pitch = 0.0; boat.r = 0.0
		boat.step({"rudder": 1.0}, water, null, 1.0 / 60.0)
		peak_force = maxf(peak_force, absf(float(boat.telemetry.roer_Fx_N)) + absf(boat.rudder_side_force))
		water.sim_time += 1.0 / 60.0
	_assert(peak_force < 1e-6 and absf(boat.rudder_stock_moment_Nm) < 1e-6, "No rudder load in still water at rest")
	_assert(absf(rad_to_deg(boat.rudder * boat.rudder_max_angle_rad) - 85.0) < 1e-5, "Manual helm reaches 85 degrees")

	# Compare the same free manoeuvre on both tacks. No course controller.
	for side in [1.0, -1.0]:
		var loose := _round_up(model, side, true)
		var trimmed := _round_up(model, side, false)
		_assert(loose.angle < trimmed.angle and loose.angle < 50.0 and loose.peak > 0.0,
			"Centred helm, loose jib: %.1f° vs trimmed %.1f° after 10 s, peak %.1f°/s" % [loose.angle, trimmed.angle, loose.peak])
		_assert(loose.helm < 1e-6 and trimmed.helm < 1e-6, "No steering input on either run")
		_assert(loose.moment_error < 0.05, "Sail yaw matches independent world-vertical sum over panels")

	print("\n%s: %d failure(s)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func _round_up(model: ModelData, side: float, loose: bool) -> Dictionary:
	var env := EnvState.new()
	env.wind_speed = 6.2
	env.gust_enabled = false
	env.wind_from = 0.0
	env.wind_base_from = 0.0
	env.rebuild_waves()
	var b := BoatPhysics.new()
	b.load_config()
	b.init_geometry(model)
	b.reset_state(0.0, 0.0, deg_to_rad(50.0) * side)
	b.u = 2.5
	var peak := 0.0
	var helm := 0.0
	var moment_error := 0.0
	for frame in range(600):
		var basis := b.get_boat_basis()
		b.step({"rudder": 0.0, "sheet": 0.0, "jib_sheet": 1.0 if loose else 0.16,
			"jib_mode": "los" if loose else "normal", "board": 1.0}, env, null, 1.0 / 60.0)
		env.sim_time += 1.0 / 60.0
		peak = maxf(peak, float(b.telemetry.luff_rate_deg_s))
		helm = maxf(helm, absf(b.rudder))
		# Compare only on fresh VLM steps, before cached torques age by a tick.
		if frame % b.vlm_rhs_stride == 0:
			var moment := 0.0
			for k in range(b.vlm.panel_force.size()):
				var arm := basis * (b.vlm.panel_point[k] - b.hydro.cg_local)
				moment += arm.cross(basis * b.vlm.panel_force[k]).y
			moment_error = maxf(moment_error, absf(moment - float(b.telemetry.zeilen_gier_Nm)))
	return {"angle": absf(rad_to_deg(b.get_compass_heading())), "peak": peak, "helm": helm, "moment_error": moment_error}
