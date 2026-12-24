extends SceneTree
## 6-DOF ontdekkings-simulaties voor VERBORGEN / aanvullende praktijkfouten die vaak
## onder 'te veel verlijeren' of 'verkeerd overstag-/remmoment' schuilgaan:
##   Hogerwal:
##     - H1: Te weinig aanloopsnelheid / knijpen vóór overstag (doodvallen in de wind -> extreem verlijeren!)
##     - H2: Knijpen ('pinching' op 32°) op de sliplijn om te vroege overstag te redden (ironisch genoeg NOG meer verlijeren!)
##     - H3: Zeilbalans fout A — alleen grootzeil los, fok strak (lijgierig -> valt af + vaart omhoog!)
##     - H4: Zeilbalans fout B — alleen fok los, grootzeil strak (loefgierig -> schiet de wind in + valt stil!)
##     - H5: Fok vergeten over te zetten na overstag (blijft lang bak staan -> valt ver af + drift!)
##     - H6: Abrupte late opschieter vlak voor steiger i.p.v. vloeiende sliplanding
##   Lagerwal:
##     - L1: Te dicht bij lagerwal beginnen (10 m ruimte bij 3 Bft -> geen plek voor strijken + opdraaien!)
##     - L2: Fok niet bak zetten na grootzeil strijken -> dobbert stuurloos terug op lagerwal
##     - L3: Fok veel te vroeg strijken (bij 22 m) -> verliest vaart -> geen roerwerking bij opdraaien!
##   MOB:
##     - M1: Onbedoeld doorgijpen bij afvallen (voorbij 180° -> klapgijp + verkeerde kant!)
##     - M2: Oploeven uit voor-de-wind met losse zeilen (valt dood -> haalt dwarspeiling/sliplijn niet!)
##     - M3: Knijpen (32°) op MOB-sliplijn om te vroege dwarspeiling te redden -> massaal verlijeren!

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
		# --- Hogerwal verborgen fouten (3 Bft & 4-5 Bft) ---
		{"id": "hw50_h1_slow_entry_stall", "kind": "hw", "ws": 5.0, "case": "h1_slow_entry"},
		{"id": "hw75_h1_slow_entry_stall", "kind": "hw", "ws": 7.5, "case": "h1_slow_entry"},
		{"id": "hw50_h2_pinch_sliplijn",   "kind": "hw", "ws": 5.0, "case": "h2_pinch"},
		{"id": "hw75_h2_pinch_sliplijn",   "kind": "hw", "ws": 7.5, "case": "h2_pinch"},
		{"id": "hw50_h3_main_loose_jib_on","kind": "hw", "ws": 5.0, "case": "h3_jib_only"},
		{"id": "hw50_h4_jib_loose_main_on","kind": "hw", "ws": 5.0, "case": "h4_main_only"},
		{"id": "hw50_h5_forgot_jib_bak",   "kind": "hw", "ws": 5.0, "case": "h5_forgot_bak"},
		{"id": "hw50_h6_late_opschieter",  "kind": "hw", "ws": 5.0, "case": "h6_opschieter"},

		# --- Lagerwal verborgen fouten ---
		{"id": "lw50_l1_too_close_10m",    "kind": "lw", "ws": 5.0, "case": "l1_close_10m"},
		{"id": "lw75_l1_too_close_13m",    "kind": "lw", "ws": 7.5, "case": "l1_close_13m"},
		{"id": "lw50_l2_no_jib_bak",       "kind": "lw", "ws": 5.0, "case": "l2_no_bak"},
		{"id": "lw50_l3_jib_drop_early22m","kind": "lw", "ws": 5.0, "case": "l3_jib_early"},
		{"id": "lw30_l3_jib_drop_early17m","kind": "lw", "ws": 3.0, "case": "l3_jib_early"},

		# --- MOB verborgen fouten + exacte dwarspeiling (te vroeg 115° vs exact 90° vs te laat 68°) ---
		{"id": "mob50_m1_accidental_gybe", "kind": "mob", "ws": 5.0, "case": "m1_gybe"},
		{"id": "mob50_m2_luff_loose_sail", "kind": "mob", "ws": 5.0, "case": "m2_luff_loose"},
		{"id": "mob50_m3_pinch_sliplijn",  "kind": "mob", "ws": 5.0, "case": "m3_pinch"},
		{"id": "mob75_m2_luff_loose_sail", "kind": "mob", "ws": 7.5, "case": "m2_luff_loose"},
		{"id": "mob75_m3_pinch_sliplijn",  "kind": "mob", "ws": 7.5, "case": "m3_pinch"},
		{"id": "mob50_dwars_early_115",    "kind": "mob", "ws": 5.0, "case": "dwars_early"},
		{"id": "mob50_dwars_opt_90",       "kind": "mob", "ws": 5.0, "case": "dwars_opt"},
		{"id": "mob50_dwars_late_68",      "kind": "mob", "ws": 5.0, "case": "dwars_late"},
		{"id": "mob50_dwars_late_68_fast", "kind": "mob", "ws": 5.0, "case": "dwars_late_fast"},
	]


func _run_hw(world: Dictionary, c: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]; var lake: LakeData = world["lake"]; var phys: BoatPhysics = world["phys"]
	var ws := float(c["ws"]); var wf_rad := deg_to_rad(225.0); var cname := str(c["case"])
	var u0 := 0.52 if cname == "h1_slow_entry" else (1.60 if ws <= 6.0 else 1.88)
	var start_twa := 34.0 if cname == "h1_slow_entry" else 50.0
	Sim.setup_boat(world, ws, 225.0, start_twa, u0, 0.22, 0.22)
	var off_scale := 1.0 if ws <= 6.0 else 1.14
	var dock_center := Vector2(lake.oefen_punt.x, lake.oefen_punt.y) + Vector2(-15.08, 15.50) * off_scale
	var j := _make_hw_jetty(dock_center, wf_rad)
	phys.obstacles = [j["jetty"]]
	_imp = 0; _imp_spd = 0.0
	var cb := func(spd: float, _k: String, _p: Vector2): _imp += 1; _imp_spd = maxf(_imp_spd, spd)
	phys.impact.connect(cb)
	var clr := DockClearance.new()
	var tp := 0; var bak_t := 0.0; var aan_t := 0.0; var t := 0.0
	var pt_lee_sum := 0.0; var pt_lee_n := 0; var slip_lee_sum := 0.0; var slip_lee_n := 0
	var slip_twa_max := 0.0; var slip_twa_min := 180.0; var min_u_tack := 99.0; var tack_t0 := 2.0 if cname == "h2_pinch" else 4.3
	while t < 38.0:
		var inp := DemoAutopilot.default_input(); inp["auto_hike"] = false
		var cur_twa := Sim.signed_twa_deg(phys, env); var loef_s := 1.0 if cur_twa >= 0.0 else -1.0
		if t < tack_t0:
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(start_twa), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
			inp["player"] = inp["rudder"]
			inp["sheet"] = 0.65 if cname == "h1_slow_entry" else 0.22
			inp["jib_sheet"] = 0.65 if cname == "h1_slow_entry" else 0.22
		elif t < tack_t0 + 12.0:
			if tp == 0:
				if cur_twa < 0.0: tp = 1; bak_t = 0.0
				else:
					inp["sheet"] = 0.16; inp["jib_sheet"] = 0.32
					inp["rudder"] = phys.pilot_helm(0.56); inp["player"] = inp["rudder"]
					inp["crew_hike_z"] = loef_s * 0.35
			elif tp == 1:
				bak_t += DT; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.15; inp["jib_mode"] = "bak"
				inp["rudder"] = phys.pilot_helm(0.55); inp["player"] = inp["rudder"]
				var bak_dur := 5.5 if cname == "h5_forgot_bak" else 0.6
				var bak_ang := -60.0 if cname == "h5_forgot_bak" else -18.0
				if (cur_twa <= bak_ang and bak_t >= bak_dur) or bak_t > (6.0 if cname == "h5_forgot_bak" else 6.5):
					tp = 2; aan_t = 0.0
			elif tp == 2:
				aan_t += DT; inp["rudder"] = 0.0; inp["player"] = 0.0
				inp["sheet"] = 0.22; inp["jib_sheet"] = lerpf(0.42, 0.22, clampf((aan_t - 1.2) / 2.0, 0.0, 1.0))
				inp["crew_hike_z"] = loef_s * 0.35
				if aan_t >= 3.2: tp = 3
			else:
				var tgt := -30.0 if cname == "h2_pinch" else -50.0
				var err := wrapf(fposmod(env.wind_from - deg_to_rad(tgt), TAU) - phys.get_compass_heading(), -PI, PI)
				inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
				inp["player"] = inp["rudder"]; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22
				inp["crew_hike_z"] = loef_s * 0.35
		else:
			var frac := clampf((t - (tack_t0 + 12.0)) / 19.0, 0.0, 1.0)
			var tgt := -30.0 if cname == "h2_pinch" else (-55.0 if cname == "h6_opschieter" else lerpf(-50.0, -24.0, frac))
			if cname == "h6_opschieter" and clr.last_clearance_m < 4.5:
				tgt = -5.0
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(tgt), TAU) - phys.get_compass_heading(), -PI, PI)
			var rud_lim := 1.0 if (cname == "h6_opschieter" and clr.last_clearance_m < 4.5) else 0.7
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.4 + phys.r * 1.4, -rud_lim, rud_lim))
			inp["player"] = inp["rudder"]
			if cname == "h3_jib_only":
				# Alleen grootzeil los (lijgierig!)
				inp["sheet"] = 1.00; inp["jib_sheet"] = 0.18; inp["rudder"] = 0.0; inp["player"] = 0.0
			elif cname == "h4_main_only":
				# Alleen fok los, grootzeil strak (loefgierig -> schiet de wind in!)
				inp["sheet"] = 0.15; inp["jib_sheet"] = 1.00; inp["rudder"] = 0.0; inp["player"] = 0.0
			elif cname == "h6_opschieter":
				inp["sheet"] = 0.30 if clr.last_clearance_m >= 4.5 else 1.00
				inp["jib_sheet"] = inp["sheet"]
			else:
				var s_end := 0.55 if ws >= 7.0 else 1.00
				inp["sheet"] = lerpf(0.35 if ws >= 7.0 else 0.25, s_end, frac)
				inp["jib_sheet"] = inp["sheet"]
			inp["crew_hike_z"] = loef_s * 0.35
		phys.step(inp, env, lake, DT); env.sim_time += DT; t += DT
		var f3 := phys.get_forward_xz(); var vw := Sim.vel_world_xz(phys); var spd := vw.length(); var lee := Sim.leeway_deg(phys)
		if t >= tack_t0 and t <= tack_t0 + 10.0:
			min_u_tack = minf(min_u_tack, spd)
			if tp >= 2: pt_lee_sum += lee; pt_lee_n += 1
		if t > tack_t0 + 12.0:
			slip_lee_sum += lee; slip_lee_n += 1
			slip_twa_max = maxf(slip_twa_max, absf(cur_twa)); slip_twa_min = minf(slip_twa_min, absf(cur_twa))
		clr.update(Vector2(phys.pos.x, phys.pos.z), Vector2(f3.x, f3.z).normalized(), vw, j["jetty"], j["normal"], j["dir"], t)
	phys.impact.disconnect(cb)
	var sm := clr.summary()
	return {
		"id": c["id"], "kind": "hw", "ws": ws, "imp": _imp, "imp_spd": _imp_spd,
		"endC": float(sm["clearance_m"]), "vEnd": float(sm["speed_ms"]), "vnEnd": float(sm["normal_speed_ms"]),
		"latErr": absf((clr.last_closest_hull_pt - dock_center).dot(j["dir"])), "ang": float(sm["angle_to_dock_deg"]),
		"minUTk": min_u_tack, "ptLee": pt_lee_sum / maxf(1.0, float(pt_lee_n)),
		"slipLee": slip_lee_sum / maxf(1.0, float(slip_lee_n)), "twaMinMax": [slip_twa_min, slip_twa_max],
	}


func _run_lw(world: Dictionary, c: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]; var lake: LakeData = world["lake"]; var phys: BoatPhysics = world["phys"]
	var ws := float(c["ws"]); var wf_rad := deg_to_rad(225.0); var cname := str(c["case"])
	var wv := Vector2(-sin(wf_rad), cos(wf_rad)); var d_vec := Vector2(-wv.y, wv.x).normalized(); var n_vec := -wv.normalized()
	var sd := 10.0 if cname == "l1_close_10m" else (13.0 if cname == "l1_close_13m" else (14.5 if ws <= 3.5 else (19.0 if ws <= 6.0 else 23.0)))
	var u0 := 1.45 if ws <= 3.5 else (1.80 if ws <= 6.0 else 2.15)
	Sim.setup_boat(world, ws, 225.0, 90.0, u0, 0.48, 0.48)
	var dock_center := Vector2(phys.pos.x, phys.pos.z) + wv * sd + d_vec * 13.0
	var j := _make_lw_jetty(dock_center, wf_rad)
	phys.obstacles = [j["jetty"]]
	_imp = 0; _imp_spd = 0.0
	var cb := func(spd: float, _k: String, _p: Vector2): _imp += 1; _imp_spd = maxf(_imp_spd, spd)
	phys.impact.connect(cb)
	var clr := DockClearance.new()
	var phase := 0; var pt := 0.0; var bak_done := false; var arrived := false
	var arr_spd := 0.0; var arr_vn := 0.0; var arr_par := 90.0; var turn_spd := 0.0; var t := 0.0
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
			inp["player"] = inp["rudder"]; inp["sheet"] = 0.22; inp["jib_sheet"] = 1.0
			if absf(cur_twa) <= 16.0 or pt >= 5.5: phase = 2; pt = 0.0
		elif phase == 2:
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(10.0), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.85, 0.85))
			inp["player"] = inp["rudder"]; inp["sheet"] = 0.0; inp["jib_sheet"] = 1.0
			inp["main_hoist"] = clampf(1.0 - pt / 8.0, 0.0, 1.0); inp["main_roll"] = clampf((pt - 8.0) / 5.0, 0.0, 1.0)
			if pt >= 13.0: phase = 3; pt = 0.0; bak_done = false
		elif phase == 3:
			inp["main_hoist"] = 0.0; inp["sheet"] = 0.0; inp["main_roll"] = 1.0
			if cname == "l2_no_bak":
				# Geen fok bak! Probeert met alleen roer uit de wind te komen -> drijft achteruit op lagerwal
				inp["jib_mode"] = "normal"; inp["jib_sheet"] = 0.80; inp["rudder"] = -1.0; inp["player"] = -1.0
				if absf(cur_twa) >= 130.0 or pt > 24.0: phase = 4; pt = 0.0
			else:
				if not bak_done and absf(cur_twa) >= 112.0: bak_done = true
				if not bak_done: inp["jib_mode"] = "bak"; inp["jib_sheet"] = 0.16; inp["rudder"] = -1.0; inp["player"] = -1.0
				else:
					inp["jib_mode"] = "normal"; inp["jib_sheet"] = 0.50
					var err := wrapf(fposmod(env.wind_from - PI, TAU) - phys.get_compass_heading(), -PI, PI)
					inp["rudder"] = phys.pilot_helm(clampf(err * 1.2 + phys.r * 1.8, -0.35, 0.35)); inp["player"] = inp["rudder"]
				var jdrop := 25.0 if cname == "l3_jib_early" else 15.5
				if (bak_done and dist_n <= jdrop) or pt > 28.0: phase = 4; pt = 0.0
		elif phase == 4:
			inp["main_hoist"] = 0.0; inp["sheet"] = 0.0; inp["main_roll"] = 1.0
			inp["jib_hoist"] = 0.0; inp["jib_sheet"] = 1.0; inp["jib_roll"] = clampf((pt - 2.0) / 3.0, 0.0, 1.0)
			var err := wrapf(fposmod(env.wind_from - PI, TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 1.0 + phys.r * 1.6, -0.30, 0.30)); inp["player"] = inp["rudder"]
			var td := 6.0 if ws <= 3.5 else 8.2
			if dist_n <= td or pt > 28.0:
				turn_spd = sqrt(phys.u * phys.u + phys.v * phys.v); phase = 5; pt = 0.0
		else:
			inp["main_hoist"] = 0.0; inp["sheet"] = 0.0; inp["main_roll"] = 1.0
			inp["jib_hoist"] = 0.0; inp["jib_roll"] = 1.0
			var err_par := wrapf(fposmod(env.wind_from - deg_to_rad(90.0), TAU) - phys.get_compass_heading(), -PI, PI)
			if absf(err_par) > deg_to_rad(6.0) and pt < 16.0: inp["rudder"] = 1.0; inp["player"] = 1.0
			else: inp["rudder"] = phys.pilot_helm(clampf(err_par * 1.4 + phys.r * 1.6, -0.45, 0.45)); inp["player"] = inp["rudder"]
		phys.step(inp, env, lake, DT); env.sim_time += DT; t += DT
		var f3 := phys.get_forward_xz(); var vw := Sim.vel_world_xz(phys)
		clr.update(Vector2(phys.pos.x, phys.pos.z), Vector2(f3.x, f3.z).normalized(), vw, j["jetty"], n_vec, d_vec, t)
		if (phase >= 4 and clr.last_clearance_m <= 0.35) or _imp > 0:
			arrived = true; arr_spd = vw.length(); arr_vn = maxf(0.0, -vw.dot(n_vec))
			arr_par = absf(absf(Sim.signed_twa_deg(phys, env)) - 90.0); break
	phys.impact.disconnect(cb)
	var sm := clr.summary()
	return {
		"id": c["id"], "kind": "lw", "ws": ws, "imp": _imp, "imp_spd": _imp_spd,
		"vArr": arr_spd if arrived else float(sm["speed_ms"]), "vnArr": arr_vn if arrived else float(sm["normal_speed_ms"]),
		"parErr": arr_par, "endC": float(sm["clearance_m"]), "turnSpd": turn_spd, "endPhase": phase,
	}


func _run_mob(world: Dictionary, c: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]; var lake: LakeData = world["lake"]; var phys: BoatPhysics = world["phys"]
	var ws := float(c["ws"]); var cname := str(c["case"])
	Sim.setup_boat(world, ws, 225.0, 75.0, 1.85 if ws <= 6.0 else 2.20, 0.35, 0.35)
	var mob_pos := Vector2(phys.pos.x, phys.pos.z)
	var phase := 0; var pt := 0.0; var tp := 0; var bak_t := 0.0; var aan_t := 0.0
	var max_d := 0.0; var best_d := 999.0; var best_spd := 99.0; var loef_ok := false
	var gybed := false; var luff_min_spd := 99.0; var slip_lee_sum := 0.0; var slip_lee_n := 0; var t := 0.0
	while t < 115.0:
		var inp := DemoAutopilot.default_input(); inp["auto_hike"] = false
		var cur_twa := Sim.signed_twa_deg(phys, env); var loef_s := 1.0 if cur_twa >= 0.0 else -1.0
		var pos2 := Vector2(phys.pos.x, phys.pos.z); var to_mob := mob_pos - pos2; var dm := to_mob.length()
		max_d = maxf(max_d, dm); pt += DT
		if phase == 0:
			inp["sheet"] = 0.85; inp["jib_sheet"] = 0.40; inp["jib_mode"] = "bak"
			inp["rudder"] = -1.0; inp["player"] = -1.0; inp["crew_hike_z"] = loef_s * 0.90
			if cname == "m1_gybe":
				if cur_twa < -120.0: gybed = true
				if gybed or pt >= 6.5: phase = 1; pt = 0.0
			else:
				if cur_twa >= 152.0 or pt >= 5.0: phase = 1; pt = 0.0
		elif phase == 1:
			var tgt_dw := -155.0 if cname == "m1_gybe" else 162.0
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(tgt_dw), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 1.8 + phys.r * 1.6, -0.65, 0.65))
			inp["player"] = inp["rudder"]; inp["sheet"] = 0.80; inp["jib_sheet"] = 0.72
			if dm >= 3.5 * 5.6 or pt >= 20.0: phase = 2; pt = 0.0
		elif phase == 2:
			var tgt := lerpf(150.0, 55.0, clampf(pt / 5.5, 0.0, 1.0))
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(tgt), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.75, 0.75))
			inp["player"] = inp["rudder"]
			if cname == "m2_luff_loose":
				inp["sheet"] = 0.85; inp["jib_sheet"] = 0.85
			else:
				inp["sheet"] = lerpf(0.65, 0.24, clampf(pt / 5.5, 0.0, 1.0)); inp["jib_sheet"] = inp["sheet"]
			luff_min_spd = minf(luff_min_spd, sqrt(phys.u * phys.u + phys.v * phys.v))
			var f3 := phys.get_forward_xz()
			var rel_ang := rad_to_deg(acos(clampf(Vector2(f3.x, f3.z).normalized().dot(to_mob.normalized()), -1.0, 1.0))) if dm > 0.5 else 0.0
			# Bij het oploeven uit voor-de-wind DAALT rel_ang (van ~160° -> 90° dwars -> 65° voorbij dwarspeiling)!
			if cname == "dwars_early":
				if pt >= 4.0 and (rel_ang <= 118.0 or pt >= 12.0): phase = 3; pt = 0.0; tp = 0; bak_t = 0.0; aan_t = 0.0
			elif cname == "dwars_opt":
				if pt >= 5.5 and (rel_ang <= 90.0 or pt >= 24.0): phase = 3; pt = 0.0; tp = 0; bak_t = 0.0; aan_t = 0.0
			elif cname == "dwars_late" or cname == "dwars_late_fast":
				if pt >= 5.5 and (rel_ang <= 66.0 or pt >= 30.0): phase = 3; pt = 0.0; tp = 0; bak_t = 0.0; aan_t = 0.0
			else:
				var dw_tgt := 112.0 if cname == "m3_pinch" else 90.0
				if pt >= 5.5 and (rel_ang <= dw_tgt or pt >= 24.0): phase = 3; pt = 0.0; tp = 0; bak_t = 0.0; aan_t = 0.0
		elif phase == 3:
			if tp == 0:
				if cur_twa < 0.0: tp = 1; bak_t = 0.0
				else:
					inp["sheet"] = 0.18; inp["jib_sheet"] = 0.35
					inp["rudder"] = phys.pilot_helm(0.56); inp["player"] = inp["rudder"]
			elif tp == 1:
				bak_t += DT; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.15; inp["jib_mode"] = "bak"
				inp["rudder"] = phys.pilot_helm(0.56); inp["player"] = inp["rudder"]
				if (cur_twa <= -20.0 and bak_t >= 0.6) or bak_t > 6.5: tp = 2; aan_t = 0.0
			else:
				aan_t += DT; inp["rudder"] = 0.0; inp["player"] = 0.0
				inp["sheet"] = 0.22; inp["jib_sheet"] = lerpf(0.42, 0.22, clampf((aan_t - 1.2) / 2.0, 0.0, 1.0))
				if aan_t >= 3.2: phase = 4; pt = 0.0
		else:
			if cname == "m3_pinch":
				# Probeer te vroege dwarspeiling te redden door op -30° te knijpen!
				var err := wrapf(fposmod(env.wind_from - deg_to_rad(-30.0), TAU) - phys.get_compass_heading(), -PI, PI)
				inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.60, 0.60))
				inp["player"] = inp["rudder"]; inp["sheet"] = 0.20; inp["jib_sheet"] = 0.20
			else:
				var dir_t := to_mob.normalized() if dm > 0.1 else Vector2.RIGHT
				var lee_sign := 1.0 if cur_twa < 0.0 else -1.0
				var aim := mob_pos + Vector2(-dir_t.y, dir_t.x) * (lee_sign * 0.70)
				var err := wrapf(CourseLoader.dir_to_compass((aim - pos2).normalized()) - phys.get_compass_heading(), -PI, PI)
				inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.9, -0.50, 0.50)) if dm > 1.2 else 0.0
				inp["player"] = inp["rudder"]
				var frac := clampf((13.0 - dm) / 11.5, 0.0, 1.0)
				if cname == "dwars_late_fast":
					inp["sheet"] = 0.30; inp["jib_sheet"] = 0.30
				else:
					inp["sheet"] = lerpf(0.22, 0.96, frac); inp["jib_sheet"] = inp["sheet"]
			inp["crew_hike_z"] = loef_s * 0.45
		phys.step(inp, env, lake, DT); env.sim_time += DT; t += DT
		if phase == 4:
			slip_lee_sum += Sim.leeway_deg(phys); slip_lee_n += 1
			var spd := Sim.vel_world_xz(phys).length(); var d_now := Vector2(phys.pos.x, phys.pos.z).distance_to(mob_pos)
			if d_now < best_d:
				best_d = d_now; best_spd = spd
				var f3 := phys.get_forward_xz(); var fn := Vector2(f3.x, f3.z).normalized()
				var cs := (mob_pos - Vector2(phys.pos.x, phys.pos.z)).dot(Vector2(-fn.y, fn.x))
				var tw := Sim.signed_twa_deg(phys, env)
				loef_ok = (cs < 0.0) if tw < 0.0 else (cs > 0.0)
			if d_now < 1.8 and spd < 0.32: break
	return {
		"id": c["id"], "kind": "mob", "ws": ws, "gybed": gybed,
		"luffMinU": 0.0 if luff_min_spd > 50.0 else luff_min_spd,
		"best_d": best_d, "vPick": best_spd, "maxD": max_d, "loef": loef_ok,
		"slipLee": slip_lee_sum / maxf(1.0, float(slip_lee_n)),
	}


func _run() -> void:
	var cli := Sim.parse_cli_args()
	var worker: int = cli["worker"]; var total: int = cli["total"]
	var jobs := _build_jobs()
	var world := Sim.create_world()
	var rows: Array = []
	for idx in range(worker, jobs.size(), total):
		var c: Dictionary = jobs[idx]; var k := str(c["kind"])
		rows.append(_run_hw(world, c) if k == "hw" else (_run_lw(world, c) if k == "lw" else _run_mob(world, c)))
	Sim.write_jsonl(str(cli["out"]), rows)
	quit(0)
