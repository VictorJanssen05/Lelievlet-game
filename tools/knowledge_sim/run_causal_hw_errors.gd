extends SceneTree
## Gerichte 6-DOF causale simulaties voor de 4 meest gemaakte Hogerwal-fouten (M11):
##   1. Verlijeren NA de overstag (bijsturen bij aanspringen / te lang bak / aan lij / te weinig druk)
##   2. Verlijeren BIJ HET UITVAREN van de lijn (zeilen helemaal los onder kritische snelheid / onrustig sturen / lij)
##   3. Te VROEG overstag (haalt mikpunt niet op 1 slag -> ofwel ver ernaast, ofwel 2e overstag nodig!)
##   4. Te LAAT overstag (voorbij leylijn -> na overstag te ruime lijn naar mikpunt -> te hoge snelheid / botsing!)
## Getest op 2 Bft (3,0 m/s), 3 Bft (5,0 m/s) en 4-5 Bft (7,5 m/s).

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
	return {
		"jetty": {"a": jc - d * 14.0, "b": jc + d * 14.0, "r": CourseLoader.JETTY_WIDTH * 0.5},
		"dir": d, "normal": n, "center": dock_center,
	}


func _build_jobs() -> Array:
	return [
		# --- 3 Bft (5,0 m/s): referentie + alle 4 fouten + deelvarianten ---
		{"id": "hw50_ref_opt",           "ws": 5.0, "tack_t": 4.3, "case": "ref"},
		# Fout 1: Verlijeren NA de overstag
		{"id": "hw50_f1_steer_aanspr",   "ws": 5.0, "tack_t": 4.3, "case": "f1_steer_aanspr"},
		{"id": "hw50_f1_long_bak_lij",   "ws": 5.0, "tack_t": 4.3, "case": "f1_long_bak_lij"},
		{"id": "hw50_f1_volroer_slordig","ws": 5.0, "tack_t": 4.3, "case": "f1_volroer_slordig"},
		# Fout 2: Verlijeren BIJ HET UITVAREN van de lijn
		{"id": "hw50_f2_full_loose_slow","ws": 5.0, "tack_t": 4.3, "case": "f2_full_loose_slow"},
		{"id": "hw50_f2_zigzag_steer",   "ws": 5.0, "tack_t": 4.3, "case": "f2_zigzag_steer"},
		{"id": "hw50_f2_lij_sliplijn",   "ws": 5.0, "tack_t": 4.3, "case": "f2_lij_sliplijn"},
		# Fout 3: Te VROEG overstag (op 1,2s / 2,0s -> 1 slag haalt het niet, of 2e overstag nodig!)
		{"id": "hw50_f3_early_1slag",    "ws": 5.0, "tack_t": 1.2, "case": "f3_early_1slag"},
		{"id": "hw50_f3_early_2tacks",   "ws": 5.0, "tack_t": 1.2, "case": "f3_early_2tacks"},
		# Fout 4: Te LAAT overstag (doorvaren tot 8,5s -> moet ruim naar mikpunt sturen -> hoge snelheid!)
		{"id": "hw50_f4_late_75_tight",  "ws": 5.0, "tack_t": 8.5, "case": "f4_late_aim_tight"},
		{"id": "hw50_f4_late_75_kill",   "ws": 5.0, "tack_t": 8.5, "case": "f4_late_aim_kill"},
		{"id": "hw50_f4_late_11s_crash", "ws": 5.0, "tack_t": 11.0,"case": "f4_late_aim_tight"},

		# --- 2 Bft (3,0 m/s): kernvergelijking alle 4 fouten ---
		{"id": "hw30_ref_opt",           "ws": 3.0, "tack_t": 4.3, "case": "ref"},
		{"id": "hw30_f1_volroer_slordig","ws": 3.0, "tack_t": 4.3, "case": "f1_volroer_slordig"},
		{"id": "hw30_f2_full_loose_slow","ws": 3.0, "tack_t": 4.3, "case": "f2_full_loose_slow"},
		{"id": "hw30_f3_early_1slag",    "ws": 3.0, "tack_t": 1.2, "case": "f3_early_1slag"},
		{"id": "hw30_f4_late_crash",     "ws": 3.0, "tack_t": 9.5, "case": "f4_late_aim_tight"},

		# --- 4-5 Bft (7,5 m/s): kernvergelijking alle 4 fouten ---
		{"id": "hw75_ref_opt",           "ws": 7.5, "tack_t": 4.3, "case": "ref"},
		{"id": "hw75_f1_volroer_slordig","ws": 7.5, "tack_t": 4.3, "case": "f1_volroer_slordig"},
		{"id": "hw75_f2_full_loose_slow","ws": 7.5, "tack_t": 4.3, "case": "f2_full_loose_slow"},
		{"id": "hw75_f3_early_1slag",    "ws": 7.5, "tack_t": 1.2, "case": "f3_early_1slag"},
		{"id": "hw75_f4_late_crash",     "ws": 7.5, "tack_t": 8.0, "case": "f4_late_aim_tight"},
	]


func _run_case(world: Dictionary, c: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]; var lake: LakeData = world["lake"]; var phys: BoatPhysics = world["phys"]
	var ws := float(c["ws"]); var wf_rad := deg_to_rad(225.0)
	var tack_t := float(c["tack_t"]); var cname := str(c["case"])
	var u0 := 1.25 if ws <= 3.5 else (1.60 if ws <= 6.0 else 1.88)
	Sim.setup_boat(world, ws, 225.0, 50.0, u0, 0.22, 0.22)
	var off_scale := 0.88 if ws <= 3.5 else (1.0 if ws <= 6.0 else 1.14)
	var dock_center := Vector2(lake.oefen_punt.x, lake.oefen_punt.y) + Vector2(-15.08, 15.50) * off_scale
	var j := _make_hw_jetty(dock_center, wf_rad)
	phys.obstacles = [j["jetty"]]
	_imp = 0; _imp_spd = 0.0
	var cb := func(spd: float, _k: String, _p: Vector2): _imp += 1; _imp_spd = maxf(_imp_spd, spd)
	phys.impact.connect(cb)
	var clr := DockClearance.new()

	var stage := 0 # 0=wegvaren, 1=overstag1, 2=sliplijn, 3=extra slag(voor 2e overstag), 4=overstag2, 5=sliplijn2
	var tp := 0; var bak_t := 0.0; var aan_t := 0.0; var stage_t := 0.0
	var tack_done_t := -1.0; var tack_count := 0
	var post_tack_lee_sum := 0.0; var post_tack_lee_n := 0
	var post_tack_min_u := 99.0
	var slip_lee_sum := 0.0; var slip_lee_n := 0
	var slip_twa_sum := 0.0; var slip_twa_max := 0.0; var slip_twa_n := 0
	var slip_max_spd := 0.0; var slip_min_spd := 99.0
	var t := 0.0; var max_t := 48.0 if cname == "f3_early_2tacks" else 38.0

	while t < max_t:
		var inp := DemoAutopilot.default_input(); inp["auto_hike"] = false
		var cur_twa := Sim.signed_twa_deg(phys, env)
		var loef_s := 1.0 if cur_twa >= 0.0 else -1.0
		var pos2 := Vector2(phys.pos.x, phys.pos.z)
		var to_mark := dock_center - pos2
		var dist_mark := to_mark.length()
		stage_t += DT

		if stage == 0:
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(50.0), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
			inp["player"] = inp["rudder"]; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22
			inp["crew_hike_z"] = loef_s * 0.35
			if t >= tack_t:
				stage = 1; tp = 0; bak_t = 0.0; aan_t = 0.0; stage_t = 0.0
		elif stage == 1:
			var vol := cname == "f1_volroer_slordig"
			var long_b := cname == "f1_long_bak_lij" or vol
			var lij_t := cname == "f1_long_bak_lij"
			if tp == 0:
				if cur_twa < 0.0: tp = 1; bak_t = 0.0
				else:
					inp["sheet"] = 0.16; inp["jib_sheet"] = 0.32
					var r_val := 0.98 if vol else 0.56
					inp["rudder"] = phys.pilot_helm(r_val); inp["player"] = inp["rudder"]
					inp["crew_hike_z"] = (-loef_s * 0.85) if lij_t else (loef_s * 0.35)
			elif tp == 1:
				bak_t += DT; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.14; inp["jib_mode"] = "bak"
				var r_val := 0.98 if vol else 0.55
				inp["rudder"] = phys.pilot_helm(r_val); inp["player"] = inp["rudder"]
				inp["crew_hike_z"] = (-loef_s * 0.85) if lij_t else 0.0
				var bak_end := -38.0 if long_b else -18.0
				if (cur_twa <= bak_end and bak_t >= (1.6 if long_b else 0.6)) or bak_t > 6.5:
					tp = 2; aan_t = 0.0; tack_done_t = t; tack_count += 1
			else:
				aan_t += DT
				if cname == "f1_steer_aanspr":
					# Te vroeg hard bijsturen + fok meteen strak tijdens aanspringen!
					inp["rudder"] = phys.pilot_helm(-0.78 if aan_t < 1.6 else 0.65)
					inp["player"] = inp["rudder"]
					inp["sheet"] = 0.12; inp["jib_sheet"] = 0.12
					inp["crew_hike_z"] = -loef_s * 0.65
				else:
					inp["rudder"] = 0.0; inp["player"] = 0.0
					inp["sheet"] = 0.22
					inp["jib_sheet"] = 0.14 if long_b else lerpf(0.42, 0.22, clampf((aan_t - 1.2) / 2.0, 0.0, 1.0))
					inp["crew_hike_z"] = (-loef_s * 0.85) if lij_t else (loef_s * 0.35)
					inp["crew_trim_x"] = -0.15 if ws >= 7.0 else 0.0
				if aan_t >= 3.2:
					stage = 3 if cname == "f3_early_2tacks" else 2
					stage_t = 0.0
		elif stage == 3:
			# Te vroeg overstag -> merkt dat hij het niet haalt, vaart 4.5s kort weg en maakt 2e overstag!
			if stage_t < 2.2:
				# Korte stukje op -50° -> ziet dat mikpunt ver bovenwinds ligt -> keert terug op +50°!
				var err := wrapf(fposmod(env.wind_from - deg_to_rad(-50.0), TAU) - phys.get_compass_heading(), -PI, PI)
				inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
				inp["player"] = inp["rudder"]; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22
			elif stage_t < 8.5:
				# Overstag terug naar +50° om hoogte te winnen
				if cur_twa <= 5.0:
					inp["rudder"] = phys.pilot_helm(-0.62); inp["player"] = inp["rudder"]
					inp["sheet"] = 0.20; inp["jib_sheet"] = 0.20
				else:
					if tack_count == 1:
						tack_count = 2
					var err := wrapf(fposmod(env.wind_from - deg_to_rad(50.0), TAU) - phys.get_compass_heading(), -PI, PI)
					inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
					inp["player"] = inp["rudder"]; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22
					inp["crew_hike_z"] = loef_s * 0.35
			else:
				stage = 4; tp = 0; bak_t = 0.0; aan_t = 0.0; stage_t = 0.0
		elif stage == 4:
			# 3e wending (terug naar sliplijn richting steiger)
			if tp == 0:
				if cur_twa < 0.0: tp = 1; bak_t = 0.0
				else:
					inp["sheet"] = 0.16; inp["jib_sheet"] = 0.32
					inp["rudder"] = phys.pilot_helm(0.58); inp["player"] = inp["rudder"]
			elif tp == 1:
				bak_t += DT; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.15; inp["jib_mode"] = "bak"
				inp["rudder"] = phys.pilot_helm(0.58); inp["player"] = inp["rudder"]
				if (cur_twa <= -18.0 and bak_t >= 0.6) or bak_t > 6.0:
					tp = 2; aan_t = 0.0; tack_count += 1; tack_done_t = t
			else:
				aan_t += DT; inp["rudder"] = 0.0; inp["player"] = 0.0
				inp["sheet"] = 0.22; inp["jib_sheet"] = lerpf(0.42, 0.22, clampf((aan_t - 1.2) / 2.0, 0.0, 1.0))
				if aan_t >= 2.8: stage = 2; stage_t = 0.0
		else:
			# Sliplijn (stage == 2)
			var frac := clampf(stage_t / 19.0, 0.0, 1.0)
			var tgt_twa := lerpf(-50.0, -24.0, frac)
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(tgt_twa), TAU) - phys.get_compass_heading(), -PI, PI)
			if cname.begins_with("f4_late_aim"):
				# Na te late overstag stuurt de zeiler direct op het mikpunt af -> dat dwingt een RUIME koers af!
				var bear := CourseLoader.dir_to_compass(to_mark.normalized()) if dist_mark > 0.5 else phys.get_compass_heading()
				err = wrapf(bear - phys.get_compass_heading(), -PI, PI)
			elif cname == "f2_zigzag_steer":
				# Onrustig heen en weer sturen op de sliplijn
				var zig := deg_to_rad(18.0 * sin(stage_t * 2.1))
				err = wrapf(fposmod(env.wind_from - deg_to_rad(tgt_twa) + zig, TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.75, 0.75))
			inp["player"] = inp["rudder"]

			if cname == "f2_full_loose_slow":
				# Zeilen te vroeg helemaal los (100% gevierd) -> boot valt onder kritische snelheid en verlijert!
				inp["sheet"] = 1.00; inp["jib_sheet"] = 1.00
			elif cname == "f4_late_aim_tight":
				inp["sheet"] = 0.30; inp["jib_sheet"] = 0.30
			elif cname == "f4_late_aim_kill":
				inp["sheet"] = lerpf(0.40, 0.96, clampf((12.0 - dist_mark) / 10.0, 0.0, 1.0))
				inp["jib_sheet"] = inp["sheet"]
			else:
				var s_end := 0.55 if ws >= 7.0 else 1.00
				inp["sheet"] = lerpf(0.35 if ws >= 7.0 else 0.25, s_end, frac)
				inp["jib_sheet"] = inp["sheet"]

			if cname == "f2_lij_sliplijn":
				inp["crew_hike_z"] = -loef_s * 0.85
			else:
				inp["crew_hike_z"] = loef_s * 0.35
				inp["crew_trim_x"] = -0.15 if ws >= 7.0 else 0.0

		phys.step(inp, env, lake, DT); env.sim_time += DT; t += DT
		var f3 := phys.get_forward_xz(); var vw := Sim.vel_world_xz(phys)
		var spd := vw.length()
		var lee := Sim.leeway_deg(phys)
		if tack_done_t >= 0.0 and t <= tack_done_t + 5.0:
			post_tack_lee_sum += lee; post_tack_lee_n += 1
			post_tack_min_u = minf(post_tack_min_u, spd)
		if stage == 2:
			slip_lee_sum += lee; slip_lee_n += 1
			slip_twa_sum += absf(cur_twa); slip_twa_max = maxf(slip_twa_max, absf(cur_twa)); slip_twa_n += 1
			slip_max_spd = maxf(slip_max_spd, spd); slip_min_spd = minf(slip_min_spd, spd)
		clr.update(Vector2(phys.pos.x, phys.pos.z), Vector2(f3.x, f3.z).normalized(), vw, j["jetty"], j["normal"], j["dir"], t)
		if _imp > 0 and cname.begins_with("f4_late"):
			break
	phys.impact.disconnect(cb)
	var sm := clr.summary()
	return {
		"id": c["id"], "ws": ws, "case": cname, "tacks": tack_count,
		"imp": _imp, "imp_spd": _imp_spd,
		"endC": float(sm["clearance_m"]), "vEnd": float(sm["speed_ms"]), "vnEnd": float(sm["normal_speed_ms"]),
		"latErr": absf((clr.last_closest_hull_pt - dock_center).dot(j["dir"])),
		"ang": float(sm["angle_to_dock_deg"]),
		"ptLee": post_tack_lee_sum / maxf(1.0, float(post_tack_lee_n)),
		"ptMinU": 0.0 if post_tack_min_u > 50.0 else post_tack_min_u,
		"slipLee": slip_lee_sum / maxf(1.0, float(slip_lee_n)),
		"slipTwaAvg": slip_twa_sum / maxf(1.0, float(slip_twa_n)),
		"slipTwaMax": slip_twa_max,
		"slipMaxSpd": slip_max_spd,
		"slipMinSpd": 0.0 if slip_min_spd > 50.0 else slip_min_spd,
	}


func _run() -> void:
	var cli := Sim.parse_cli_args()
	var worker: int = cli["worker"]; var total: int = cli["total"]
	var jobs := _build_jobs()
	var world := Sim.create_world()
	var rows: Array = []
	for idx in range(worker, jobs.size(), total):
		rows.append(_run_case(world, jobs[idx]))
	Sim.write_jsonl(str(cli["out"]), rows)
	quit(0)
