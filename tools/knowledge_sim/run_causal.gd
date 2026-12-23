extends SceneTree
## Gerichte causale 6-DOF simulaties: meet exact wat de ONDERLIGGENDE oorzaak oplevert
## als je die ene fout repareert (Δ mikpunt, Δ snelheid, Δ impact, Δ hoek, Δ verlijeren).
## Bevat o.a. het exacte scenario uit Filmpjes/opname1.mp4 (geen overstag, afvallen naar -100°,
## late opschieter, zeilen op 42/50%) en het "7 km/u tegen de steiger"-scenario.

const Sim := preload("res://tools/knowledge_sim/sim_common.gd")
const DT := Sim.DT

var _imp := 0
var _imp_spd := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _make_hoger_jetty(dock_center: Vector2, wf_rad: float) -> Dictionary:
	var wv := Vector2(-sin(wf_rad), cos(wf_rad))
	var d := Vector2(-wv.y, wv.x).normalized()
	var n := wv.normalized()
	var jc := dock_center - n * (CourseLoader.JETTY_WIDTH * 0.5)
	return {"jetty": {"a": jc - d * 14.0, "b": jc + d * 14.0, "r": CourseLoader.JETTY_WIDTH * 0.5}, "dir": d, "normal": n, "center": dock_center}


func _make_lager_jetty(dock_center: Vector2, wf_rad: float) -> Dictionary:
	var wv := Vector2(-sin(wf_rad), cos(wf_rad))
	var d := Vector2(-wv.y, wv.x).normalized()
	var n := -wv.normalized()
	var jc := dock_center - n * (CourseLoader.JETTY_WIDTH * 0.5)
	return {"jetty": {"a": jc - d * 18.0, "b": jc + d * 18.0, "r": CourseLoader.JETTY_WIDTH * 0.5}, "dir": d, "normal": n, "center": dock_center}


func _build_jobs() -> Array:
	return [
		# --- HOGERWAL: vergelijk referentie vs elk geïsoleerd onderliggend foutpatroon ---
		{"id": "hw_ref_opt",           "kind": "hw", "ws": 4.8, "mode": "opt"},
		{"id": "hw_opname1_chain",     "kind": "hw", "ws": 4.8, "mode": "opname1"},         # geen overstag + afvallen -100° + late opschieter + zeilen 42/50%
		{"id": "hw_opname1_fix_course","kind": "hw", "ws": 4.8, "mode": "opname1_kill"},    # zelfde slechte koers, alleen zeilen killen -> bewijst dat koers de hoofdoorzaak is!
		{"id": "hw_ram_sheets_tight",  "kind": "hw", "ws": 4.8, "mode": "tight_sheets"},    # wel goede lijn, maar zeilen strak (22%) -> meet Δ snelheid!
		{"id": "hw_ram_broad_tight",   "kind": "hw", "ws": 4.8, "mode": "broad_tight"},     # halve/ruime wind (-90°) + strakke zeilen -> "7 km/u inrammen"!
		{"id": "hw_broad_kill",        "kind": "hw", "ws": 4.8, "mode": "broad_kill"},      # halve wind (-90°) + WEL killen
		{"id": "hw_no_tack_close",     "kind": "hw", "ws": 4.8, "mode": "no_tack_close"},   # geen overstag, wel netjes aan de wind
		{"id": "hw_bad_tack_volroer",  "kind": "hw", "ws": 4.8, "mode": "bad_tack_rud"},    # overstag met 100% roer + lang bak (-38°)
		{"id": "hw_bad_tack_lij",      "kind": "hw", "ws": 4.8, "mode": "bad_tack_lij"},    # overstag + sliplijn aan lij (-0,85)
		{"id": "hw_bad_trim_voor",     "kind": "hw", "ws": 4.8, "mode": "trim_voor"},       # gewicht voorin (+0,70)
		{"id": "hw_zwaard_op",         "kind": "hw", "ws": 4.8, "mode": "board_up"},        # zwaard omhoog (0,0)
		{"id": "hw_early_dump",        "kind": "hw", "ws": 4.8, "mode": "early_dump"},      # zeilen te vroeg los (0,95)
		{"id": "hw_wide_end_gust",     "kind": "hw", "ws": 4.8, "mode": "wide_gust"},       # eindhoek -44° + +45% zijvlaag
		{"id": "hw_sharp_end_gust",    "kind": "hw", "ws": 4.8, "mode": "sharp_gust"},      # eindhoek -24° + +45% zijvlaag

		# --- LAGERWAL: onderliggende oorzaken voor hard aankomen vs scheef liggen ---
		{"id": "lw_ref_opt",           "kind": "lw", "ws": 5.0, "mode": "opt"},
		{"id": "lw_main_up",           "kind": "lw", "ws": 5.0, "mode": "main_up"},         # grootzeil niet gestreken!
		{"id": "lw_jib_up",            "kind": "lw", "ws": 5.0, "mode": "jib_up"},          # fok niet gestreken!
		{"id": "lw_turn_late_3m",      "kind": "lw", "ws": 5.0, "mode": "turn_3m"},         # te laat opdraaien (3 m)
		{"id": "lw_turn_half_rud",     "kind": "lw", "ws": 5.0, "mode": "turn_half"},       # opdraaien met 45% roer
		{"id": "lw_turn_early_12m",    "kind": "lw", "ws": 5.0, "mode": "turn_12m"},        # te vroeg opdraaien (12 m)
		{"id": "lw_too_close_10m",     "kind": "lw", "ws": 5.0, "mode": "close_10m"},       # te krap gestart (10 m)
		{"id": "lw_no_turn",           "kind": "lw", "ws": 5.0, "mode": "no_turn"},         # helemaal niet opdraaien (0% roer)
	]


func _run_hw(world: Dictionary, cfg: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]; var lake: LakeData = world["lake"]; var phys: BoatPhysics = world["phys"]
	var ws := float(cfg["ws"]); var mode := str(cfg["mode"])
	var wf_rad := deg_to_rad(225.0)
	var start_twa := -18.0 if mode.begins_with("opname1") or mode == "no_tack_close" else 50.0
	Sim.setup_boat(world, ws, 225.0, start_twa, 1.3 if start_twa < 0.0 else 1.6, 0.22, 0.22)
	var dock_center := Vector2(lake.oefen_punt.x, lake.oefen_punt.y) + Vector2(-15.08, 15.50)
	var j := _make_hoger_jetty(dock_center, wf_rad)
	phys.obstacles = [j["jetty"]]
	_imp = 0; _imp_spd = 0.0
	var cb := func(spd: float, _k: String, _p: Vector2): _imp += 1; _imp_spd = maxf(_imp_spd, spd)
	phys.impact.connect(cb)
	var clr := DockClearance.new()
	var tp := 0; var bak_t := 0.0; var aan_t := 0.0; var err_i := 0.0
	var max_spd := 0.0; var max_abs_twa := 0.0
	var t := 0.0
	var max_t := 40.0 if mode.begins_with("opname1") else 36.3
	while t < max_t:
		if mode.ends_with("gust"):
			Sim.apply_targeted_gust(env, ws, wf_rad, t, 31.3, 5.0, 0.45, 0.0)
		var inp := DemoAutopilot.default_input(); inp["auto_hike"] = false
		inp["board"] = 0.0 if mode == "board_up" else 1.0
		var cur_twa := Sim.signed_twa_deg(phys, env)
		var loef_s := 1.0 if cur_twa >= 0.0 else -1.0

		if mode == "opname1" or mode == "opname1_kill":
			# Exact opname1.mp4 patroon: afvallen naar -100° (halve wind!), doorvaren, late opschieter naar -18°!
			var tgt_twa := -100.0 if t < 15.5 else -18.0
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(tgt_twa), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.3 + phys.r * 1.4, -0.85, 0.85))
			inp["player"] = inp["rudder"]
			if mode == "opname1":
				inp["sheet"] = 0.58 if t < 16.0 else 0.50
				inp["jib_sheet"] = 0.50
			else:
				inp["sheet"] = 0.58 if t < 16.0 else 0.96
				inp["jib_sheet"] = 0.50 if t < 16.0 else 0.98
			inp["crew_hike_z"] = loef_s * 0.25
		elif mode == "broad_tight" or mode == "broad_kill":
			# Aanvaren op halve/ruime wind (-90°) recht op de steiger!
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(-82.0), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.75, 0.75))
			inp["player"] = inp["rudder"]
			inp["sheet"] = 0.35 if mode == "broad_tight" else (0.35 if t < 10.0 else 0.98)
			inp["jib_sheet"] = 0.35 if mode == "broad_tight" else (0.35 if t < 10.0 else 0.98)
		elif mode == "no_tack_close":
			var tgt := lerpf(-45.0, -24.0, clampf(t / 30.0, 0.0, 1.0))
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(tgt), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.75, 0.75))
			inp["player"] = inp["rudder"]
			inp["sheet"] = lerpf(0.25, 0.95, clampf(t / 28.0, 0.0, 1.0))
			inp["jib_sheet"] = inp["sheet"]
		else:
			# Standaard hogerwal-flow met 1 geïsoleerde variatie
			if t < 4.3:
				var err := wrapf(fposmod(env.wind_from - deg_to_rad(50.0), TAU) - phys.get_compass_heading(), -PI, PI)
				inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
				inp["player"] = inp["rudder"]; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22
			elif t < 16.3:
				if tp == 0:
					if cur_twa < 0.0: tp = 1; bak_t = 0.0
					else:
						inp["sheet"] = 0.16; inp["jib_sheet"] = 0.32
						inp["rudder"] = phys.pilot_helm(1.0 if mode == "bad_tack_rud" else 0.56); inp["player"] = inp["rudder"]
						inp["crew_hike_z"] = loef_s * (-0.85 if mode == "bad_tack_lij" else 0.25)
				elif tp == 1:
					bak_t += DT
					inp["sheet"] = 0.22; inp["jib_sheet"] = 0.15; inp["jib_mode"] = "bak"
					inp["rudder"] = phys.pilot_helm(1.0 if mode == "bad_tack_rud" else 0.55); inp["player"] = inp["rudder"]
					var bu := -38.0 if mode == "bad_tack_rud" else -18.0
					if (cur_twa <= bu and bak_t >= 0.6) or bak_t > 6.5: tp = 2; aan_t = 0.0
				elif tp == 2:
					aan_t += DT; inp["rudder"] = 0.0; inp["player"] = 0.0; inp["jib_mode"] = "normal"
					inp["sheet"] = 0.22; inp["jib_sheet"] = lerpf(0.42, 0.22, clampf((aan_t - 1.2) / 2.0, 0.0, 1.0))
					inp["crew_hike_z"] = loef_s * (-0.85 if mode == "bad_tack_lij" else 0.35)
					inp["crew_trim_x"] = 0.70 if mode == "trim_voor" else 0.0
					if aan_t >= 3.2: tp = 3; err_i = 0.0
				else:
					var err := wrapf(fposmod(env.wind_from - deg_to_rad(-50.0), TAU) - phys.get_compass_heading(), -PI, PI)
					inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
					inp["player"] = inp["rudder"]; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22
					inp["crew_hike_z"] = loef_s * (-0.85 if mode == "bad_tack_lij" else 0.35)
					inp["crew_trim_x"] = 0.70 if mode == "trim_voor" else 0.0
			else:
				var frac := clampf((t - 16.3) / 20.0, 0.0, 1.0)
				var end_t := -44.0 if mode == "wide_gust" else -24.0
				var tgt := lerpf(-50.0, end_t, frac)
				var err := wrapf(fposmod(env.wind_from - deg_to_rad(tgt), TAU) - phys.get_compass_heading(), -PI, PI)
				inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.7, 0.7))
				inp["player"] = inp["rudder"]
				if mode == "tight_sheets":
					inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22
				elif mode == "early_dump":
					inp["sheet"] = 0.96; inp["jib_sheet"] = 0.98
				else:
					inp["sheet"] = lerpf(0.25, 1.00, frac); inp["jib_sheet"] = lerpf(0.25, 1.00, frac)
				inp["crew_hike_z"] = loef_s * (-0.85 if mode == "bad_tack_lij" else 0.35)
				inp["crew_trim_x"] = 0.70 if mode == "trim_voor" else 0.0

		phys.step(inp, env, lake, DT); env.sim_time += DT; t += DT
		var f3 := phys.get_forward_xz(); var vw := Sim.vel_world_xz(phys)
		max_spd = maxf(max_spd, vw.length())
		if t >= 10.0: max_abs_twa = maxf(max_abs_twa, absf(Sim.signed_twa_deg(phys, env)))
		clr.update(Vector2(phys.pos.x, phys.pos.z), Vector2(f3.x, f3.z).normalized(), vw, j["jetty"], j["normal"], j["dir"], t)
		if _imp > 0 and (mode == "broad_tight" or mode == "tight_sheets" or mode == "opname1"):
			break
	phys.impact.disconnect(cb)
	var sm := clr.summary()
	return {
		"id": cfg["id"], "kind": "hw", "imp": _imp, "imp_spd": _imp_spd,
		"endC": float(sm["clearance_m"]), "vEnd": float(sm["speed_ms"]),
		"vnEnd": float(sm["normal_speed_ms"]),
		"latErr": absf((clr.last_closest_hull_pt - dock_center).dot(j["dir"])),
		"ang": float(sm["angle_to_dock_deg"]),
		"max_spd": max_spd, "max_twa": max_abs_twa,
	}


func _run_lw(world: Dictionary, cfg: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]; var lake: LakeData = world["lake"]; var phys: BoatPhysics = world["phys"]
	var ws := float(cfg["ws"]); var mode := str(cfg["mode"])
	var wf_rad := deg_to_rad(225.0)
	var wv := Vector2(-sin(wf_rad), cos(wf_rad))
	var d_vec := Vector2(-wv.y, wv.x).normalized()
	var n_vec := -wv.normalized()
	var sd := 10.0 if mode == "close_10m" else 18.8
	Sim.setup_boat(world, ws, 225.0, 90.0, 1.80, 0.48, 0.48)
	var dock_center := Vector2(phys.pos.x, phys.pos.z) + wv * sd + d_vec * 18.0
	var j := _make_lager_jetty(dock_center, wf_rad)
	phys.obstacles = [j["jetty"]]
	_imp = 0; _imp_spd = 0.0
	var cb := func(spd: float, _k: String, _p: Vector2): _imp += 1; _imp_spd = maxf(_imp_spd, spd)
	phys.impact.connect(cb)
	var clr := DockClearance.new()
	var phase := 0; var pt := 0.0; var bak_done := false; var arrived := false
	var arr_spd := 0.0; var arr_vn := 0.0; var arr_par := 90.0
	var td := 3.0 if mode == "turn_3m" else (12.0 if mode == "turn_12m" else 8.0)
	var tr := 0.0 if mode == "no_turn" else (0.45 if mode == "turn_half" else 1.0)
	var t := 0.0; var max_t := 95.0
	while t < max_t:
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
			inp["player"] = inp["rudder"]; inp["jib_sheet"] = 1.0
			if mode == "main_up":
				inp["main_hoist"] = 1.0; inp["sheet"] = 0.35
			else:
				inp["sheet"] = 0.0; inp["main_hoist"] = clampf(1.0 - pt / 8.0, 0.0, 1.0); inp["main_roll"] = clampf((pt - 8.0) / 5.0, 0.0, 1.0)
			if pt >= 13.0: phase = 3; pt = 0.0; bak_done = false
		elif phase == 3:
			inp["main_hoist"] = 1.0 if mode == "main_up" else 0.0
			inp["sheet"] = 0.65 if mode == "main_up" else 0.0
			inp["main_roll"] = 0.0 if mode == "main_up" else 1.0
			if not bak_done and absf(cur_twa) >= 112.0: bak_done = true
			if not bak_done:
				inp["jib_mode"] = "bak"; inp["jib_sheet"] = 0.16; inp["rudder"] = -1.0; inp["player"] = -1.0
			else:
				inp["jib_mode"] = "normal"; inp["jib_sheet"] = 0.50
				var err := wrapf(fposmod(env.wind_from - PI, TAU) - phys.get_compass_heading(), -PI, PI)
				inp["rudder"] = phys.pilot_helm(clampf(err * 1.2 + phys.r * 1.8, -0.35, 0.35)); inp["player"] = inp["rudder"]
			if (bak_done and dist_n <= 15.5) or pt > 28.0: phase = 4; pt = 0.0
		elif phase == 4:
			inp["main_hoist"] = 1.0 if mode == "main_up" else 0.0
			inp["sheet"] = 0.65 if mode == "main_up" else 0.0
			inp["main_roll"] = 0.0 if mode == "main_up" else 1.0
			inp["jib_hoist"] = 1.0 if mode == "jib_up" else 0.0
			inp["jib_sheet"] = 0.65 if mode == "jib_up" else 1.0
			inp["jib_roll"] = 0.0 if mode == "jib_up" else clampf((pt - 2.0) / 3.0, 0.0, 1.0)
			var err := wrapf(fposmod(env.wind_from - PI, TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 1.0 + phys.r * 1.6, -0.30, 0.30)); inp["player"] = inp["rudder"]
			if dist_n <= td or pt > 24.0: phase = 5; pt = 0.0
		else:
			inp["main_hoist"] = 1.0 if mode == "main_up" else 0.0
			inp["sheet"] = 0.65 if mode == "main_up" else 0.0
			inp["main_roll"] = 0.0 if mode == "main_up" else 1.0
			inp["jib_hoist"] = 1.0 if mode == "jib_up" else 0.0
			inp["jib_roll"] = 0.0 if mode == "jib_up" else 1.0
			var err_par := wrapf(fposmod(env.wind_from - deg_to_rad(90.0), TAU) - phys.get_compass_heading(), -PI, PI)
			if absf(err_par) > deg_to_rad(6.0) and pt < 16.0:
				inp["rudder"] = tr; inp["player"] = tr
			else:
				inp["rudder"] = phys.pilot_helm(clampf(err_par * 1.4 + phys.r * 1.6, -0.45, 0.45)); inp["player"] = inp["rudder"]
		phys.step(inp, env, lake, DT); env.sim_time += DT; t += DT
		var f3 := phys.get_forward_xz(); var vw := Sim.vel_world_xz(phys)
		clr.update(Vector2(phys.pos.x, phys.pos.z), Vector2(f3.x, f3.z).normalized(), vw, j["jetty"], n_vec, d_vec, t)
		if phase == 5 and not arrived and (clr.last_clearance_m <= 0.35 or _imp > 0):
			arrived = true; arr_spd = vw.length(); arr_vn = maxf(0.0, -vw.dot(n_vec))
			arr_par = absf(absf(Sim.signed_twa_deg(phys, env)) - 90.0)
			break
		if _imp > 0:
			arrived = true; arr_spd = vw.length(); arr_vn = maxf(0.0, -vw.dot(n_vec))
			arr_par = absf(absf(Sim.signed_twa_deg(phys, env)) - 90.0)
			break
	phys.impact.disconnect(cb)
	var sm := clr.summary()
	return {
		"id": cfg["id"], "kind": "lw", "imp": _imp, "imp_spd": _imp_spd,
		"vArr": arr_spd if arrived else float(sm["speed_ms"]),
		"vnArr": arr_vn if arrived else float(sm["normal_speed_ms"]),
		"parErr": arr_par, "endC": float(sm["clearance_m"]),
	}


func _run() -> void:
	var cli := Sim.parse_cli_args()
	var worker: int = cli["worker"]; var total: int = cli["total"]
	var jobs := _build_jobs()
	var world := Sim.create_world()
	var rows: Array = []
	for idx in range(worker, jobs.size(), total):
		var c: Dictionary = jobs[idx]
		rows.append(_run_hw(world, c) if str(c["kind"]) == "hw" else _run_lw(world, c))
	Sim.write_jsonl(str(cli["out"]), rows)
	quit(0)
