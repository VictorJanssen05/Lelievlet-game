extends SceneTree
## Headless 6-DOF Gijp-simulaties voor de Zeilkennisbank.
## Optimalisatie: geen klapgijp (lage piek boom-impuls), lage piek-helling & rol-zwieper,
## koersvast uitkomen (niet oploeven / uit het roer lopen), snelheidsbehoud.

const Sim := preload("res://tools/knowledge_sim/sim_common.gd")
const DT := Sim.DT


func _initialize() -> void:
	_run.call_deferred()


func _base_cfg(ws: float) -> Dictionary:
	return {
		"wind_speed": ws,
		"wind_from_deg": 225.0,
		"start_twa": 135.0,
		"start_u": 1.15 if ws <= 3.5 else (1.55 if ws <= 6.0 else 1.95),
		"pos_x": 0.0,
		"pos_z": 0.0,
		"sim_t0": 0.0,
		"gust_enabled": false,
		"gust_t0": -1.0,
		"gust_dur": 0.0,
		"gust_amp": 0.0,
		"gust_shift": 0.0,
		"gust_ease_early": 0.0,
		"gust_hike_new_loef": 0.0,
		"sheet_in": 0.16,
		"sheet_out": 0.72,
		"ease_delay_s": 0.0,
		"rudder": 0.36,
		"post_rud_hold": 0.0,
		"auto_hike": false,
		"hike_before": 0.0,     # + = oude loef, - = oude lij
		"hike_after": 0.35,     # + = nieuwe loef, - = nieuwe lij (te laat verzitten!)
		"trim_x": 0.0,
		"board": 1.0,
		"target_twa": -135.0,
	}


func _build_jobs(mc_count: int) -> Array:
	var jobs: Array = []
	var winds := [3.0, 5.0, 7.5]

	for ws in winds:
		# 1. Grootschoot inhalen (klapgijp vs gecontroleerd)
		for si in [0.10, 0.18, 0.32, 0.50, 0.72, 0.88]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_sheet_in"
			j["tag"] = "sheet_in_%.0f" % (si * 100.0)
			j["sheet_in"] = si
			jobs.append(j)
		# 2. Vieren na omslag (direct vs vertraagd vs niet vieren)
		for dl in [0.0, 0.5, 1.5, 3.0]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_ease_delay"
			j["tag"] = "ease_delay_%.1fs" % dl
			j["ease_delay_s"] = dl
			jobs.append(j)
		for so in [0.25, 0.50, 0.72, 0.90]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_sheet_out"
			j["tag"] = "sheet_out_%.0f" % (so * 100.0)
			j["sheet_out"] = so
			jobs.append(j)
		# 3. Roeruitslag tijdens gijp
		for rv in [0.20, 0.32, 0.45, 0.65, 0.85]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_rudder"
			j["tag"] = "rud_%.0f" % (rv * 100.0)
			j["rudder"] = rv
			jobs.append(j)
		# 4. Gewicht loef/lij (blijven zitten aan oude loef = nieuwe lij vs midden vs tijdig verzitten!)
		var hikes := [
			{"tag": "hike_midden",        "b":  0.0,  "a":  0.0,  "auto": false},
			{"tag": "hike_tijdig_loef",   "b":  0.0,  "a":  0.55, "auto": false},
			{"tag": "hike_oude_lij_goed", "b": -0.50, "a":  0.50, "auto": false}, # aan lij zitten voor gijp = nieuwe loef!
			{"tag": "hike_blijf_nieuwe_lij","b": 0.60,"a": -0.75, "auto": false}, # blijven zitten aan oude loef = nieuwe lij!
			{"tag": "hike_auto",          "b":  0.0,  "a":  0.0,  "auto": true},
		]
		for h in hikes:
			var j := _base_cfg(ws)
			j["group"] = "hyp_hike"
			j["tag"] = h["tag"]
			j["hike_before"] = h["b"]
			j["hike_after"] = h["a"]
			j["auto_hike"] = h["auto"]
			jobs.append(j)
		# 5. Trim voor/achter
		for tx in [-0.70, -0.35, 0.0, 0.35, 0.70]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_trim"
			j["tag"] = "trim_%+.0f" % (tx * 100.0)
			j["trim_x"] = tx
			jobs.append(j)
		# 6. Zwaardstand bij gijp
		for bd in [1.0, 0.5, 0.15]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_board"
			j["tag"] = "board_%.2f" % bd
			j["board"] = bd
			jobs.append(j)

	# 7. Windvlaag tijdens gijp-omslag (5.0 & 7.5 m/s)
	var gust_res := [
		{"tag": "normaal",           "si": 0.16, "so": 0.72, "ha": 0.35, "rud": 0.36},
		{"tag": "strak_in_direct_uit","si": 0.10, "so": 0.85, "ha": 0.70, "rud": 0.30},
		{"tag": "schoot_los_klap",   "si": 0.70, "so": 0.75, "ha": 0.00, "rud": 0.45},
		{"tag": "te_laat_verzit",    "si": 0.18, "so": 0.65, "ha": -0.75,"rud": 0.45},
		{"tag": "zwaard_half_op",    "si": 0.12, "so": 0.82, "ha": 0.55, "rud": 0.30, "board": 0.45},
	]
	for ws in [5.0, 7.5]:
		for sh in [0.0, 12.0, -12.0]:
			for gr in gust_res:
				var j := _base_cfg(ws)
				j["group"] = "hyp_gust"
				j["tag"] = "sh%+.0f__%s" % [sh, gr["tag"]]
				j["gust_t0"] = 4.5
				j["gust_dur"] = 5.0
				j["gust_amp"] = 0.45
				j["gust_shift"] = sh
				j["sheet_in"] = gr["si"]
				j["sheet_out"] = gr["so"]
				j["hike_after"] = gr["ha"]
				j["rudder"] = gr["rud"]
				if gr.has("board"):
					j["board"] = gr["board"]
				jobs.append(j)

	# 8. Monte Carlo (random starts + random dynamisch gewicht & bediening)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261224
	for i in range(mc_count):
		var ws: float = winds[i % winds.size()]
		var j := _base_cfg(ws)
		j["group"] = "monte_carlo"
		j["tag"] = "mc_%04d" % i
		j["start_twa"] = rng.randf_range(115.0, 165.0)
		j["start_u"] = rng.randf_range(0.85, 2.50) * (0.75 + 0.06 * ws)
		j["pos_x"] = rng.randf_range(-18.0, 18.0)
		j["pos_z"] = rng.randf_range(-18.0, 18.0)
		j["sim_t0"] = rng.randf_range(0.0, 40.0)
		j["gust_enabled"] = (i % 2 == 1)
		j["sheet_in"] = rng.randf_range(0.10, 0.85)
		j["sheet_out"] = rng.randf_range(0.35, 0.90)
		j["ease_delay_s"] = rng.randf_range(0.0, 2.5)
		j["rudder"] = rng.randf_range(0.18, 0.85)
		j["hike_before"] = rng.randf_range(-0.85, 0.85)
		j["hike_after"] = rng.randf_range(-0.85, 0.85)
		j["trim_x"] = rng.randf_range(-0.75, 0.75)
		j["board"] = rng.randf_range(0.20, 1.00)
		jobs.append(j)

	return jobs


func _sim_one(world: Dictionary, cfg: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]
	var lake: LakeData = world["lake"]
	var phys: BoatPhysics = world["phys"]

	var ws := float(cfg["wind_speed"])
	var wf_deg := float(cfg["wind_from_deg"])
	var wf_rad := deg_to_rad(wf_deg)
	Sim.setup_boat(
		world, ws, wf_deg, float(cfg["start_twa"]), float(cfg["start_u"]),
		0.72, 0.65, Vector2(float(cfg["pos_x"]), float(cfg["pos_z"])),
		bool(cfg["gust_enabled"]), float(cfg["sim_t0"])
	)

	var det := ManoeuvreDetector.new()
	var err_i := 0.0
	var crossed := false
	var cross_t := -1.0
	var gybe_ok := false
	var klapgijp := false
	var peak_roll_nm := 0.0
	var peak_yaw_nm := 0.0
	var max_heel := 0.0
	var max_p_roll := 0.0
	var boom_wet_s := 0.0
	var min_u := 99.0
	var u_after6 := 0.0
	var rec6 := false
	var min_abs_twa_after := 180.0 # hoe ver je onbedoeld oploefde (< 135° = oploeven/broach!)
	var max_rud_sep := 0.0
	var nan_hit := false

	var t := 0.0
	var total_t := 16.0
	while t < total_t:
		if float(cfg["gust_dur"]) > 0.0:
			Sim.apply_targeted_gust(
				env, ws, wf_rad, t,
				float(cfg["gust_t0"]), float(cfg["gust_dur"]),
				float(cfg["gust_amp"]), float(cfg["gust_shift"])
			)
		var inp := DemoAutopilot.default_input()
		inp["board"] = float(cfg["board"])
		inp["crew_trim_x"] = float(cfg["trim_x"])
		inp["auto_hike"] = bool(cfg["auto_hike"])
		var cur_twa := Sim.signed_twa_deg(phys, env)
		var loef_sign := 1.0 if cur_twa >= 0.0 else -1.0

		if t < 3.0:
			var th := fposmod(env.wind_from - deg_to_rad(float(cfg["start_twa"])), TAU)
			var err := wrapf(th - phys.get_compass_heading(), -PI, PI)
			err_i = clampf(err_i + err * DT, -0.4, 0.4)
			var r := phys.pilot_helm(clampf(err * 2.0 + err_i * 0.6 + phys.r * 1.4, -0.7, 0.7))
			inp["rudder"] = r; inp["player"] = r
			inp["sheet"] = 0.70; inp["jib_sheet"] = 0.65
			inp["crew_hike_z"] = loef_sign * float(cfg["hike_before"])
		else:
			if not crossed and cur_twa < 0.0:
				crossed = true
				cross_t = t
				err_i = 0.0
			if not crossed:
				# Haal grootschoot in en stuur rustig door 180°
				var near180 := absf(cur_twa) > 150.0
				inp["sheet"] = float(cfg["sheet_in"]) if (t >= 4.0 or near180) else lerpf(0.70, float(cfg["sheet_in"]), clampf((t - 3.0) / 1.5, 0.0, 1.0))
				inp["jib_sheet"] = 0.55
				inp["rudder"] = phys.pilot_helm(-float(cfg["rudder"]))
				inp["player"] = inp["rudder"]
				inp["crew_hike_z"] = loef_sign * float(cfg["hike_before"])
			else:
				var dt_after := t - cross_t
				var eased := dt_after >= float(cfg["ease_delay_s"])
				inp["sheet"] = float(cfg["sheet_out"]) if eased else float(cfg["sheet_in"])
				inp["jib_sheet"] = float(cfg["sheet_out"])
				inp["crew_hike_z"] = loef_sign * float(cfg["hike_after"])
				# Stuur naar target_twa (-135°)
				var dist_t := absf(wrapf(deg_to_rad(float(cfg["target_twa"]) - cur_twa), -PI, PI))
				if dist_t < deg_to_rad(25.0) or dt_after > 3.5:
					var th := fposmod(env.wind_from - deg_to_rad(float(cfg["target_twa"])), TAU)
					var err := wrapf(th - phys.get_compass_heading(), -PI, PI)
					err_i = clampf(err_i + err * DT, -0.4, 0.4)
					var r := phys.pilot_helm(clampf(err * 2.0 + err_i * 0.6 + phys.r * 1.4, -0.75, 0.75))
					inp["rudder"] = r; inp["player"] = r
				else:
					inp["rudder"] = phys.pilot_helm(-float(cfg["rudder"]) * 0.65)
					inp["player"] = inp["rudder"]

		phys.step(inp, env, lake, DT)
		env.sim_time += DT
		t += DT
		if Sim.is_bad_state(phys):
			nan_hit = true
			break

		det.update_from_physics(phys, env, DT, inp)
		for ev in det.pop_events():
			if str(ev["type"]) == "gijp":
				gybe_ok = true
			elif str(ev["type"]) == "klapgijp":
				klapgijp = true

		if t >= 3.0:
			min_u = minf(min_u, phys.u)
			max_heel = maxf(max_heel, absf(rad_to_deg(phys.phi)))
			max_p_roll = maxf(max_p_roll, absf(rad_to_deg(phys.p_roll)))
			peak_roll_nm = maxf(peak_roll_nm, absf(phys.main_cloth.gybe_roll_Nm))
			peak_yaw_nm = maxf(peak_yaw_nm, absf(phys.main_cloth.gybe_yaw_Nm))
			max_rud_sep = maxf(max_rud_sep, phys.rudder_sep)
			if phys.boom_in_water:
				boom_wet_s += DT
			if crossed:
				var twa_now := absf(Sim.signed_twa_deg(phys, env))
				if t >= cross_t + 0.5:
					min_abs_twa_after = minf(min_abs_twa_after, twa_now)
				if not rec6 and t >= cross_t + 6.0:
					rec6 = true
					u_after6 = phys.u

	if not rec6:
		u_after6 = phys.u
	# Overshoot = hoeveel graden je scherper oploeft voorbij target_twa (135°)
	var broach_overshoot := maxf(0.0, absf(float(cfg["target_twa"])) - min_abs_twa_after)

	return {
		"manoeuvre": "gijp",
		"group": cfg["group"],
		"tag": cfg["tag"],
		"ws": ws,
		"start_twa": cfg["start_twa"],
		"start_u": cfg["start_u"],
		"gust_enabled": cfg["gust_enabled"],
		"gust_amp": cfg["gust_amp"],
		"gust_shift": cfg["gust_shift"],
		"sheet_in": cfg["sheet_in"],
		"sheet_out": cfg["sheet_out"],
		"ease_delay_s": cfg["ease_delay_s"],
		"rudder": cfg["rudder"],
		"hike_before": cfg["hike_before"],
		"hike_after": cfg["hike_after"],
		"trim_x": cfg["trim_x"],
		"board": cfg["board"],
		"gybe_ok": (gybe_ok or crossed) and not nan_hit,
		"klapgijp": klapgijp or peak_roll_nm > 120.0,
		"nan_hit": nan_hit,
		"peak_gybe_roll_Nm": peak_roll_nm,
		"peak_gybe_yaw_Nm": peak_yaw_nm,
		"max_heel_deg": max_heel,
		"max_p_roll_dps": max_p_roll,
		"boom_in_water_s": boom_wet_s,
		"broach_overshoot_deg": broach_overshoot,
		"min_u": min_u if min_u < 50.0 else 0.0,
		"u_after6": u_after6,
		"max_rud_sep": max_rud_sep,
	}


func _run() -> void:
	var cli := Sim.parse_cli_args()
	var worker: int = cli["worker"]
	var total: int = cli["total"]
	var jobs := Sim.sort_jobs_by_ws(_build_jobs(int(cli["mc"])))
	var world := Sim.create_world()
	var rows: Array = []
	for idx in range(worker, jobs.size(), total):
		rows.append(_sim_one(world, jobs[idx]))
	Sim.write_jsonl(str(cli["out"]), rows)
	quit(0)
