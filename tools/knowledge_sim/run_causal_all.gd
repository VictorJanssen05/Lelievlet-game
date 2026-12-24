extends SceneTree
## Uitgebreide causale 6-DOF simulaties voor Hogerwal (M11), Lagerwal (M12) en MOB (M14).
## Doel: per foutketen (multi-fault) exact meten hoeveel elke ENKELE reparatie (ablatie /
## counterfactual) oplevert, zodat RootCauseAnalyzer de oorzaken exact op echte 6-DOF
## verbeterwinst kan sorteren.

const Sim := preload("res://tools/knowledge_sim/sim_common.gd")
const DT := Sim.DT

var _imp := 0
var _imp_spd := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _make_hw_jetty(dock_center: Vector2, wf_rad: float) -> Dictionary:
	var wv := Vector2(-sin(wf_rad), cos(wf_rad))
	var d := Vector2(-wv.y, wv.x).normalized()
	var n := wv.normalized()
	var jc := dock_center - n * (CourseLoader.JETTY_WIDTH * 0.5)
	return {"jetty": {"a": jc - d * 14.0, "b": jc + d * 14.0, "r": CourseLoader.JETTY_WIDTH * 0.5}, "dir": d, "normal": n, "center": dock_center}


func _make_lw_jetty(dock_center: Vector2, wf_rad: float) -> Dictionary:
	var wv := Vector2(-sin(wf_rad), cos(wf_rad))
	var d := Vector2(-wv.y, wv.x).normalized()
	var n := -wv.normalized()
	var jc := dock_center - n * (CourseLoader.JETTY_WIDTH * 0.5)
	return {"jetty": {"a": jc - d * 18.0, "b": jc + d * 18.0, "r": CourseLoader.JETTY_WIDTH * 0.5}, "dir": d, "normal": n, "center": dock_center}


func _build_jobs() -> Array:
	return [
		# ==================== HOGERWAL ABLATIE & MULTI-WIND ====================
		# Multi-fault A: opname1-keten (geen overstag + halve wind -95° + schoten 50%) op 3 windsterktes
		{"id": "hw_30_ref",            "kind": "hw", "ws": 3.0, "tack": true,  "approach_twa": -50.0, "kill": true,  "board": 1.0, "trim_x": 0.0,  "hike": 0.35},
		{"id": "hw_30_op1_chain",      "kind": "hw", "ws": 3.0, "tack": false, "approach_twa": -95.0, "kill": false, "board": 1.0, "trim_x": 0.0,  "hike": 0.25},
		{"id": "hw_30_op1_fix_sheets", "kind": "hw", "ws": 3.0, "tack": false, "approach_twa": -95.0, "kill": true,  "board": 1.0, "trim_x": 0.0,  "hike": 0.25},
		{"id": "hw_75_ref",            "kind": "hw", "ws": 7.5, "tack": true,  "approach_twa": -50.0, "kill": true,  "board": 1.0, "trim_x": -0.15,"hike": 0.35},
		{"id": "hw_75_op1_chain",      "kind": "hw", "ws": 7.5, "tack": false, "approach_twa": -95.0, "kill": false, "board": 1.0, "trim_x": 0.0,  "hike": 0.25},
		{"id": "hw_75_ram_tight",      "kind": "hw", "ws": 7.5, "tack": true,  "approach_twa": -50.0, "kill": false, "board": 1.0, "trim_x": 0.0,  "hike": 0.35},
		{"id": "hw_75_bow_heavy",      "kind": "hw", "ws": 7.5, "tack": true,  "approach_twa": -50.0, "kill": true,  "board": 1.0, "trim_x": 0.70, "hike": 0.35},
		{"id": "hw_75_lij_heel",       "kind": "hw", "ws": 7.5, "tack": true,  "approach_twa": -50.0, "kill": true,  "board": 1.0, "trim_x": 0.0,  "hike": -0.85},
		# Multi-fault B: 7 km/u crash (halve wind -82° + strakke zeilen) -> fix alleen koers vs alleen killen
		{"id": "hw_50_ram_chain",      "kind": "hw", "ws": 5.0, "tack": true,  "approach_twa": -82.0, "kill": false, "board": 1.0, "trim_x": 0.0,  "hike": 0.25},
		{"id": "hw_50_ram_fix_course", "kind": "hw", "ws": 5.0, "tack": true,  "approach_twa": -50.0, "kill": false, "board": 1.0, "trim_x": 0.0,  "hike": 0.25},
		{"id": "hw_50_ram_fix_sheets", "kind": "hw", "ws": 5.0, "tack": true,  "approach_twa": -82.0, "kill": true,  "board": 1.0, "trim_x": 0.0,  "hike": 0.25},

		# ==================== LAGERWAL ABLATIE & MULTI-WIND ====================
		# Multi-fault chain: main_up + jib_up + turn_3m + half_rud (catastrofale lagerwal-crash!)
		{"id": "lw_50_ref",            "kind": "lw", "ws": 5.0, "main_up": false, "jib_up": false, "turn_d": 8.0, "turn_r": 1.00, "bak_rel": 112.0, "luff_sh": 0.22},
		{"id": "lw_50_all_bad",        "kind": "lw", "ws": 5.0, "main_up": true,  "jib_up": true,  "turn_d": 3.0, "turn_r": 0.45, "bak_rel": 175.0, "luff_sh": 0.90},
		{"id": "lw_50_fix_main_only",  "kind": "lw", "ws": 5.0, "main_up": false, "jib_up": true,  "turn_d": 3.0, "turn_r": 0.45, "bak_rel": 175.0, "luff_sh": 0.90},
		{"id": "lw_50_fix_jib_only",   "kind": "lw", "ws": 5.0, "main_up": true,  "jib_up": false, "turn_d": 3.0, "turn_r": 0.45, "bak_rel": 175.0, "luff_sh": 0.90},
		{"id": "lw_50_fix_turn_only",  "kind": "lw", "ws": 5.0, "main_up": true,  "jib_up": true,  "turn_d": 8.0, "turn_r": 1.00, "bak_rel": 175.0, "luff_sh": 0.90},
		{"id": "lw_50_bak_overshoot",  "kind": "lw", "ws": 5.0, "main_up": false, "jib_up": false, "turn_d": 8.0, "turn_r": 1.00, "bak_rel": 175.0, "luff_sh": 0.90},
		{"id": "lw_75_ref",            "kind": "lw", "ws": 7.5, "main_up": false, "jib_up": false, "turn_d": 8.5, "turn_r": 1.00, "bak_rel": 110.0, "luff_sh": 0.22},
		{"id": "lw_75_all_bad",        "kind": "lw", "ws": 7.5, "main_up": true,  "jib_up": true,  "turn_d": 3.0, "turn_r": 0.45, "bak_rel": 175.0, "luff_sh": 0.90},
		{"id": "lw_75_half_rud",       "kind": "lw", "ws": 7.5, "main_up": false, "jib_up": false, "turn_d": 8.5, "turn_r": 0.45, "bak_rel": 110.0, "luff_sh": 0.22},
		{"id": "lw_75_early_12m",      "kind": "lw", "ws": 7.5, "main_up": false, "jib_up": false, "turn_d": 12.5,"turn_r": 1.00, "bak_rel": 110.0, "luff_sh": 0.22},
		{"id": "lw_75_jib_up",         "kind": "lw", "ws": 7.5, "main_up": false, "jib_up": true,  "turn_d": 8.5, "turn_r": 1.00, "bak_rel": 110.0, "luff_sh": 0.22},
		{"id": "lw_75_main_up",        "kind": "lw", "ws": 7.5, "main_up": true,  "jib_up": false, "turn_d": 8.5, "turn_r": 1.00, "bak_rel": 110.0, "luff_sh": 0.22},

		# ==================== MOB ABLATIE & MULTI-WIND ====================
		# Multi-fault chain: 6L te lang + brake 6m (te laat!) + lij fase 1 + voorin trim op sliplijn
		{"id": "mob_50_ref",           "kind": "mob", "ws": 5.0, "rl": 3.5, "brk": 13.0, "p1_hk": 0.90, "slip_tx": 0.0,  "slip_hk": 0.45, "aim_side": 1.0,  "board": 1.0, "tack_bad": false},
		{"id": "mob_50_all_bad",       "kind": "mob", "ws": 5.0, "rl": 6.0, "brk": 5.5,  "p1_hk": -0.80,"slip_tx": 0.70, "slip_hk": -0.75,"aim_side": 1.0,  "board": 1.0, "tack_bad": false},
		{"id": "mob_50_fix_rl_only",   "kind": "mob", "ws": 5.0, "rl": 3.5, "brk": 5.5,  "p1_hk": -0.80,"slip_tx": 0.70, "slip_hk": -0.75,"aim_side": 1.0,  "board": 1.0, "tack_bad": false},
		{"id": "mob_50_fix_brk_only",  "kind": "mob", "ws": 5.0, "rl": 6.0, "brk": 13.0, "p1_hk": -0.80,"slip_tx": 0.70, "slip_hk": -0.75,"aim_side": 1.0,  "board": 1.0, "tack_bad": false},
		{"id": "mob_50_fix_trim_only", "kind": "mob", "ws": 5.0, "rl": 6.0, "brk": 5.5,  "p1_hk": -0.80,"slip_tx": 0.0,  "slip_hk": -0.75,"aim_side": 1.0,  "board": 1.0, "tack_bad": false},
		{"id": "mob_50_wrong_side",    "kind": "mob", "ws": 5.0, "rl": 3.5, "brk": 13.0, "p1_hk": 0.90, "slip_tx": 0.0,  "slip_hk": 0.45, "aim_side": -1.0, "board": 1.0, "tack_bad": false},
		{"id": "mob_50_board_up",      "kind": "mob", "ws": 5.0, "rl": 3.5, "brk": 13.0, "p1_hk": 0.90, "slip_tx": 0.0,  "slip_hk": 0.45, "aim_side": 1.0,  "board": 0.0, "tack_bad": false},
		{"id": "mob_50_bad_tack",      "kind": "mob", "ws": 5.0, "rl": 3.5, "brk": 13.0, "p1_hk": 0.90, "slip_tx": 0.0,  "slip_hk": 0.45, "aim_side": 1.0,  "board": 1.0, "tack_bad": true},
		{"id": "mob_50_late_brake_6m", "kind": "mob", "ws": 5.0, "rl": 3.5, "brk": 5.5,  "p1_hk": 0.90, "slip_tx": 0.0,  "slip_hk": 0.45, "aim_side": 1.0,  "board": 1.0, "tack_bad": false},
		{"id": "mob_50_bow_heavy",     "kind": "mob", "ws": 5.0, "rl": 3.5, "brk": 13.0, "p1_hk": 0.90, "slip_tx": 0.70, "slip_hk": 0.45, "aim_side": 1.0,  "board": 1.0, "tack_bad": false},
		{"id": "mob_50_lij_slip",      "kind": "mob", "ws": 5.0, "rl": 3.5, "brk": 13.0, "p1_hk": 0.90, "slip_tx": 0.0,  "slip_hk": -0.75,"aim_side": 1.0,  "board": 1.0, "tack_bad": false},
		{"id": "mob_75_ref",           "kind": "mob", "ws": 7.5, "rl": 3.5, "brk": 13.0, "p1_hk": 0.90, "slip_tx": 0.0,  "slip_hk": 0.45, "aim_side": 1.0,  "board": 1.0, "tack_bad": false},
		{"id": "mob_75_all_bad",       "kind": "mob", "ws": 7.5, "rl": 6.0, "brk": 5.5,  "p1_hk": -0.80,"slip_tx": 0.70, "slip_hk": -0.75,"aim_side": 1.0,  "board": 1.0, "tack_bad": false},
		{"id": "mob_75_bow_heavy",     "kind": "mob", "ws": 7.5, "rl": 3.5, "brk": 13.0, "p1_hk": 0.90, "slip_tx": 0.70, "slip_hk": 0.45, "aim_side": 1.0,  "board": 1.0, "tack_bad": false},
	]


func _run_hw(world: Dictionary, c: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]; var lake: LakeData = world["lake"]; var phys: BoatPhysics = world["phys"]
	var ws := float(c["ws"]); var wf_rad := deg_to_rad(225.0)
	var use_tack := bool(c["tack"])
	var app_twa := float(c["approach_twa"])
	var do_kill := bool(c["kill"])
	var start_twa := 50.0 if use_tack else -18.0
	var u0 := 1.25 if ws <= 3.5 else (1.60 if ws <= 6.0 else 1.88)
	Sim.setup_boat(world, ws, 225.0, start_twa, u0, 0.22, 0.22)
	var off_scale := 0.88 if ws <= 3.5 else (1.0 if ws <= 6.0 else 1.14)
	var dock_center := Vector2(lake.oefen_punt.x, lake.oefen_punt.y) + Vector2(-15.08, 15.50) * off_scale
	var j := _make_hw_jetty(dock_center, wf_rad)
	phys.obstacles = [j["jetty"]]
	_imp = 0; _imp_spd = 0.0
	var cb := func(spd: float, _k: String, _p: Vector2): _imp += 1; _imp_spd = maxf(_imp_spd, spd)
	phys.impact.connect(cb)
	var clr := DockClearance.new()
	var tp := 0; var bak_t := 0.0; var aan_t := 0.0; var max_spd := 0.0; var t := 0.0
	while t < 38.0:
		var inp := DemoAutopilot.default_input(); inp["auto_hike"] = false
		inp["board"] = float(c["board"])
		var cur_twa := Sim.signed_twa_deg(phys, env)
		var loef_s := 1.0 if cur_twa >= 0.0 else -1.0
		if not use_tack:
			var tgt := app_twa if t < 15.5 else -18.0
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(tgt), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.3 + phys.r * 1.4, -0.85, 0.85))
			inp["player"] = inp["rudder"]
			if do_kill and t >= 15.5:
				inp["sheet"] = 0.96; inp["jib_sheet"] = 0.98
			else:
				inp["sheet"] = 0.50; inp["jib_sheet"] = 0.50
			inp["crew_hike_z"] = loef_s * float(c["hike"])
		elif t < 4.3:
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(50.0), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
			inp["player"] = inp["rudder"]; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22
		elif t < 16.3:
			if tp == 0:
				if cur_twa < 0.0: tp = 1; bak_t = 0.0
				else:
					inp["sheet"] = 0.16; inp["jib_sheet"] = 0.32
					inp["rudder"] = phys.pilot_helm(0.56); inp["player"] = inp["rudder"]
					inp["crew_hike_z"] = loef_s * float(c["hike"])
			elif tp == 1:
				bak_t += DT; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.15; inp["jib_mode"] = "bak"
				inp["rudder"] = phys.pilot_helm(0.55); inp["player"] = inp["rudder"]
				if (cur_twa <= -18.0 and bak_t >= 0.6) or bak_t > 6.5: tp = 2; aan_t = 0.0
			elif tp == 2:
				aan_t += DT; inp["rudder"] = 0.0; inp["player"] = 0.0
				inp["sheet"] = 0.22; inp["jib_sheet"] = lerpf(0.42, 0.22, clampf((aan_t - 1.2) / 2.0, 0.0, 1.0))
				inp["crew_hike_z"] = loef_s * float(c["hike"])
				inp["crew_trim_x"] = float(c["trim_x"])
				if aan_t >= 3.2: tp = 3
			else:
				var err := wrapf(fposmod(env.wind_from - deg_to_rad(app_twa), TAU) - phys.get_compass_heading(), -PI, PI)
				inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
				inp["player"] = inp["rudder"]; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22
				inp["crew_hike_z"] = loef_s * float(c["hike"]); inp["crew_trim_x"] = float(c["trim_x"])
		else:
			var frac := clampf((t - 16.3) / 20.0, 0.0, 1.0)
			var tgt := lerpf(app_twa, -24.0 if app_twa >= -60.0 else app_twa, frac)
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(tgt), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
			inp["player"] = inp["rudder"]
			if do_kill:
				var s_end := 0.55 if ws >= 7.0 else 1.00
				inp["sheet"] = lerpf(0.35 if ws >= 7.0 else 0.25, s_end, frac)
				inp["jib_sheet"] = inp["sheet"]
			else:
				inp["sheet"] = 0.25; inp["jib_sheet"] = 0.25
			inp["crew_hike_z"] = loef_s * float(c["hike"]); inp["crew_trim_x"] = float(c["trim_x"])
		phys.step(inp, env, lake, DT); env.sim_time += DT; t += DT
		var f3 := phys.get_forward_xz(); var vw := Sim.vel_world_xz(phys)
		max_spd = maxf(max_spd, vw.length())
		clr.update(Vector2(phys.pos.x, phys.pos.z), Vector2(f3.x, f3.z).normalized(), vw, j["jetty"], j["normal"], j["dir"], t)
		if _imp > 0 and (not do_kill or app_twa < -70.0): break
	phys.impact.disconnect(cb)
	var sm := clr.summary()
	return {
		"id": c["id"], "kind": "hw", "ws": ws, "imp": _imp, "imp_spd": _imp_spd,
		"endC": float(sm["clearance_m"]), "vEnd": float(sm["speed_ms"]), "vnEnd": float(sm["normal_speed_ms"]),
		"latErr": absf((clr.last_closest_hull_pt - dock_center).dot(j["dir"])), "ang": float(sm["angle_to_dock_deg"]), "max_spd": max_spd,
	}


func _run_lw(world: Dictionary, c: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]; var lake: LakeData = world["lake"]; var phys: BoatPhysics = world["phys"]
	var ws := float(c["ws"]); var wf_rad := deg_to_rad(225.0)
	var wv := Vector2(-sin(wf_rad), cos(wf_rad)); var d_vec := Vector2(-wv.y, wv.x).normalized(); var n_vec := -wv.normalized()
	var sd := 18.8 if ws <= 6.0 else 23.0
	Sim.setup_boat(world, ws, 225.0, 90.0, 1.80 if ws <= 6.0 else 2.15, 0.48, 0.48)
	var dock_center := Vector2(phys.pos.x, phys.pos.z) + wv * sd + d_vec * 18.0
	var j := _make_lw_jetty(dock_center, wf_rad)
	phys.obstacles = [j["jetty"]]
	_imp = 0; _imp_spd = 0.0
	var cb := func(spd: float, _k: String, _p: Vector2): _imp += 1; _imp_spd = maxf(_imp_spd, spd)
	phys.impact.connect(cb)
	var clr := DockClearance.new()
	var mup := bool(c["main_up"]); var jup := bool(c["jib_up"])
	var td := float(c["turn_d"]); var tr := float(c["turn_r"]); var br := float(c["bak_rel"]); var ls := float(c["luff_sh"])
	var phase := 0; var pt := 0.0; var bak_done := false; var arrived := false
	var arr_spd := 0.0; var arr_vn := 0.0; var arr_par := 90.0; var t := 0.0
	while t < 95.0:
		var inp := DemoAutopilot.default_input(); inp["auto_hike"] = false
		var cur_twa := Sim.signed_twa_deg(phys, env)
		var dist_n := (Vector2(phys.pos.x, phys.pos.z) - dock_center).dot(n_vec)
		pt += DT
		if phase == 0:
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(90.0), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
			inp["player"] = inp["rudder"]; inp["sheet"] = 0.48; inp["jib_sheet"] = 0.48
			if t >= 4.0: phase = 1; pt = 0.0
		elif phase == 1:
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(10.0), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.4 + phys.r * 1.4, -0.85, 0.85))
			inp["player"] = inp["rudder"]; inp["sheet"] = ls; inp["jib_sheet"] = 1.0
			if absf(cur_twa) <= 16.0 or pt >= 5.5: phase = 2; pt = 0.0
		elif phase == 2:
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(10.0), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.85, 0.85))
			inp["player"] = inp["rudder"]; inp["jib_sheet"] = 1.0
			if mup: inp["main_hoist"] = 1.0; inp["sheet"] = 0.35
			else: inp["sheet"] = 0.0; inp["main_hoist"] = clampf(1.0 - pt / 8.0, 0.0, 1.0); inp["main_roll"] = clampf((pt - 8.0) / 5.0, 0.0, 1.0)
			if pt >= 13.0: phase = 3; pt = 0.0; bak_done = false
		elif phase == 3:
			inp["main_hoist"] = 1.0 if mup else 0.0; inp["sheet"] = 0.65 if mup else 0.0; inp["main_roll"] = 0.0 if mup else 1.0
			if not bak_done and absf(cur_twa) >= br: bak_done = true
			if not bak_done: inp["jib_mode"] = "bak"; inp["jib_sheet"] = 0.16; inp["rudder"] = -1.0; inp["player"] = -1.0
			else:
				inp["jib_mode"] = "normal"; inp["jib_sheet"] = 0.50
				var err := wrapf(fposmod(env.wind_from - PI, TAU) - phys.get_compass_heading(), -PI, PI)
				inp["rudder"] = phys.pilot_helm(clampf(err * 1.2 + phys.r * 1.8, -0.35, 0.35)); inp["player"] = inp["rudder"]
			if (bak_done and dist_n <= 15.8) or pt > 28.0: phase = 4; pt = 0.0
		elif phase == 4:
			inp["main_hoist"] = 1.0 if mup else 0.0; inp["sheet"] = 0.65 if mup else 0.0; inp["main_roll"] = 0.0 if mup else 1.0
			inp["jib_hoist"] = 1.0 if jup else 0.0; inp["jib_sheet"] = 0.65 if jup else 1.0; inp["jib_roll"] = 0.0 if jup else clampf((pt - 2.0) / 3.0, 0.0, 1.0)
			var err := wrapf(fposmod(env.wind_from - PI, TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 1.0 + phys.r * 1.6, -0.30, 0.30)); inp["player"] = inp["rudder"]
			if dist_n <= td or pt > 24.0: phase = 5; pt = 0.0
		else:
			inp["main_hoist"] = 1.0 if mup else 0.0; inp["sheet"] = 0.65 if mup else 0.0; inp["main_roll"] = 0.0 if mup else 1.0
			inp["jib_hoist"] = 1.0 if jup else 0.0; inp["jib_roll"] = 0.0 if jup else 1.0
			var err_par := wrapf(fposmod(env.wind_from - deg_to_rad(90.0), TAU) - phys.get_compass_heading(), -PI, PI)
			if absf(err_par) > deg_to_rad(6.0) and pt < 16.0: inp["rudder"] = tr; inp["player"] = tr
			else: inp["rudder"] = phys.pilot_helm(clampf(err_par * 1.4 + phys.r * 1.6, -0.45, 0.45)); inp["player"] = inp["rudder"]
		phys.step(inp, env, lake, DT); env.sim_time += DT; t += DT
		var f3 := phys.get_forward_xz(); var vw := Sim.vel_world_xz(phys)
		clr.update(Vector2(phys.pos.x, phys.pos.z), Vector2(f3.x, f3.z).normalized(), vw, j["jetty"], n_vec, d_vec, t)
		if (phase == 5 and clr.last_clearance_m <= 0.35) or _imp > 0:
			arrived = true; arr_spd = vw.length(); arr_vn = maxf(0.0, -vw.dot(n_vec))
			arr_par = absf(absf(Sim.signed_twa_deg(phys, env)) - 90.0); break
	phys.impact.disconnect(cb)
	var sm := clr.summary()
	return {
		"id": c["id"], "kind": "lw", "ws": ws, "imp": _imp, "imp_spd": _imp_spd,
		"vArr": arr_spd if arrived else float(sm["speed_ms"]), "vnArr": arr_vn if arrived else float(sm["normal_speed_ms"]),
		"parErr": arr_par, "endC": float(sm["clearance_m"]),
	}


func _run_mob(world: Dictionary, c: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]; var lake: LakeData = world["lake"]; var phys: BoatPhysics = world["phys"]
	var ws := float(c["ws"]); var rl := float(c["rl"]); var brk := float(c["brk"])
	var p1_hk := float(c["p1_hk"]); var slip_tx := float(c["slip_tx"]); var slip_hk := float(c["slip_hk"])
	var aim_side := float(c["aim_side"]); var bd := float(c["board"]); var tack_bad := bool(c["tack_bad"])
	Sim.setup_boat(world, ws, 225.0, 75.0, 1.85 if ws <= 6.0 else 2.20, 0.35, 0.35)
	var mob_pos := Vector2(phys.pos.x, phys.pos.z)
	var phase := 0; var pt := 0.0; var tp := 0; var bak_t := 0.0; var aan_t := 0.0
	var max_d := 0.0; var best_d := 999.0; var best_spd := 99.0; var best_t := -1.0; var loef_ok := false; var t := 0.0
	while t < 115.0:
		var inp := DemoAutopilot.default_input(); inp["auto_hike"] = false; inp["board"] = bd
		var cur_twa := Sim.signed_twa_deg(phys, env); var loef_s := 1.0 if cur_twa >= 0.0 else -1.0
		var pos2 := Vector2(phys.pos.x, phys.pos.z); var to_mob := mob_pos - pos2; var dm := to_mob.length()
		max_d = maxf(max_d, dm); pt += DT
		if phase == 0:
			inp["sheet"] = 0.85; inp["jib_sheet"] = 0.40; inp["jib_mode"] = "bak"
			inp["rudder"] = -1.0; inp["player"] = -1.0; inp["crew_hike_z"] = loef_s * p1_hk
			if cur_twa >= 152.0 or pt >= 5.0: phase = 1; pt = 0.0
		elif phase == 1:
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(162.0), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 1.8 + phys.r * 1.6, -0.65, 0.65))
			inp["player"] = inp["rudder"]; inp["sheet"] = 0.80; inp["jib_sheet"] = 0.72
			if dm >= rl * 5.6 or pt >= 20.0: phase = 2; pt = 0.0
		elif phase == 2:
			var tgt := lerpf(150.0, 55.0, clampf(pt / 5.5, 0.0, 1.0))
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(tgt), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.75, 0.75))
			inp["player"] = inp["rudder"]; inp["sheet"] = lerpf(0.65, 0.24, clampf(pt / 5.5, 0.0, 1.0)); inp["jib_sheet"] = inp["sheet"]
			inp["crew_hike_z"] = loef_s * 0.50
			var f3 := phys.get_forward_xz()
			var rel_ang := rad_to_deg(acos(clampf(Vector2(f3.x, f3.z).normalized().dot(to_mob.normalized()), -1.0, 1.0))) if dm > 0.5 else 0.0
			if pt >= 5.5 and (rel_ang >= 90.0 or pt >= 18.0): phase = 3; pt = 0.0; tp = 0; bak_t = 0.0; aan_t = 0.0
		elif phase == 3:
			if tp == 0:
				if cur_twa < 0.0: tp = 1; bak_t = 0.0
				else:
					inp["sheet"] = 0.18; inp["jib_sheet"] = 0.35
					inp["rudder"] = phys.pilot_helm(1.0 if tack_bad else 0.56); inp["player"] = inp["rudder"]
			elif tp == 1:
				bak_t += DT; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.15; inp["jib_mode"] = "bak"
				inp["rudder"] = phys.pilot_helm(1.0 if tack_bad else 0.56); inp["player"] = inp["rudder"]
				var bu := -38.0 if tack_bad else -20.0
				if (cur_twa <= bu and bak_t >= 0.6) or bak_t > 6.5: tp = 2; aan_t = 0.0
			else:
				aan_t += DT; inp["rudder"] = 0.0; inp["player"] = 0.0
				inp["sheet"] = 0.22; inp["jib_sheet"] = lerpf(0.42, 0.22, clampf((aan_t - 1.2) / 2.0, 0.0, 1.0))
				inp["crew_hike_z"] = loef_s * slip_hk; inp["crew_trim_x"] = slip_tx
				if aan_t >= 3.2: phase = 4; pt = 0.0
		else:
			var dir_t := to_mob.normalized() if dm > 0.1 else Vector2.RIGHT
			var lee_sign := (1.0 if cur_twa < 0.0 else -1.0) * aim_side
			var aim := mob_pos + Vector2(-dir_t.y, dir_t.x) * (lee_sign * 0.70)
			var err := wrapf(CourseLoader.dir_to_compass((aim - pos2).normalized()) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.9, -0.50, 0.50)) if dm > 1.2 else 0.0
			inp["player"] = inp["rudder"]; inp["crew_hike_z"] = loef_s * slip_hk; inp["crew_trim_x"] = slip_tx
			var frac := clampf((brk - dm) / maxf(1.0, brk - 1.5), 0.0, 1.0)
			var cur_spd := sqrt(phys.u * phys.u + phys.v * phys.v)
			var sh := lerpf(0.22, 0.96, frac)
			if dm < brk and cur_spd > 0.45: sh = maxf(sh, clampf(0.45 + (cur_spd - 0.30) * 0.55, 0.0, 1.0))
			elif dm < brk and cur_spd < 0.25: sh = minf(sh, 0.30)
			inp["sheet"] = sh; inp["jib_sheet"] = clampf(sh + 0.02, 0.0, 1.0)
		phys.step(inp, env, lake, DT); env.sim_time += DT; t += DT
		if phase == 4:
			var spd := Sim.vel_world_xz(phys).length()
			var d_now := Vector2(phys.pos.x, phys.pos.z).distance_to(mob_pos)
			if d_now < best_d:
				best_d = d_now; best_spd = spd; best_t = t
				var f3 := phys.get_forward_xz(); var fn := Vector2(f3.x, f3.z).normalized()
				var cs := (mob_pos - Vector2(phys.pos.x, phys.pos.z)).dot(Vector2(-fn.y, fn.x))
				var tw := Sim.signed_twa_deg(phys, env)
				loef_ok = (cs < 0.0) if tw < 0.0 else (cs > 0.0)
			if d_now < 1.8 and spd < 0.32: break
	return {
		"id": c["id"], "kind": "mob", "ws": ws,
		"best_d": best_d, "vPick": best_spd, "tPick": best_t, "maxD": max_d, "loef": loef_ok,
	}


func _run() -> void:
	var cli := Sim.parse_cli_args()
	var worker: int = cli["worker"]; var total: int = cli["total"]
	var jobs := _build_jobs()
	var world := Sim.create_world()
	var rows: Array = []
	for idx in range(worker, jobs.size(), total):
		var c: Dictionary = jobs[idx]
		var k := str(c["kind"])
		rows.append(_run_hw(world, c) if k == "hw" else (_run_lw(world, c) if k == "lw" else _run_mob(world, c)))
	Sim.write_jsonl(str(cli["out"]), rows)
	quit(0)
