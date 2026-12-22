extends SceneTree
## Fossati 5.7 and 7.2. Fixed heading and speed, free leeway, no orbital waves.
## Positive Nm = weather helm on either tack. Mean over seconds 3 to 6.
## Run with godot --headless --script tests/test_weather_helm.gd

var failures := 0

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func sample(angle: float, heel: float, main: float = 0.16, jib: float = 0.16,
		hoist_main: float = 1.0, hoist_jib: float = 1.0, gust: bool = false) -> Vector3:
	var env := EnvState.new()
	env.wind_from = deg_to_rad(225.0)
	env.wind_base_from = env.wind_from
	env.wind_speed = 6.0
	env.gust_enabled = false
	env.rebuild_waves()
	env._w_count = 0
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var boat := BoatPhysics.new()
	boat.load_config("res://data/vlet_physics.json")
	boat.init_geometry(model)
	var heading := deg_to_rad(225.0 + angle)
	boat.reset_state(0, 0, heading)
	boat.main_hoist = hoist_main
	boat.jib_hoist = hoist_jib
	var tack := signf(angle)
	var controls := {
		"main_hoist": hoist_main, "jib_hoist": hoist_jib,
		"sheet": main, "jib_sheet": jib, "board": 1.0,
		"rudder": 0.0, "auto_hike": false, "jib_mode": "normal"
	}
	var mean := Vector3.ZERO
	for k in 360:
		env.sim_time = k / 60.0
		if gust and k >= 120:
			env.wind_speed = 8.0
		boat.u = 2.0
		boat.r = 0.0
		boat.yaw = PI * 0.5 - heading
		boat.p_roll = 0.0
		boat.phi = deg_to_rad(heel * tack)
		boat.step(controls, env, null, 1.0 / 60.0)
		if k >= 180:
			mean += Vector3(tack * boat.telemetry.sum_moment_yaw_Nm,
					boat.vlm.main_luff_front, boat.vlm.jib_luff_avg) / 180.0
	print("TWA ", angle, " heel ", heel, " sheets ", main, " ", jib, " (Nm, front, jib) ", mean)
	return mean

func _initialize() -> void:
	var normal := sample(55, 10)
	for angle in [55, -55, 45, 90, 130]:
		var trim: Vector2 = {55: Vector2(0.16, 0.16), 45: Vector2(0.1, 0.12),
			90: Vector2(0.58, 0.54), 130: Vector2(0.85, 0.8)}[absi(angle)]
		var flat := sample(angle, 0, trim.x, trim.y)
		var mid := normal if angle == 55 else sample(angle, 10, trim.x, trim.y)
		var high := sample(angle, 20, trim.x, trim.y)
		# Hard-chine hull (knikspant): heeled, the immersed profile grows (x1.7 at 25 deg), so leeway
		# and the Munk and rudder moments drop. Close-hauled (45 deg) that balances the outboard sail
		# drive: weather helm stays ~flat (26 -> 24 Nm, i.e. ~0.2 deg rudder). Allow 3 Nm per step.
		check(flat.x > 0 and mid.x > flat.x - 3.0 and high.x > mid.x - 3.0, "heel trend %d" % angle)
		if angle == -55:
			check(absf(mid.x - normal.x) < 8, "tack symmetry")
	check(sample(55, -10).x < normal.x, "windward heel")
	var eased := sample(55, 10, 0.34)
	check(eased.x < normal.x and eased.y > normal.y, "ease main")
	var loose_jib := sample(55, 10, 0.16, 0.40)
	check(loose_jib.x > normal.x and loose_jib.z > normal.z, "ease jib")
	check(sample(55, 10, 0.05).x > normal.x, "sheet in main")
	check(sample(55, 10, 0.16, 0.16, 1, 0).x > normal.x, "main alone")
	check(sample(55, 10, 0.16, 0.16, 0, 1).x < 0, "jib alone")
	check(sample(55, 10, 0.16, 0.16, 1, 1, true).x > normal.x, "gust")
	check(sample(36, 10, 0.28, 0.02).y > normal.y, "pinched main luffs")
	quit(1 if failures else 0)
