extends SceneTree
## Headless test voor fysieke steiger-afstandsmeting (DockClearance) en de drie gecorrigeerde manoeuvres:
##   - M11 (Hogerwal / sliplanding ~50° wind / ~40° steiger, eitje speling, geen botsing)
##   - M12 (Lagerwal: halve wind → indraaien → bij 10° grootzeil → fok bak → 180° fok strijken → roer plat parallel, km/u)
##   - M14 (MOB: afvallen 4-5 lengtes → oploeven → dwarspeiling + overstag + aanspringen → rechte sliplijn aan loef)
## Run: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_manoeuvre_clearance.gd

const DT := 1.0 / 60.0
var _failures := 0
var _impacts11 := 0
var _impacts12 := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _make_jetty_from_dp(dp: Dictionary, p0: Vector2) -> Dictionary:
	var off_arr: Array = dp.get("offset_from_start", [0.0, 0.0])
	var center := p0 + Vector2(float(off_arr[0]), float(off_arr[1]))
	var d_arr: Array = dp.get("dir", [1.0, 0.0])
	var n_arr: Array = dp.get("normal", [0.0, 1.0])
	var d := Vector2(float(d_arr[0]), float(d_arr[1])).normalized()
	var n := Vector2(float(n_arr[0]), float(n_arr[1])).normalized()
	var length := float(dp.get("length", 14.0))
	var jl := float(dp.get("jetty_length", length + 8.0))
	var jc := center - n * (CourseLoader.JETTY_WIDTH * 0.5)
	return {
		"jetty": {"a": jc - d * jl * 0.5, "b": jc + d * jl * 0.5, "r": CourseLoader.JETTY_WIDTH * 0.5},
		"dir": d,
		"normal": n,
		"center": center,
	}


func _vel_world_xz(phys: BoatPhysics) -> Vector2:
	var f3 := phys.get_forward_xz()
	var fn := Vector2(f3.x, f3.z).normalized()
	var port := Vector2(fn.y, -fn.x)
	return fn * phys.u + port * phys.v


func _run() -> void:
	print("=== Fysieke Romp-tot-Steiger Afstandstest (M11 / M12 / M14) ===")

	# ---------------- M11: Hogerwal (Sliplanding) ----------------
	print("\n-- 1. M11 Hogerwal (sliplanding ~50° wind / ~40° steiger, eitje speling) --")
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
	_assert(env.spec_on, "Test gebruikt hetzelfde JONSWAP-golfmodel (spec_on=true) als ManoeuvreLab")
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)

	var def11 := DemoAutopilot.load_manoeuvre("M11")
	var ap11 := DemoAutopilot.new(def11)
	ap11.apply_start_setup(phys, env, lake)
	var p0_11 := Vector2(phys.pos.x, phys.pos.z)
	var j11 := _make_jetty_from_dp(def11["doel_prop"], p0_11)
	var clr11 := DockClearance.new()
	var nan11 := false
	var min_twa11 := 999.0
	var max_twa11 := -999.0
	_impacts11 = 0
	var min_cap11 := INF
	var end_cap11 := INF
	var det11 := ManoeuvreDetector.new()
	var tack_count11 := 0
	phys.obstacles = [j11["jetty"]]
	var cb11 := func(_spd: float, _w: String, _pt: Vector2): _impacts11 += 1
	phys.impact.connect(cb11)
	var t := 0.0
	while t < ap11.total_duration():
		var inp := ap11.compute_input(phys, env, t, DT)
		phys.step(inp, env, lake, DT)
		env.sim_time += DT
		t += DT
		det11.update_from_physics(phys, env, DT, inp)
		for e in det11.pop_events():
			if str(e["type"]) == "overstag":
				tack_count11 += 1
		if is_nan(phys.pos.x) or is_nan(phys.yaw) or phys.pos.y < -2.0:
			nan11 = true
			break
		var f3 := phys.get_forward_xz()
		var f2 := Vector2(f3.x, f3.z).normalized()
		var pos2 := Vector2(phys.pos.x, phys.pos.z)
		clr11.update(pos2, f2, _vel_world_xz(phys), j11["jetty"], j11["normal"], j11["dir"], t)
		var cp11 := BoatPhysics.closest_points_segments(pos2 - f2 * phys.hull_half_len, pos2 + f2 * phys.hull_half_len, j11["jetty"]["a"], j11["jetty"]["b"])
		end_cap11 = (cp11[0] - cp11[1]).length() - (float(j11["jetty"]["r"]) + phys.hull_half_beam)
		min_cap11 = minf(min_cap11, end_cap11)
		var twa := absf(rad_to_deg(wrapf(env.wind_from - phys.get_compass_heading(), -PI, PI)))
		min_twa11 = minf(min_twa11, twa)
		max_twa11 = maxf(max_twa11, twa)
	phys.impact.disconnect(cb11)

	var s11 := clr11.summary()
	var along_err11 := absf((clr11.last_closest_hull_pt - j11["center"]).dot(j11["dir"]))
	var start_along11 := absf((p0_11 - j11["center"]).dot(j11["dir"]))
	print("    M11: %s | tack=%d start_uit_midden=%.2f m mikpunt=%.2f m | capsule min=%.3f m eind=%.3f m impacts=%d | TWA %.1f°..%.1f° | hoek met steiger %.1f°" % [
		clr11.format_status(), tack_count11, start_along11, along_err11, min_cap11, end_cap11, _impacts11, min_twa11, max_twa11, float(s11["angle_to_dock_deg"])
	])
	_assert(not nan11, "M11 draait zonder NaN of zinken")
	_assert(tack_count11 >= 1, "M11 maakt een overstag (%d×)" % tack_count11)
	_assert(start_along11 <= 0.50, "M11 start recht onder het mikpunt (%.2f m <= 0.50 m)" % start_along11)
	_assert(along_err11 <= 1.50, "M11 komt aan binnen WSA 4-mikpunt (±1.5 m: %.2f m)" % along_err11)
	_assert(_impacts11 == 0, "M11 heeft op geen enkel moment een aanraking/botsing met de steiger (%d impacts)" % _impacts11)
	_assert(float(s11["min_clearance_m"]) >= 0.04 and float(s11["clearance_m"]) <= 0.08, "M11 punt stopt op exact ~5 cm voor de echte steiger (min %.3f m, eind %.3f m)" % [float(s11["min_clearance_m"]), float(s11["clearance_m"])])
	_assert(float(s11["speed_ms"]) <= 0.20, "M11 komt vrijwel stil vóór de steiger (%.2f m/s / %.2f km/u)" % [float(s11["speed_ms"]), float(s11["speed_kmh"])])
	_assert(float(s11["normal_speed_ms"]) <= 0.05, "M11 naderingssnelheid loodrecht op steiger is vrijwel nul (%.2f m/s)" % float(s11["normal_speed_ms"]))

	# ---------------- M12: Lagerwal ----------------
	print("\n-- 2. M12 Lagerwal (volgorde strijken + roer plat parallel + km/u) --")
	var def12 := DemoAutopilot.load_manoeuvre("M12")
	var ap12 := DemoAutopilot.new(def12)
	ap12.apply_start_setup(phys, env, lake)
	var p0_12 := Vector2(phys.pos.x, phys.pos.z)
	var j12 := _make_jetty_from_dp(def12["doel_prop"], p0_12)
	var clr12 := DockClearance.new()
	var nan12 := false
	var main_drop_twa := -1.0
	var jib_drop_twa := -1.0
	var prev_mh := 1.0
	var prev_jh := 1.0
	var mh_start_t := -1.0
	var mh_end_t := -1.0
	var mr_start_t := -1.0
	var mr_end_t := -1.0
	var jr_start_t := -1.0
	var jr_end_t := -1.0
	var bak_start_t := -1.0
	var sheet_tight_ok := true
	var jib_loose_ok := true
	var end_twa12 := 0.0
	var start_dn12 := 0.0
	_impacts12 = 0
	phys.obstacles = [j12["jetty"]]
	var cb12 := func(_spd: float, _w: String, _pt: Vector2): _impacts12 += 1
	phys.impact.connect(cb12)
	t = 0.0
	while t < ap12.total_duration():
		var inp := ap12.compute_input(phys, env, t, DT)
		phys.step(inp, env, lake, DT)
		env.sim_time += DT
		t += DT
		if is_nan(phys.pos.x) or is_nan(phys.yaw) or phys.pos.y < -2.0:
			nan12 = true
			break
		var f3 := phys.get_forward_xz()
		var f2 := Vector2(f3.x, f3.z).normalized()
		clr12.update(Vector2(phys.pos.x, phys.pos.z), f2, _vel_world_xz(phys), j12["jetty"], j12["normal"], j12["dir"], t)
		var signed_twa := rad_to_deg(wrapf(env.wind_from - phys.get_compass_heading(), -PI, PI))
		var twa := absf(signed_twa)
		end_twa12 = signed_twa
		if t < 0.05:
			start_dn12 = (Vector2(phys.pos.x, phys.pos.z) - j12["center"]).dot(j12["normal"])
		if prev_mh >= 0.99 and phys.main_hoist < 0.99 and main_drop_twa < 0.0:
			main_drop_twa = twa
			mh_start_t = t
		if mh_start_t >= 0.0 and mh_end_t < 0.0 and phys.main_hoist <= 0.01:
			mh_end_t = t
		if prev_jh >= 0.99 and phys.jib_hoist < 0.99 and jib_drop_twa < 0.0:
			jib_drop_twa = twa
		if str(inp.get("jib_mode", "normal")) == "bak" and bak_start_t < 0.0:
			bak_start_t = t
		if mh_start_t >= 0.0 and float(inp.get("sheet", 1.0)) > 0.01:
			sheet_tight_ok = false
		if mh_start_t >= 0.0 and bak_start_t < 0.0 and float(inp.get("jib_sheet", 0.0)) < 0.99:
			jib_loose_ok = false
		var mr := float(inp.get("main_roll", 0.0))
		if mr > 0.01 and mr_start_t < 0.0:
			mr_start_t = t
		if mr >= 0.99 and mr_end_t < 0.0:
			mr_end_t = t
		var jr := float(inp.get("jib_roll", 0.0))
		if jr > 0.01 and jr_start_t < 0.0:
			jr_start_t = t
		if jr >= 0.99 and jr_end_t < 0.0:
			jr_end_t = t
		prev_mh = phys.main_hoist
		prev_jh = phys.jib_hoist

	phys.impact.disconnect(cb12)
	var s12 := clr12.summary()
	print("    M12: %s | impacts=%d | eind-TWA %+.1f° | parallel %.1f° | start-afstand %.1f m | strike %.1fs roll %.1fs bak@%.1f jibroll %.1fs" % [
		clr12.format_status(), _impacts12, end_twa12, float(s12["angle_to_dock_deg"]), start_dn12,
		mh_end_t - mh_start_t, mr_end_t - mr_start_t, bak_start_t, jr_end_t - jr_start_t
	])
	_assert(not nan12, "M12 draait zonder NaN of zinken")
	_assert(_impacts12 == 0, "M12 heeft op geen enkel moment een aanraking/botsing met de steiger (%d impacts)" % _impacts12)
	_assert(start_dn12 >= 15.0, "M12 start ruim van de lagerwal (%.1f m >= 15.0 m)" % start_dn12)
	_assert(main_drop_twa >= 0.0 and main_drop_twa <= 30.0, "M12 laat grootzeil pas zakken scherp aan de wind (~10°; gemeten %.1f°)" % main_drop_twa)
	_assert(sheet_tight_ok, "M12 zet grootschoot strak vast (0.0) bij strijken grootzeil")
	_assert(jib_loose_ok, "M12 laat fok helemaal los klapperen (0% aangetrokken / jib_sheet=1.0) tijdens strijken & oprollen")
	_assert(mh_end_t - mh_start_t >= 7.5 and mh_end_t - mh_start_t <= 8.5, "M12 grootzeil strijken duurt ~8 s (%.1f s)" % (mh_end_t - mh_start_t))
	_assert(mr_end_t - mr_start_t >= 4.5 and bak_start_t >= mr_end_t - 0.1, "M12 rolt grootzeil ~5 s op (%.1f s) vóór fok bak (%.1f s)" % [mr_end_t - mr_start_t, bak_start_t])
	_assert(jib_drop_twa >= 145.0, "M12 laat fok pas zakken voor de wind (gemeten %.1f°)" % jib_drop_twa)
	_assert(jr_end_t - jr_start_t >= 2.8, "M12 rolt fok ~3 s op na het zakken (%.1f s)" % (jr_end_t - jr_start_t))
	_assert(float(s12["min_clearance_m"]) >= DockClearance.EGG_MIN_M, "M12 raakt de steiger niet (min speling %.2f m)" % float(s12["min_clearance_m"]))
	_assert(bool(s12["egg_fit"]), "M12 eindigt met precies een eitje ertussen (eind %.2f m <= %.2f m)" % [float(s12["clearance_m"]), DockClearance.EGG_MAX_M])
	_assert(end_twa12 >= 80.0 and end_twa12 <= 100.0, "M12 eindigt met de punt in dezelfde richting als de start (+90°; gemeten %+.1f°)" % end_twa12)
	_assert(float(s12["angle_to_dock_deg"]) <= 5.0, "M12 ligt precies parallel aan de steiger (afwijking %.1f° <= 5°)" % float(s12["angle_to_dock_deg"]))
	_assert(float(s12["speed_ms"]) < 0.30 and float(s12["normal_speed_ms"]) < 0.30, "M12 komt zacht tegen de steiger aan (< 0.30 m/s: %.2f m/s, loodrecht %.2f m/s)" % [float(s12["speed_ms"]), float(s12["normal_speed_ms"])])

	# ---------------- M14: Man over boord ----------------
	print("\n-- 3. M14 Man over boord (lus + dwarspeiling + overstag + sliplijn) --")
	var def14 := DemoAutopilot.load_manoeuvre("M14")
	var ap14 := DemoAutopilot.new(def14)
	phys.obstacles = []
	ap14.apply_start_setup(phys, env, lake)
	var det14 := ManoeuvreDetector.new()
	var p0_14 := Vector2(phys.pos.x, phys.pos.z)
	var ev_types14: Array[String] = []
	var nan14 := false
	var best_d14 := INF
	var best_t14 := 0.0
	var best_spd14 := 0.0
	var best_stbd14 := 0.0
	var best_twa14 := 0.0
	t = 0.0
	while t < ap14.total_duration():
		var inp := ap14.compute_input(phys, env, t, DT)
		phys.step(inp, env, lake, DT)
		env.sim_time += DT
		t += DT
		det14.update_from_physics(phys, env, DT, inp)
		for e in det14.pop_events():
			ev_types14.append(str(e["type"]))
		if is_nan(phys.pos.x) or is_nan(phys.yaw) or phys.pos.y < -2.0:
			nan14 = true
			break
		var rel := Vector2(phys.pos.x, phys.pos.z) - p0_14
		if t > 45.0 and rel.length() < best_d14:
			best_d14 = rel.length()
			best_t14 = t
			best_spd14 = _vel_world_xz(phys).length()
			var f3 := phys.get_forward_xz()
			var f2 := Vector2(f3.x, f3.z).normalized()
			var cas_local := -rel
			best_stbd14 = cas_local.dot(Vector2(-f2.y, f2.x))
			best_twa14 = rad_to_deg(wrapf(env.wind_from - phys.get_compass_heading(), -PI, PI))

	var windward_ok := (best_twa14 < 0.0 and best_stbd14 < 0.0) or (best_twa14 > 0.0 and best_stbd14 > 0.0)
	print("    M14: events=%s | best_t=%.1f d=%.2f m spd=%.2f m/s (%.2f km/u) TWA=%+.1f° cas_stbd=%.2f m" % [
		str(ev_types14), best_t14, best_d14, best_spd14, best_spd14 * 3.6, best_twa14, best_stbd14
	])
	_assert(not nan14, "M14 draait zonder NaN of zinken")
	_assert(ev_types14.count("overstag") >= 1, "M14 herkent overstag na dwarspeiling (%s)" % str(ev_types14))
	_assert(ev_types14.count("gijp") + ev_types14.count("klapgijp") == 0, "M14 maakt geen gijp bij afvallen naar voor de wind")
	_assert(best_d14 <= 2.8, "M14 keert terug naast de drenkeling op (0,0) (%.2f m <= 2.8 m)" % best_d14)
	_assert(best_spd14 <= 0.75, "M14 komt rustig remmend aan op de sliplijn (%.2f m/s)" % best_spd14)
	_assert(windward_ok, "M14 pakt drenkeling aan loefzijde op (TWA %+.1f°, cas_stbd %.2f m)" % [best_twa14, best_stbd14])

	print("\n=== Resultaat: %s (%d fouten) ===" % ["ALL PASS" if _failures == 0 else "FAIL", _failures])
	quit(1 if _failures > 0 else 0)
