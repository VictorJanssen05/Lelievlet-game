extends SceneTree
## Gerichte 6-DOF causale simulaties voor de 3 meest gemaakte Lagerwal-fouten (M12):
##   1. Al UIT DE WIND draaien tijdens grootzeil laten zakken (fok strak / al afvallen naar 45-85° terwijl grootzeil nog zakt!)
##   2. Niet BOVEN het mikpunt beginnen (te vroeg of te laat indraaien langs de steiger -> komt ver naast mikpunt uit!)
##   3. Opdraai VERPESTEN:
##        - te laat opdraaien (3-4 m) -> haaks en hard in steiger
##        - te vroeg opdraaien (12-13 m) -> waait haaks terug op steiger
##        - half roer (45%) -> te weinig remwerking, nog scheef & te hard
##        - te ver doordraaien (roer niet recht zetten) -> boeg draait door voorbij parallel!
## Getest op 2 Bft (3,0 m/s), 3 Bft (5,0 m/s) en 4-5 Bft (7,5 m/s).

const Sim := preload("res://tools/knowledge_sim/sim_common.gd")
const DT := Sim.DT

var _imp := 0
var _imp_spd := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _make_lw_jetty(dock_center: Vector2, wf_rad: float) -> Dictionary:
	var wv := Vector2(-sin(wf_rad), cos(wf_rad))
	var d := Vector2(-wv.y, wv.x).normalized()
	var n := -wv.normalized()
	var jc := dock_center - n * (CourseLoader.JETTY_WIDTH * 0.5)
	return {
		"jetty": {"a": jc - d * 18.0, "b": jc + d * 18.0, "r": CourseLoader.JETTY_WIDTH * 0.5},
		"dir": d, "normal": n, "center": dock_center,
	}


func _build_jobs() -> Array:
	return [
		# --- 3 Bft (5,0 m/s): referentie + alle 3 fouten + opdraai-varianten ---
		{"id": "lw50_ref_opt",          "ws": 5.0, "case": "ref",            "start_along_off": 0.0,  "turn_d": 8.2, "turn_r": 1.00},
		# Fout 1: Al uit de wind draaien tijdens grootzeil strijken (bv. fok niet los / al afvallen naar 55° / 85°)
		{"id": "lw50_f1_fall_off_55",   "ws": 5.0, "case": "f1_fall_off_55", "start_along_off": 0.0,  "turn_d": 8.2, "turn_r": 1.00},
		{"id": "lw50_f1_fall_off_85",   "ws": 5.0, "case": "f1_fall_off_85", "start_along_off": 0.0,  "turn_d": 8.2, "turn_r": 1.00},
		{"id": "lw50_f1_jib_tight_drop","ws": 5.0, "case": "f1_jib_tight",   "start_along_off": 0.0,  "turn_d": 8.2, "turn_r": 1.00},
		# Fout 2: Niet boven mikpunt manoeuvre beginnen (-10m te vroeg / +10m te laat langs de steiger!)
		{"id": "lw50_f2_start_early10m","ws": 5.0, "case": "ref",            "start_along_off": -10.0,"turn_d": 8.2, "turn_r": 1.00},
		{"id": "lw50_f2_start_late10m", "ws": 5.0, "case": "ref",            "start_along_off": 10.0, "turn_d": 8.2, "turn_r": 1.00},
		# Fout 3: Opdraai verpesten
		{"id": "lw50_f3_turn_late_3m",  "ws": 5.0, "case": "ref",            "start_along_off": 0.0,  "turn_d": 3.2, "turn_r": 1.00},
		{"id": "lw50_f3_turn_early_13m","ws": 5.0, "case": "ref",            "start_along_off": 0.0,  "turn_d": 13.0,"turn_r": 1.00},
		{"id": "lw50_f3_turn_half_rud", "ws": 5.0, "case": "ref",            "start_along_off": 0.0,  "turn_d": 8.2, "turn_r": 0.45},
		{"id": "lw50_f3_turn_overturn", "ws": 5.0, "case": "f3_overturn",    "start_along_off": 0.0,  "turn_d": 8.2, "turn_r": 1.00},

		# --- 2 Bft (3,0 m/s) ---
		{"id": "lw30_ref_opt",          "ws": 3.0, "case": "ref",            "start_along_off": 0.0,  "turn_d": 6.0, "turn_r": 1.00},
		{"id": "lw30_f1_fall_off_70",   "ws": 3.0, "case": "f1_fall_off_85", "start_along_off": 0.0,  "turn_d": 6.0, "turn_r": 1.00},
		{"id": "lw30_f2_start_late10m", "ws": 3.0, "case": "ref",            "start_along_off": 10.0, "turn_d": 6.0, "turn_r": 1.00},
		{"id": "lw30_f3_turn_late_2m",  "ws": 3.0, "case": "ref",            "start_along_off": 0.0,  "turn_d": 2.2, "turn_r": 1.00},

		# --- 4-5 Bft (7,5 m/s) ---
		{"id": "lw75_ref_opt",          "ws": 7.5, "case": "ref",            "start_along_off": 0.0,  "turn_d": 8.8, "turn_r": 1.00},
		{"id": "lw75_f1_fall_off_85",   "ws": 7.5, "case": "f1_fall_off_85", "start_along_off": 0.0,  "turn_d": 8.8, "turn_r": 1.00},
		{"id": "lw75_f2_start_early10m","ws": 7.5, "case": "ref",            "start_along_off": -10.0,"turn_d": 8.8, "turn_r": 1.00},
		{"id": "lw75_f3_turn_overturn", "ws": 7.5, "case": "f3_overturn",    "start_along_off": 0.0,  "turn_d": 8.8, "turn_r": 1.00},
	]


func _run_case(world: Dictionary, c: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]; var lake: LakeData = world["lake"]; var phys: BoatPhysics = world["phys"]
	var ws := float(c["ws"]); var wf_rad := deg_to_rad(225.0)
	var cname := str(c["case"]); var al_off := float(c["start_along_off"])
	var td := float(c["turn_d"]); var tr := float(c["turn_r"])
	var wv := Vector2(-sin(wf_rad), cos(wf_rad))
	var d_vec := Vector2(-wv.y, wv.x).normalized()
	var n_vec := -wv.normalized()
	var sd := 14.5 if ws <= 3.5 else (19.0 if ws <= 6.0 else 23.0)
	var u0 := 1.45 if ws <= 3.5 else (1.80 if ws <= 6.0 else 2.15)
	Sim.setup_boat(world, ws, 225.0, 90.0, u0, 0.48, 0.48)
	# Mikpunt ligt recht benedenwinds van het punt waar de optimale manoeuvre indraait (~11m langs d_vec).
	var ref_turn_along := 9.0 if ws <= 3.5 else (13.0 if ws <= 6.0 else 15.5)
	var dock_center := Vector2(phys.pos.x, phys.pos.z) + wv * sd + d_vec * ref_turn_along
	# Verschuif startpunt langs de steiger als Fout 2 (niet boven mikpunt beginnen)
	phys.pos.x += d_vec.x * al_off
	phys.pos.z += d_vec.y * al_off

	var j := _make_lw_jetty(dock_center, wf_rad)
	phys.obstacles = [j["jetty"]]
	_imp = 0; _imp_spd = 0.0
	var cb := func(spd: float, _k: String, _p: Vector2): _imp += 1; _imp_spd = maxf(_imp_spd, spd)
	phys.impact.connect(cb)
	var clr := DockClearance.new()

	var phase := 0; var pt := 0.0; var bak_done := false; var arrived := false
	var arr_spd := 0.0; var arr_vn := 0.0; var arr_par := 90.0; var arr_along := 0.0
	var drop_max_twa := 0.0; var drop_dist_loss := 0.0; var drop_start_n := 0.0
	var drop_start_along := 0.0
	var t := 0.0
	while t < 95.0:
		var inp := DemoAutopilot.default_input(); inp["auto_hike"] = false
		var cur_twa := Sim.signed_twa_deg(phys, env)
		var pos2 := Vector2(phys.pos.x, phys.pos.z)
		var dist_n := (pos2 - dock_center).dot(n_vec)
		var along_now := (pos2 - dock_center).dot(d_vec)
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
			if absf(cur_twa) <= 16.0 or pt >= 5.5:
				phase = 2; pt = 0.0; drop_start_n = dist_n; drop_start_along = along_now
		elif phase == 2:
			# Grootzeil strijken (8 s) & oprollen (5 s)
			inp["sheet"] = 0.0
			inp["main_hoist"] = clampf(1.0 - pt / 8.0, 0.0, 1.0)
			inp["main_roll"] = clampf((pt - 8.0) / 5.0, 0.0, 1.0)
			if cname == "f1_fall_off_55":
				# Draait al tijdens grootzeil strijken uit de wind naar 55°!
				var err := wrapf(fposmod(env.wind_from - deg_to_rad(55.0), TAU) - phys.get_compass_heading(), -PI, PI)
				inp["rudder"] = phys.pilot_helm(clampf(err * 2.0 + phys.r * 1.2, -0.85, 0.85))
				inp["player"] = inp["rudder"]; inp["jib_sheet"] = 0.35
			elif cname == "f1_fall_off_85":
				# Draait al tijdens grootzeil strijken helemaal uit de wind naar halve wind 85°!
				var err := wrapf(fposmod(env.wind_from - deg_to_rad(85.0), TAU) - phys.get_compass_heading(), -PI, PI)
				inp["rudder"] = phys.pilot_helm(clampf(err * 2.0 + phys.r * 1.2, -0.85, 0.85))
				inp["player"] = inp["rudder"]; inp["jib_sheet"] = 0.45
			elif cname == "f1_jib_tight":
				# Fok blijft strak (25%) tijdens strijken -> trekt boeg uit de wind!
				inp["rudder"] = 0.0; inp["player"] = 0.0; inp["jib_sheet"] = 0.22
			else:
				var err := wrapf(fposmod(env.wind_from - deg_to_rad(10.0), TAU) - phys.get_compass_heading(), -PI, PI)
				inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.85, 0.85))
				inp["player"] = inp["rudder"]; inp["jib_sheet"] = 1.0
			if pt <= 8.0:
				drop_max_twa = maxf(drop_max_twa, absf(cur_twa))
			if pt >= 13.0:
				drop_dist_loss = drop_start_n - dist_n
				phase = 3; pt = 0.0; bak_done = false
		elif phase == 3:
			inp["main_hoist"] = 0.0; inp["sheet"] = 0.0; inp["main_roll"] = 1.0
			if not bak_done and absf(cur_twa) >= 112.0: bak_done = true
			if not bak_done:
				inp["jib_mode"] = "bak"; inp["jib_sheet"] = 0.16; inp["rudder"] = -1.0; inp["player"] = -1.0
			else:
				inp["jib_mode"] = "normal"; inp["jib_sheet"] = 0.50
				var err := wrapf(fposmod(env.wind_from - PI, TAU) - phys.get_compass_heading(), -PI, PI)
				inp["rudder"] = phys.pilot_helm(clampf(err * 1.2 + phys.r * 1.8, -0.35, 0.35)); inp["player"] = inp["rudder"]
			var jib_drop_n := 11.5 if ws <= 3.5 else (15.5 if ws <= 6.0 else 16.5)
			if (bak_done and dist_n <= jib_drop_n) or pt > 28.0: phase = 4; pt = 0.0
		elif phase == 4:
			inp["main_hoist"] = 0.0; inp["sheet"] = 0.0; inp["main_roll"] = 1.0
			inp["jib_hoist"] = 0.0; inp["jib_sheet"] = 1.0; inp["jib_roll"] = clampf((pt - 2.0) / 3.0, 0.0, 1.0)
			var err := wrapf(fposmod(env.wind_from - PI, TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 1.0 + phys.r * 1.6, -0.30, 0.30)); inp["player"] = inp["rudder"]
			if dist_n <= td or pt > 24.0: phase = 5; pt = 0.0
		else:
			inp["main_hoist"] = 0.0; inp["sheet"] = 0.0; inp["main_roll"] = 1.0
			inp["jib_hoist"] = 0.0; inp["jib_roll"] = 1.0
			var err_par := wrapf(fposmod(env.wind_from - deg_to_rad(90.0), TAU) - phys.get_compass_heading(), -PI, PI)
			if cname == "f3_overturn":
				# Vergeet roer recht te zetten -> draait voorbij parallel de wind in!
				inp["rudder"] = 1.0; inp["player"] = 1.0
			elif absf(err_par) > deg_to_rad(6.0) and pt < 16.0:
				inp["rudder"] = tr; inp["player"] = tr
			else:
				inp["rudder"] = phys.pilot_helm(clampf(err_par * 1.4 + phys.r * 1.6, -0.45, 0.45)); inp["player"] = inp["rudder"]

		phys.step(inp, env, lake, DT); env.sim_time += DT; t += DT
		var f3 := phys.get_forward_xz(); var vw := Sim.vel_world_xz(phys)
		clr.update(Vector2(phys.pos.x, phys.pos.z), Vector2(f3.x, f3.z).normalized(), vw, j["jetty"], n_vec, d_vec, t)
		if (phase >= 4 and clr.last_clearance_m <= 0.35) or _imp > 0:
			arrived = true; arr_spd = vw.length(); arr_vn = maxf(0.0, -vw.dot(n_vec))
			arr_par = absf(absf(Sim.signed_twa_deg(phys, env)) - 90.0)
			arr_along = (clr.last_closest_hull_pt - dock_center).dot(d_vec)
			break
	phys.impact.disconnect(cb)
	var sm := clr.summary()
	return {
		"id": c["id"], "ws": ws, "case": cname, "imp": _imp, "imp_spd": _imp_spd,
		"vArr": arr_spd if arrived else float(sm["speed_ms"]),
		"vnArr": arr_vn if arrived else float(sm["normal_speed_ms"]),
		"parErr": arr_par,
		"endC": float(sm["clearance_m"]),
		"alongErr": absf(arr_along) if arrived else absf((clr.last_closest_hull_pt - dock_center).dot(d_vec)),
		"dropMaxTwa": drop_max_twa,
		"dropDistLoss": drop_dist_loss,
		"dropStartAlong": drop_start_along,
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
