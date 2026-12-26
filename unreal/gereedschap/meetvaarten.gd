extends SceneTree
## Vaart de meetvaarten uit unreal/zeilkern/test/vaarten.json met de echte berekening van het Godot-spel en bewaart
## wat eruit komt. unreal/zeilkern/test/vergelijk.cpp vaart daarna precies hetzelfde in C++.
##   godot --headless --path . --script res://unreal/gereedschap/meetvaarten.gd -- uit=<map>

const VAN := deg_to_rad(225.0)


## Rechte oever bij x = -wal, met een bodem die er langzaam naartoe oploopt.
class Wal extends LakeData:
	var wal := 0.0
	func land_sdf(x: float, _z: float) -> float:
		return -x - wal
	func land_grad(_x: float, _z: float) -> Vector2:
		return Vector2(-1.0, 0.0)
	func heeft_diepte() -> bool:
		return true
	func bodem_op(_x: float, _z: float, s: float) -> float:
		return maxf(-2.6, s * 0.25)


func _initialize() -> void:
	var uit := "user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("uit="):
			uit = a.trim_prefix("uit=") + "/"
	var vaarten: Array = JSON.parse_string(FileAccess.get_file_as_string("res://unreal/zeilkern/test/vaarten.json"))
	var model := ModelData.new()
	model.load_from_file()
	var alleen := -1      # nr=6 vaart er maar een
	for a in OS.get_cmdline_user_args():
		if a.begins_with("nr="):
			alleen = int(a.trim_prefix("nr="))
	for i in vaarten.size():
		if alleen < 0 or alleen == i:
			_vaar(vaarten[i], model, uit + "vaart_%d.f64" % i)
	quit()


func _vaar(w: Dictionary, model: ModelData, bestand: String) -> void:
	var env := EnvState.new()
	env.wind_from = VAN
	env.wind_base_from = VAN
	env.wind_speed = w["wind"]
	env.gust_enabled = w["vlagen"]
	if w.has("golf"):
		var g := Vector2(w["golf"][0], w["golf"][1])
		env.golf_map_cb = func(_u: float, _v: float) -> Vector2: return Vector2(g.y * 0.8, g.y * 1.1)
		env.golf_at_cb = func(x: float, _z: float) -> Vector2: return Vector2(g.x * (1.0 + 0.2 * sin(x * 0.05)), g.y)
	env.rebuild_waves()
	var b := BoatPhysics.new()
	b.load_config()
	b.init_geometry(model)
	var lake: LakeData = null
	if w.has("wal"):
		lake = Wal.new()
		lake.wal = w["wal"]
	if w.has("steiger"):
		var s: Array = w["steiger"]
		b.obstacles = [{"a": Vector2(s[0][0], s[0][1]), "b": Vector2(s[1][0], s[1][1]), "r": float(s[2])}]
		var p: Array = w["paal"]
		b.static_obstacles = [{"a": Vector2(p[0][0], p[0][1]), "b": Vector2(p[0][0], p[0][1]), "r": float(p[1])}]
	var inp: Dictionary = w["begin"].duplicate()
	var koers: float = w["koers"]
	var roer: Variant = null
	b.crew_count = int(inp.get("crew_count", 2))
	b.reset_state(0.0, 0.0, VAN + deg_to_rad(koers))
	var dt := 1.0 / 60.0
	var som := 0.0
	var rij := PackedFloat64Array()
	var volgende := 0
	var t0 := Time.get_ticks_usec()
	for i in int(w["secs"]) * 60:
		while volgende < w["acties"].size() and i >= int(w["acties"][volgende][0]) * 60:
			for k: String in w["acties"][volgende][1]:
				var x: Variant = w["acties"][volgende][1][k]
				if k == "koers":
					koers = x
				elif k == "roer":
					roer = x
				else:
					inp[k] = x
			volgende += 1
		var fout := VAN + deg_to_rad(koers) - b.get_compass_heading()
		fout = atan2(sin(fout), cos(fout))
		som = clampf(som + fout * dt, -0.6, 0.6)
		inp["rudder"] = float(roer) if roer != null else b.pilot_helm(fout * 2.6 + som * 1.1 + b.r * 1.4)
		var r := b.step(inp, env, lake, dt)
		env.sim_time += dt
		rij.append_array([b.pos.x, b.pos.y, b.pos.z, b.yaw, b.pitch, b.phi, b.u, b.v, b.r, b.p_roll, b.vy, b.q_pitch,
			b.rudder, b.boom, b.jib, b.board, b.main_f, b.jib_f, b.main_cloth.main_sheet_tension_N, b.jib_cloth.jib_sheet_tension_N,
			b.hydro.water_in_boat_kg, b.hydro.submerged_volume, b.contact_force, b.rif, float(r["apparent"]), float(r["gust"])])
	print("%-50s %6.0f us per stap in Godot, laatste snelheid %.3f m/s" % [w["naam"], float(Time.get_ticks_usec() - t0) / (int(w["secs"]) * 60), b.u])
	var f := FileAccess.open(bestand, FileAccess.WRITE)
	f.store_buffer(rij.to_byte_array())
