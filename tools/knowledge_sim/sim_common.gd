class_name KnowledgeSimCommon
extends RefCounted
## Gedeelde 6-DOF simulatie-hulpfuncties voor de Zeilkennisbank (tools/knowledge_sim).
## Gebruikt dezelfde BoatPhysics + JONSWAP-golven (plas.json) als ManoeuvreLab.

const DT := 1.0 / 60.0


static func create_world() -> Dictionary:
	var env := EnvState.new()
	var lake := LakeData.new()
	lake.load_from_file("res://data/plas.json")
	env.amp_scale_cb = Callable(lake, "amp_scale")
	env.shelter_cb = Callable(lake, "shelter_at")
	env.fetch_cb = Callable(lake, "fetch_at")
	env.golf_map_cb = Callable(lake, "update_golfgroei")
	env.golf_at_cb = Callable(lake, "golf_at")
	lake.rebuild_fetch(env.wind_base_from)
	env.rebuild_waves()

	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	return {"env": env, "lake": lake, "model": model, "phys": phys, "wave_ws": env.wind_speed, "wave_wf": env.wind_base_from}


static func sort_jobs_by_ws(jobs: Array) -> Array:
	var copy := jobs.duplicate()
	copy.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("wind_speed", 5.0)) < float(b.get("wind_speed", 5.0))
	)
	return copy


static func setup_boat(
	world: Dictionary,
	wind_speed: float,
	wind_from_deg: float,
	twa_deg: float,
	boat_speed: float,
	sheet: float,
	jib_sheet: float,
	pos_offset: Vector2 = Vector2.ZERO,
	gust_enabled: bool = false,
	sim_t0: float = 0.0
) -> void:
	var env: EnvState = world["env"]
	var lake: LakeData = world["lake"]
	var phys: BoatPhysics = world["phys"]

	var wf := deg_to_rad(wind_from_deg)
	var need_waves := absf(float(world.get("wave_ws", -1.0)) - wind_speed) > 0.05 or absf(float(world.get("wave_wf", -99.0)) - wf) > 0.01 or not env.spec_on
	env.wind_speed = wind_speed
	env.wind_base_from = wf
	env.wind_from = wf
	env.gust_enabled = gust_enabled
	env.sim_time = sim_t0
	if need_waves:
		lake.rebuild_fetch(wf)
		env.rebuild_waves()
		world["wave_ws"] = wind_speed
		world["wave_wf"] = wf

	var bx := lake.oefen_punt.x + pos_offset.x
	var bz := lake.oefen_punt.y + pos_offset.y
	phys.obstacles = []
	phys.crew_trim_x = 0.0
	phys.crew_hike_z = 0.0
	phys.zeilkant_main = 1 if twa_deg >= 0.0 else -1
	phys.zeilkant_jib = 1 if twa_deg >= 0.0 else -1
	var heading := fposmod(wf - deg_to_rad(twa_deg), TAU)
	phys.reset_state(bx, bz, heading)
	phys.u = boat_speed
	phys.sheet = sheet
	phys.jib_sheet = jib_sheet


## Smooth gust envelope in [0, 1] for deterministic targeted wind gusts.
static func gust_envelope(t: float, t0: float, dur: float) -> float:
	if dur <= 0.0 or t < t0 or t > t0 + dur:
		return 0.0
	var x := (t - t0) / dur
	# Smooth ramp up (25%), plateau (50%), ramp down (25%)
	if x < 0.25:
		var s := x / 0.25
		return s * s * (3.0 - 2.0 * s)
	elif x > 0.75:
		var s := (1.0 - x) / 0.25
		return s * s * (3.0 - 2.0 * s)
	return 1.0


static func apply_targeted_gust(
	env: EnvState,
	base_ws: float,
	base_wf_rad: float,
	t: float,
	gust_t0: float,
	gust_dur: float,
	gust_amp: float,
	gust_shift_deg: float
) -> float:
	var g := gust_envelope(t, gust_t0, gust_dur)
	env.wind_speed = base_ws * (1.0 + gust_amp * g)
	env.wind_from = base_wf_rad + deg_to_rad(gust_shift_deg * g)
	return g


static func signed_twa_deg(phys: BoatPhysics, env: EnvState) -> float:
	return rad_to_deg(wrapf(env.wind_from - phys.get_compass_heading(), -PI, PI))


static func vel_world_xz(phys: BoatPhysics) -> Vector2:
	var f3 := phys.get_forward_xz()
	var fn := Vector2(f3.x, f3.z)
	if fn.length_squared() < 1e-8:
		fn = Vector2.RIGHT
	else:
		fn = fn.normalized()
	var port := Vector2(fn.y, -fn.x)
	return fn * phys.u + port * phys.v


static func upwind_vec(wind_from_rad: float) -> Vector2:
	# Wind blows towards (-sin(wf), cos(wf)); upwind is opposite: (sin(wf), -cos(wf))
	return Vector2(sin(wind_from_rad), -cos(wind_from_rad))


static func leeway_deg(phys: BoatPhysics) -> float:
	if absf(phys.u) < 0.08 and absf(phys.v) < 0.02:
		return 0.0
	return absf(rad_to_deg(atan2(phys.v, maxf(0.12, absf(phys.u)))))


static func cb_sep_max(phys: BoatPhysics) -> float:
	var m := 0.0
	for s in phys._zwaard_sep:
		m = maxf(m, float(s))
	return m


static func is_bad_state(phys: BoatPhysics) -> bool:
	return is_nan(phys.pos.x) or is_nan(phys.pos.z) or is_nan(phys.yaw) or is_nan(phys.u) or phys.pos.y < -2.0


static func parse_cli_args() -> Dictionary:
	var out := {"worker": 0, "total": 1, "out": "", "mc": 120, "mode": "all"}
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var a := str(args[i])
		if a == "--worker" and i + 1 < args.size():
			out["worker"] = int(args[i + 1]); i += 2
		elif a == "--total" and i + 1 < args.size():
			out["total"] = maxi(1, int(args[i + 1])); i += 2
		elif a == "--out" and i + 1 < args.size():
			out["out"] = str(args[i + 1]); i += 2
		elif a == "--mc" and i + 1 < args.size():
			out["mc"] = int(args[i + 1]); i += 2
		elif a == "--mode" and i + 1 < args.size():
			out["mode"] = str(args[i + 1]); i += 2
		else:
			i += 1
	return out


static func write_jsonl(path: String, rows: Array) -> void:
	if path == "":
		for r in rows:
			print(JSON.stringify(r))
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Cannot open output file: " + path)
		return
	for r in rows:
		f.store_line(JSON.stringify(r))
	f.close()
