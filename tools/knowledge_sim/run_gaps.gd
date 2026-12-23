extends SceneTree
## Gerichte 6-DOF gap-fill simulaties om de exacte optima van ontbrekende deelfasen te bepalen:
##   1. Hogerwal 4-5 Bft (7,5 m/s): exacte rem-startafstand / sheet-profiel tot 0,05 m voor steiger
##      + herstel als je na de overstag te hoog of te laag uitkomt.
##   2. Lagerwal (3 / 5 / 7,5 m/s): exacte opdraai-afstand (8..13 m) + vroeg fok strijken +
##      optimale voorin-trim tijdens opdraaien voor < 0,20 m/s en < 5° parallel.
##   3. MOB (3 / 5 / 7,5 m/s, max_t=130 s): echte dwarspeiling-optima + optimale bootlengtes
##      en rem-afstand zodat óók bij 2 Bft de drenkeling exact aan loef wordt opgepikt.
##   4. Overstag fijngrid: exacte hike_p0/hike_p2 & trim_x (-0,45..+0,15) per windkracht
##      (2 / 3 / 4-5 Bft) voor het absolute hoogte- & snelheidsoptimum.

const Sim := preload("res://tools/knowledge_sim/sim_common.gd")
const DT := Sim.DT

var _imp := 0
var _imp_spd := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _build_jobs() -> Array:
	var jobs: Array = []

	# ---- GAP 1: Overstag fijn-optimum (hike_p0, hike_p2, trim_x) per windkracht ----
	for ws in [3.0, 5.0, 7.5]:
		for hp0 in [-0.25, 0.0, 0.25, 0.45]:
			for tx in [-0.35, -0.15, 0.0]:
				jobs.append({
					"kind": "overstag_fine",
					"wind_speed": ws,
					"hike_p0": hp0,
					"hike_p2": 0.30 if ws <= 6.0 else 0.35,
					"trim_x": tx,
					"rud": 0.68 if ws <= 3.5 else (0.58 if ws <= 6.0 else 0.68),
					"bak_until": -24.0 if ws <= 3.5 else -18.0,
					"main_dur": 1.4 if ws <= 3.5 else (2.4 if ws <= 6.0 else 1.2),
				})

	# ---- GAP 2: Hogerwal 4-5 Bft (7,5 m/s) exact rempunt + herstel te hoog / te laag ----
	for br_start in [0.22, 0.35, 0.55]:
		for br_end in [0.55, 0.75, 0.95]:
			jobs.append({
				"kind": "hogerwal_75",
				"wind_speed": 7.5,
				"sheet_start": br_start,
				"sheet_mid": lerpf(br_start, br_end, 0.5),
				"sheet_end": br_end,
				"dock_scale": 1.00,
			})
	for d_off in [-3.0, 0.0, 3.0]:
		jobs.append({
			"kind": "hogerwal_recover",
			"wind_speed": 5.0,
			"lateral_start_offset": d_off,
		})

	# ---- GAP 3: Lagerwal exact opdraai-optimum (8..13 m) + vroeg fok strijken ----
	for ws in [3.0, 5.0, 7.5]:
		var t_dists := [5.0, 7.0, 9.0] if ws <= 3.5 else ([7.5, 9.0, 10.5, 12.0] if ws <= 6.0 else [8.5, 10.5, 12.5, 14.5])
		for td in t_dists:
			jobs.append({
				"kind": "lagerwal_turn",
				"wind_speed": ws,
				"turn_dist": td,
				"jib_drop_dist": td + 7.5,
				"trim_x": 0.45,
			})

	# ---- GAP 4: MOB exacte dwarspeiling & compactheid (langere max_t = 125 s!) ----
	for ws in [3.0, 5.0, 7.5]:
		for rl in [2.5, 3.5, 4.5]:
			for brk in [7.0, 10.0, 13.0]:
				jobs.append({
					"kind": "mob_opt",
					"wind_speed": ws,
					"run_lengths": rl,
					"brake_start": brk,
				})

	# ---- GAP 5: Overstag bij 2 Bft zonder stilvallen (roer & bak fijngrid) ----
	for rv in [0.58, 0.65, 0.72, 0.80]:
		for bu in [-22.0, -28.0, -34.0]:
			jobs.append({
				"kind": "overstag_2bft",
				"wind_speed": 3.0,
				"rud": rv,
				"bak_until": bu,
			})

	return jobs


func _sim_overstag_fine(world: Dictionary, cfg: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]
	var lake: LakeData = world["lake"]
	var phys: BoatPhysics = world["phys"]
	var ws := float(cfg["wind_speed"])
	var wf_rad := deg_to_rad(225.0)
	var u0 := 1.25 if ws <= 3.5 else (1.58 if ws <= 6.0 else 1.88)
	Sim.setup_boat(world, ws, 225.0, 54.0, u0, 0.22, 0.22)
	var upw := Sim.upwind_vec(wf_rad)
	var p_tack := Vector2(phys.pos.x, phys.pos.z)
	var phase := -1
	var bak_t := 0.0
	var aan_t := 0.0
	var exit_t := -1.0
	var err_i := 0.0
	var min_u := 99.0
	var lee_sum := 0.0
	var lee_n := 0
	var u8 := 0.0
	var t := 0.0
	var rud_v := float(cfg["rud"])
	var bu := float(cfg["bak_until"])
	var md := float(cfg["main_dur"])
	var tx := float(cfg["trim_x"])
	var hp0 := float(cfg["hike_p0"])
	var hp2 := float(cfg.get("hike_p2", 0.30))

	while t < 18.0:
		var inp := DemoAutopilot.default_input()
		inp["auto_hike"] = false
		inp["crew_trim_x"] = tx
		var cur_twa := Sim.signed_twa_deg(phys, env)
		var loef_s := 1.0 if cur_twa >= 0.0 else -1.0
		if t < 2.5:
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(54.0), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
			inp["player"] = inp["rudder"]
			inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22
			inp["crew_hike_z"] = loef_s * 0.40
		else:
			if phase == -1:
				phase = 0; p_tack = Vector2(phys.pos.x, phys.pos.z)
			if phase == 0:
				if cur_twa < 0.0:
					phase = 1; bak_t = 0.0
				else:
					inp["sheet"] = 0.16; inp["jib_sheet"] = 0.30
					inp["rudder"] = phys.pilot_helm(rud_v); inp["player"] = inp["rudder"]
					inp["crew_hike_z"] = loef_s * hp0
			if phase == 1:
				bak_t += DT
				inp["sheet"] = 0.22; inp["jib_sheet"] = 0.15; inp["jib_mode"] = "bak"
				inp["rudder"] = phys.pilot_helm(rud_v); inp["player"] = inp["rudder"]
				inp["crew_hike_z"] = loef_s * 0.0
				if (cur_twa <= bu and bak_t >= 0.55) or bak_t > 6.5:
					phase = 2; aan_t = 0.0; exit_t = t
			elif phase == 2:
				aan_t += DT
				inp["rudder"] = 0.0; inp["player"] = 0.0; inp["jib_mode"] = "normal"
				inp["sheet"] = lerpf(0.22, 0.22, 1.0)
				inp["jib_sheet"] = lerpf(0.42, 0.22, clampf((aan_t - md * 0.45) / maxf(0.2, md * 0.8), 0.0, 1.0))
				inp["crew_hike_z"] = loef_s * hp2
				if aan_t >= md * 1.25:
					phase = 3; err_i = 0.0
			elif phase == 3:
				var err := wrapf(fposmod(env.wind_from - deg_to_rad(-52.0), TAU) - phys.get_compass_heading(), -PI, PI)
				err_i = clampf(err_i + err * DT, -0.4, 0.4)
				inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + err_i * 0.8 + phys.r * 1.4, -0.7, 0.7))
				inp["player"] = inp["rudder"]
				inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22
				inp["crew_hike_z"] = loef_s * hp2
		phys.step(inp, env, lake, DT)
		env.sim_time += DT
		t += DT
		if t >= 2.5:
			min_u = minf(min_u, phys.u)
			if exit_t > 0.0 and t <= exit_t + 7.5:
				lee_sum += Sim.leeway_deg(phys); lee_n += 1
				u8 = phys.u

	var upw_gain := (Vector2(phys.pos.x, phys.pos.z) - p_tack).dot(upw)
	return {
		"kind": cfg["kind"], "ws": ws, "hike_p0": hp0, "trim_x": tx, "rud": rud_v, "bak_until": bu,
		"ok": exit_t > 0.0, "upw": upw_gain, "min_u": min_u, "u8": u8,
		"lee": (lee_sum / float(lee_n)) if lee_n > 0 else 0.0,
	}


func _sim_hogerwal(world: Dictionary, cfg: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]
	var lake: LakeData = world["lake"]
	var phys: BoatPhysics = world["phys"]
	var ws := float(cfg["wind_speed"])
	var wf_rad := deg_to_rad(225.0)
	var u0 := 1.60 if ws <= 6.0 else 1.90
	var lat_off := float(cfg.get("lateral_start_offset", 0.0))
	Sim.setup_boat(world, ws, 225.0, 50.0, u0, 0.22, 0.22, Vector2(lat_off, lat_off))
	var wv := Vector2(-sin(wf_rad), cos(wf_rad))
	var d_vec := Vector2(-wv.y, wv.x).normalized()
	var n_vec := wv.normalized()
	var dock_center := Vector2(lake.oefen_punt.x, lake.oefen_punt.y) + Vector2(-15.08, 15.50) * float(cfg.get("dock_scale", 1.0))
	var jc := dock_center - n_vec * (CourseLoader.JETTY_WIDTH * 0.5)
	var jetty := {"a": jc - d_vec * 14.0, "b": jc + d_vec * 14.0, "r": CourseLoader.JETTY_WIDTH * 0.5}
	phys.obstacles = [jetty]
	_imp = 0; _imp_spd = 0.0
	var cb := func(spd: float, _k: String, _p: Vector2): _imp += 1; _imp_spd = maxf(_imp_spd, spd)
	phys.impact.connect(cb)
	var clr := DockClearance.new()
	var tack_phase := 0; var bak_t := 0.0; var aan_t := 0.0; var err_i := 0.0
	var s0 := float(cfg.get("sheet_start", 0.25))
	var s1 := float(cfg.get("sheet_mid", 0.85))
	var s2 := float(cfg.get("sheet_end", 1.00))
	var t := 0.0
	while t < 36.3:
		var inp := DemoAutopilot.default_input()
		inp["auto_hike"] = false
		var cur_twa := Sim.signed_twa_deg(phys, env)
		var loef_s := 1.0 if cur_twa >= 0.0 else -1.0
		if t < 4.3:
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(50.0), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
			inp["player"] = inp["rudder"]; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22; inp["crew_hike_z"] = loef_s * 0.40
		elif t < 16.3:
			if tack_phase == 0:
				if cur_twa < 0.0: tack_phase = 1; bak_t = 0.0
				else:
					inp["sheet"] = 0.16; inp["jib_sheet"] = 0.32
					inp["rudder"] = phys.pilot_helm(0.56); inp["player"] = inp["rudder"]
					inp["crew_hike_z"] = loef_s * 0.25
			elif tack_phase == 1:
				bak_t += DT
				inp["sheet"] = 0.22; inp["jib_sheet"] = 0.15; inp["jib_mode"] = "bak"
				inp["rudder"] = phys.pilot_helm(0.55); inp["player"] = inp["rudder"]
				if (cur_twa <= -18.0 and bak_t >= 0.6) or bak_t > 6.0: tack_phase = 2; aan_t = 0.0
			elif tack_phase == 2:
				aan_t += DT
				inp["rudder"] = 0.0; inp["player"] = 0.0; inp["jib_mode"] = "normal"
				inp["sheet"] = 0.22; inp["jib_sheet"] = lerpf(0.42, 0.22, clampf((aan_t - 1.2) / 2.0, 0.0, 1.0))
				inp["crew_hike_z"] = loef_s * 0.35
				if aan_t >= 3.2: tack_phase = 3; err_i = 0.0
			else:
				var err := wrapf(fposmod(env.wind_from - deg_to_rad(-50.0), TAU) - phys.get_compass_heading(), -PI, PI)
				inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
				inp["player"] = inp["rudder"]; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22; inp["crew_hike_z"] = loef_s * 0.35
		elif t < 26.3:
			var frac := clampf((t - 16.3) / 10.0, 0.0, 1.0)
			var tgt := lerpf(-50.0, -34.0, frac)
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(tgt), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
			inp["player"] = inp["rudder"]
			inp["sheet"] = lerpf(s0, s1, frac); inp["jib_sheet"] = lerpf(s0, s1, frac)
			inp["crew_hike_z"] = loef_s * 0.45
			inp["crew_trim_x"] = -0.25 if ws > 6.3 else 0.0
		else:
			var frac := clampf((t - 26.3) / 10.0, 0.0, 1.0)
			var tgt := lerpf(-34.0, -24.0, frac)
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(tgt), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
			inp["player"] = inp["rudder"]
			inp["sheet"] = lerpf(s1, s2, frac); inp["jib_sheet"] = lerpf(s1, s2, frac)
			inp["crew_hike_z"] = loef_s * 0.45
			inp["crew_trim_x"] = -0.25 if ws > 6.3 else 0.0
		phys.step(inp, env, lake, DT)
		env.sim_time += DT; t += DT
		var f3 := phys.get_forward_xz()
		clr.update(Vector2(phys.pos.x, phys.pos.z), Vector2(f3.x, f3.z).normalized(), Sim.vel_world_xz(phys), jetty, n_vec, d_vec, t)
	phys.impact.disconnect(cb)
	var sm := clr.summary()
	return {
		"kind": cfg["kind"], "ws": ws, "s0": s0, "s1": s1, "s2": s2, "lat_off": lat_off,
		"imp": _imp, "endC": float(sm["clearance_m"]), "vEnd": float(sm["speed_ms"]),
		"latErr": absf((clr.last_closest_hull_pt - dock_center).dot(d_vec)),
	}


func _sim_lagerwal(world: Dictionary, cfg: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]
	var lake: LakeData = world["lake"]
	var phys: BoatPhysics = world["phys"]
	var ws := float(cfg["wind_speed"])
	var wf_rad := deg_to_rad(225.0)
	var wv := Vector2(-sin(wf_rad), cos(wf_rad))
	var d_vec := Vector2(-wv.y, wv.x).normalized()
	var n_vec := -wv.normalized()
	var sd := 12.0 if ws <= 3.5 else (18.8 if ws <= 6.0 else 23.0)
	Sim.setup_boat(world, ws, 225.0, 90.0, 1.35 if ws <= 3.5 else (1.80 if ws <= 6.0 else 2.15), 0.48, 0.48)
	var dock_center := Vector2(phys.pos.x, phys.pos.z) + wv * sd + d_vec * 18.0
	var jc := dock_center - n_vec * (CourseLoader.JETTY_WIDTH * 0.5)
	var jetty := {"a": jc - d_vec * 18.0, "b": jc + d_vec * 18.0, "r": CourseLoader.JETTY_WIDTH * 0.5}
	phys.obstacles = [jetty]
	_imp = 0
	var cb := func(_s: float, _k: String, _p: Vector2): _imp += 1
	phys.impact.connect(cb)
	var clr := DockClearance.new()
	var phase := 0; var pt := 0.0; var bak_done := false; var arrived := false
	var arr_spd := 0.0; var arr_vn := 0.0; var arr_par := 90.0
	var td := float(cfg["turn_dist"]); var jd := float(cfg["jib_drop_dist"]); var tx := float(cfg["trim_x"])
	var t := 0.0; var max_t := 98.0
	while t < max_t:
		var inp := DemoAutopilot.default_input()
		inp["auto_hike"] = false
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
			inp["main_hoist"] = clampf(1.0 - pt / 8.0, 0.0, 1.0)
			inp["main_roll"] = clampf((pt - 8.0) / 5.0, 0.0, 1.0)
			if pt >= 13.0: phase = 3; pt = 0.0; bak_done = false
		elif phase == 3:
			inp["sheet"] = 0.0; inp["main_hoist"] = 0.0; inp["main_roll"] = 1.0
			if not bak_done and absf(cur_twa) >= 112.0: bak_done = true
			if not bak_done:
				inp["jib_mode"] = "bak"; inp["jib_sheet"] = 0.16; inp["rudder"] = -1.0; inp["player"] = -1.0
			else:
				inp["jib_mode"] = "normal"; inp["jib_sheet"] = 0.50
				var err := wrapf(fposmod(env.wind_from - PI, TAU) - phys.get_compass_heading(), -PI, PI)
				inp["rudder"] = phys.pilot_helm(clampf(err * 1.2 + phys.r * 1.8, -0.35, 0.35)); inp["player"] = inp["rudder"]
			if (bak_done and dist_n <= jd) or pt > 28.0: phase = 4; pt = 0.0
		elif phase == 4:
			inp["sheet"] = 0.0; inp["main_hoist"] = 0.0; inp["main_roll"] = 1.0
			inp["jib_hoist"] = 0.0; inp["jib_sheet"] = 1.0; inp["jib_roll"] = clampf((pt - 2.0) / 3.0, 0.0, 1.0)
			var err := wrapf(fposmod(env.wind_from - PI, TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 1.0 + phys.r * 1.6, -0.30, 0.30)); inp["player"] = inp["rudder"]
			if dist_n <= td or pt > 24.0: phase = 5; pt = 0.0
		else:
			inp["sheet"] = 0.0; inp["main_hoist"] = 0.0; inp["main_roll"] = 1.0
			inp["jib_hoist"] = 0.0; inp["jib_roll"] = 1.0; inp["crew_trim_x"] = tx
			var err_par := wrapf(fposmod(env.wind_from - deg_to_rad(90.0), TAU) - phys.get_compass_heading(), -PI, PI)
			if absf(err_par) > deg_to_rad(6.0) and pt < 16.0:
				inp["rudder"] = 1.0; inp["player"] = 1.0
			else:
				inp["rudder"] = phys.pilot_helm(clampf(err_par * 1.4 + phys.r * 1.6, -0.45, 0.45)); inp["player"] = inp["rudder"]
		phys.step(inp, env, lake, DT)
		env.sim_time += DT; t += DT
		var f3 := phys.get_forward_xz()
		var vw := Sim.vel_world_xz(phys)
		clr.update(Vector2(phys.pos.x, phys.pos.z), Vector2(f3.x, f3.z).normalized(), vw, jetty, n_vec, d_vec, t)
		if phase == 5 and not arrived and (clr.last_clearance_m <= 0.35 or _imp > 0):
			arrived = true; arr_spd = vw.length(); arr_vn = maxf(0.0, -vw.dot(n_vec))
			arr_par = absf(absf(Sim.signed_twa_deg(phys, env)) - 90.0)
			max_t = minf(max_t, t + 2.0)
	phys.impact.disconnect(cb)
	var sm := clr.summary()
	if not arrived:
		arr_spd = float(sm["speed_ms"]); arr_vn = float(sm["normal_speed_ms"])
		arr_par = absf(absf(Sim.signed_twa_deg(phys, env)) - 90.0)
	return {
		"kind": "lagerwal_turn", "ws": ws, "turn_dist": td, "jib_drop": jd, "imp": _imp,
		"vArr": arr_spd, "vnArr": arr_vn, "parErr": arr_par, "endC": float(sm["clearance_m"]),
	}


func _sim_mob(world: Dictionary, cfg: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]
	var lake: LakeData = world["lake"]
	var phys: BoatPhysics = world["phys"]
	var ws := float(cfg["wind_speed"])
	var rl := float(cfg["run_lengths"])
	var brk := float(cfg["brake_start"])
	Sim.setup_boat(world, ws, 225.0, 75.0, 1.35 if ws <= 3.5 else (1.85 if ws <= 6.0 else 2.20), 0.35, 0.35)
	var mob_pos := Vector2(phys.pos.x, phys.pos.z)
	var phase := 0; var pt := 0.0; var tp := 0; var bak_t := 0.0; var aan_t := 0.0
	var max_d := 0.0; var best_d := 999.0; var best_spd := 99.0; var best_t := -1.0; var loef_ok := false
	var t := 0.0
	while t < 125.0:
		var inp := DemoAutopilot.default_input(); inp["auto_hike"] = false
		var cur_twa := Sim.signed_twa_deg(phys, env)
		var loef_s := 1.0 if cur_twa >= 0.0 else -1.0
		var pos2 := Vector2(phys.pos.x, phys.pos.z)
		var to_mob := mob_pos - pos2; var dm := to_mob.length()
		max_d = maxf(max_d, dm); pt += DT
		if phase == 0:
			inp["sheet"] = 0.85; inp["jib_sheet"] = 0.40; inp["jib_mode"] = "bak"
			inp["rudder"] = -1.0; inp["player"] = -1.0; inp["crew_hike_z"] = loef_s * 0.90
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
			inp["player"] = inp["rudder"]
			inp["sheet"] = lerpf(0.65, 0.24, clampf(pt / 5.5, 0.0, 1.0))
			inp["jib_sheet"] = inp["sheet"]; inp["crew_hike_z"] = loef_s * 0.50
			var f3 := phys.get_forward_xz()
			var rel_ang := rad_to_deg(acos(clampf(Vector2(f3.x, f3.z).normalized().dot(to_mob.normalized()), -1.0, 1.0))) if dm > 0.5 else 0.0
			if pt >= 5.5 and (rel_ang >= 90.0 or pt >= 18.0): phase = 3; pt = 0.0; tp = 0; bak_t = 0.0; aan_t = 0.0
		elif phase == 3:
			if tp == 0:
				if cur_twa < 0.0: tp = 1; bak_t = 0.0
				else:
					inp["sheet"] = 0.18; inp["jib_sheet"] = 0.35
					inp["rudder"] = phys.pilot_helm(0.65 if ws <= 3.5 else 0.56); inp["player"] = inp["rudder"]
			elif tp == 1:
				bak_t += DT
				inp["sheet"] = 0.22; inp["jib_sheet"] = 0.15; inp["jib_mode"] = "bak"
				inp["rudder"] = phys.pilot_helm(0.65 if ws <= 3.5 else 0.56); inp["player"] = inp["rudder"]
				if (cur_twa <= -20.0 and bak_t >= 0.6) or bak_t > 6.5: tp = 2; aan_t = 0.0
			else:
				aan_t += DT; inp["rudder"] = 0.0; inp["player"] = 0.0
				inp["sheet"] = 0.22; inp["jib_sheet"] = lerpf(0.42, 0.22, clampf((aan_t - 1.2) / 2.0, 0.0, 1.0))
				inp["crew_hike_z"] = loef_s * 0.40
				if aan_t >= 3.2: phase = 4; pt = 0.0
		else:
			var dir_t := to_mob.normalized() if dm > 0.1 else Vector2.RIGHT
			var lee_sign := 1.0 if cur_twa < 0.0 else -1.0
			var aim := mob_pos + Vector2(-dir_t.y, dir_t.x) * (lee_sign * 0.55)
			var err := wrapf(CourseLoader.dir_to_compass((aim - pos2).normalized()) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.9, -0.50, 0.50)) if dm > 1.2 else 0.0
			inp["player"] = inp["rudder"]; inp["crew_hike_z"] = loef_s * 0.45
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
			if d_now < 1.8 and spd < 0.32:
				break
	return {
		"kind": "mob_opt", "ws": ws, "run_lengths": rl, "brake_start": brk,
		"best_d": best_d, "vPick": best_spd, "tPick": best_t, "maxD": max_d, "loef": loef_ok,
	}


func _run() -> void:
	var cli := Sim.parse_cli_args()
	var worker: int = cli["worker"]; var total: int = cli["total"]
	var jobs := Sim.sort_jobs_by_ws(_build_jobs())
	var world := Sim.create_world()
	var rows: Array = []
	for idx in range(worker, jobs.size(), total):
		var c: Dictionary = jobs[idx]
		var k := str(c["kind"])
		if k == "overstag_fine" or k == "overstag_2bft":
			rows.append(_sim_overstag_fine(world, c))
		elif k == "hogerwal_75" or k == "hogerwal_recover":
			rows.append(_sim_hogerwal(world, c))
		elif k == "lagerwal_turn":
			rows.append(_sim_lagerwal(world, c))
		elif k == "mob_opt":
			rows.append(_sim_mob(world, c))
	Sim.write_jsonl(str(cli["out"]), rows)
	quit(0)
