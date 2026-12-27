extends SceneTree
## Meet de lichte bootberekening van de computerboten in Godot, om er de C++ (zeilkern/boten) naast te leggen.
##   godot --headless --path . --script res://unreal/gereedschap/meetboten.gd -- uit=/tmp/zeilkern


func _init() -> void:
	var uit := "/tmp/zeilkern"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("uit="):
			uit = a.trim_prefix("uit=")
	var lake := LakeData.new()
	lake.load_from_file("res://data/plas.json")
	var rijen := []
	for proef in 4:
		var env := EnvState.new()
		env.wind_base_from = 0.7
		env.wind_from = 0.7
		env.wind_speed = [4.5, 10.5, 6.2, 4.5][proef]
		env.gust_enabled = proef == 2
		env.reset_rng(3)
		env.amp_scale_cb = Callable(lake, "amp_scale")
		env.shelter_cb = Callable(lake, "shelter_at")
		env.fetch_cb = Callable(lake, "fetch_at")
		lake.rebuild_fetch(env.wind_base_from)
		env.rebuild_waves()
		var b := BoatPhysics4.new()
		b.reset_state(-250.0, 0.0, 0.7 + [1.0, -2.6, 2.0, 1.2][proef])
		if proef == 3:      # tegen de oever
			b.reset_state(-515.0, 0.0, -PI * 0.5)
		b.solver.dt_fixed = 1.0 / 30.0
		if proef == 2:      # een ander vlak bovenwinds
			b.fleet = [{"x": -240.0, "z": -10.0, "yaw": 1.0}, {"x": -262.0, "z": 3.0, "yaw": -0.5}]
		for i in 1801:
			var t := i / 60.0
			var inp := {"rudder": 0.5 * sin(t * 0.35), "sheet": 0.3 + 0.25 * sin(t * 0.2), "jib_sheet": 0.35, "jib_mode": "bak" if t > 18.0 and t < 21.0 else "normal", "board": 1.0 if t < 25.0 else 0.4}
			b.step(inp, env, lake, 1.0 / 60.0)
			env.sim_time += 1.0 / 60.0
			if i % 60 == 0:
				var s := b.solver
				rijen.append([proef, b.pos.x, b.pos.z, s.psi, s.phi, s.u, s.v, s.r, s.sail.delta_main, s.sail.delta_jib, b.pos.y, b.pitch, b.last.get("apparent_speed", 0.0), b.last.get("main_f", 0.0)])
	var f := FileAccess.open(uit + "/boten_godot.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rijen, "", true, true))
	f.close()
	quit()
