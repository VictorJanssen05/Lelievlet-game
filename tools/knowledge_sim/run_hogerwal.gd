extends SceneTree
## Headless 6-DOF Hogerwal-simulaties (sliplanding) voor de Zeilkennisbank.
## Optimalisatie: precisie op mikpunt (laterale fout -> 0), exact 5 cm voor echte Berghout-steiger
## tot stilstand komen (0 botsingen, v -> 0), plus vlaagbestendigheid (+40% zijvlaag laatste 5 s).

const Sim := preload("res://tools/knowledge_sim/sim_common.gd")
const DT := Sim.DT

var _impacts := 0
var _max_imp_spd := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _make_jetty(center: Vector2, wf_rad: float, jetty_len: float = 28.0) -> Dictionary:
	# Steiger loodrecht op de windrichting; normal wijst met de wind mee (richting benedenwinds water).
	var wv := Vector2(-sin(wf_rad), cos(wf_rad))
	var d := Vector2(-wv.y, wv.x).normalized()
	var n := wv.normalized()
	var jc := center - n * (CourseLoader.JETTY_WIDTH * 0.5)
	return {
		"jetty": {"a": jc - d * jetty_len * 0.5, "b": jc + d * jetty_len * 0.5, "r": CourseLoader.JETTY_WIDTH * 0.5},
		"dir": d,
		"normal": n,
		"center": center,
	}


func _base_cfg(ws: float) -> Dictionary:
	# Hogerwal aanloop + overstag + sliplijn + eindcurve
	# Schaal het start-offset licht mee met windsterkte zodat we op alle windsterktes rond het mikpunt komen
	var off_scale := 0.88 if ws <= 3.5 else (1.0 if ws <= 6.0 else 1.14)
	return {
		"wind_speed": ws,
		"wind_from_deg": 225.0,
		"start_twa": 50.0,
		"start_u": 1.25 if ws <= 3.5 else (1.60 if ws <= 6.0 else 1.85),
		"dock_dx": -15.08 * off_scale,
		"dock_dz": 15.50 * off_scale,
		"pos_x": 0.0,
		"pos_z": 0.0,
		"sim_t0": 0.0,
		"gust_enabled": false,
		"gust_t0": -1.0,
		"gust_dur": 0.0,
		"gust_amp": 0.0,
		"gust_shift": 0.0,
		"gust_ease": 0.0,
		"gust_luff": 0.0,
		"t_tack": 4.3,
		"main_bak": 0.22,
		"bak_until": -18.0,
		"rud_p1": 0.55,
		"slip_twa_mid": -34.0,
		"end_twa": -24.0,
		"brake_start_sheet": 0.25,
		"brake_mid_sheet": 0.85,
		"brake_end_sheet": 1.00,
		"brake_dur": 10.0,
		"curve_dur": 10.0,
		"auto_hike": false,
		"hike_approach": 0.35, # + = loef, - = lij
		"trim_approach": 0.0,  # + = voorin, - = achterin
		"board": 1.0,
	}


func _build_jobs(mc_count: int) -> Array:
	var jobs: Array = []
	var winds := [3.0, 5.0, 7.5]

	for ws in winds:
		# 1. Eindcurve-hoek (sliplijn strak -44° vs curve -24° vs opschieter -8°)
		for et in [-44.0, -32.0, -22.0, -10.0]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_curve"
			j["tag"] = "end_twa_%.0f" % absf(et)
			j["end_twa"] = et
			jobs.append(j)
		# 2. Zeil-remprofiel (niet killen vs geleidelijk killen vs te vroeg helemaal los)
		var sheets := [
			{"tag": "sheet_te_strak", "s0": 0.22, "s1": 0.35, "s2": 0.45},
			{"tag": "sheet_optimaal", "s0": 0.25, "s1": 0.85, "s2": 1.00},
			{"tag": "sheet_vroeg_los","s0": 0.80, "s1": 0.95, "s2": 1.00},
			{"tag": "sheet_laat_los", "s0": 0.22, "s1": 0.45, "s2": 1.00},
		]
		for sh in sheets:
			var j := _base_cfg(ws)
			j["group"] = "hyp_sheet"
			j["tag"] = sh["tag"]
			j["brake_start_sheet"] = sh["s0"]
			j["brake_mid_sheet"] = sh["s1"]
			j["brake_end_sheet"] = sh["s2"]
			jobs.append(j)
		# 3. Gewicht loef/lij tijdens sliplijn & remmen
		for hk in [-0.75, 0.0, 0.75]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_hike"
			j["tag"] = "hike_%+.0f" % (hk * 100.0)
			j["hike_approach"] = hk
			jobs.append(j)
		# 4. Gewicht voor/achter tijdens sliplijn & remmen (remweg & verlijeren)
		for tx in [-0.70, 0.0, 0.70]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_trim"
			j["tag"] = "trim_%+.0f" % (tx * 100.0)
			j["trim_approach"] = tx
			jobs.append(j)
		# 5. Overstag-kwaliteit effect op mikpunt (COMBO vs slordige overstag)
		var tacks := [
			{"tag": "tack_combo",  "mb": 0.22, "bu": -18.0, "rp": 0.55},
			{"tag": "tack_basis",  "mb": 0.90, "bu": -24.0, "rp": 0.72},
			{"tag": "tack_langbak","mb": 0.90, "bu": -38.0, "rp": 0.95},
		]
		for tk in tacks:
			var j := _base_cfg(ws)
			j["group"] = "hyp_tack_quality"
			j["tag"] = tk["tag"]
			j["main_bak"] = tk["mb"]
			j["bak_until"] = tk["bu"]
			j["rud_p1"] = tk["rp"]
			jobs.append(j)
		# 6. Zwaardstand
		for bd in [1.0, 0.5, 0.0]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_board"
			j["tag"] = "board_%.1f" % bd
			j["board"] = bd
			jobs.append(j)

	# 7. Zijvlaag (+45%) in de laatste 5 s (t=30..35 s) bij verschillende eindhoeken & reacties
	for ws in [5.0, 7.5]:
		for et in [-42.0, -24.0, -14.0]:
			for sh in [0.0, 12.0, -12.0]:
				var j := _base_cfg(ws)
				j["group"] = "hyp_gust"
				j["tag"] = "et%.0f_sh%+.0f" % [absf(et), sh]
				j["end_twa"] = et
				j["gust_t0"] = 30.0
				j["gust_dur"] = 5.0
				j["gust_amp"] = 0.45
				j["gust_shift"] = sh
				jobs.append(j)

	# 8. Monte Carlo met random startpositie, beginsnelheid, windvlagen & dynamisch gewicht
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261225
	for i in range(mc_count):
		var ws: float = winds[i % winds.size()]
		var j := _base_cfg(ws)
		j["group"] = "monte_carlo"
		j["tag"] = "mc_%04d" % i
		j["start_twa"] = rng.randf_range(44.0, 62.0)
		j["start_u"] = rng.randf_range(0.95, 2.25) * (0.8 + 0.04 * ws)
		j["pos_x"] = rng.randf_range(-3.0, 3.0)
		j["pos_z"] = rng.randf_range(-3.0, 3.0)
		j["sim_t0"] = rng.randf_range(0.0, 40.0)
		j["gust_enabled"] = (i % 2 == 1)
		j["t_tack"] = rng.randf_range(3.0, 6.0)
		j["main_bak"] = rng.randf_range(0.18, 0.90)
		j["bak_until"] = rng.randf_range(-34.0, -12.0)
		j["rud_p1"] = rng.randf_range(0.42, 0.95)
		j["end_twa"] = rng.randf_range(-44.0, -12.0)
		j["brake_mid_sheet"] = rng.randf_range(0.45, 0.98)
		j["hike_approach"] = rng.randf_range(-0.85, 0.85)
		j["trim_approach"] = rng.randf_range(-0.75, 0.75)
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
		0.22, 0.22, Vector2(float(cfg["pos_x"]), float(cfg["pos_z"])),
		bool(cfg["gust_enabled"]), float(cfg["sim_t0"])
	)
	var base_p0 := Vector2(lake.oefen_punt.x, lake.oefen_punt.y)
	var dock_center := base_p0 + Vector2(float(cfg["dock_dx"]), float(cfg["dock_dz"]))
	var jinfo := _make_jetty(dock_center, wf_rad, 28.0)
	var clr := DockClearance.new()
	phys.obstacles = [jinfo["jetty"]]
	_impacts = 0
	_max_imp_spd = 0.0
	var cb := func(spd: float, _k: String, _pt: Vector2):
		_impacts += 1
		_max_imp_spd = maxf(_max_imp_spd, spd)
	phys.impact.connect(cb)

	var det := ManoeuvreDetector.new()
	var tack_ok := false
	var tack_phase := 0
	var bak_t := 0.0
	var aan_t := 0.0
	var err_i := 0.0
	var lee_sum := 0.0
	var lee_n := 0
	var max_heel := 0.0
	var nan_hit := false

	var t_tack := float(cfg["t_tack"])
	var t_slip := t_tack + 12.0
	var t_curve := t_slip + float(cfg["brake_dur"])
	var total_t := t_curve + float(cfg["curve_dur"])
	var t := 0.0

	while t < total_t:
		if float(cfg["gust_dur"]) > 0.0:
			Sim.apply_targeted_gust(
				env, ws, wf_rad, t,
				float(cfg["gust_t0"]), float(cfg["gust_dur"]),
				float(cfg["gust_amp"]), float(cfg["gust_shift"])
			)
		var inp := DemoAutopilot.default_input()
		inp["board"] = float(cfg["board"])
		inp["auto_hike"] = bool(cfg["auto_hike"])
		var cur_twa := Sim.signed_twa_deg(phys, env)
		var loef_sign := 1.0 if cur_twa >= 0.0 else -1.0

		if t < t_tack:
			var th := fposmod(env.wind_from - deg_to_rad(float(cfg["start_twa"])), TAU)
			var err := wrapf(th - phys.get_compass_heading(), -PI, PI)
			err_i = clampf(err_i + err * DT, -0.4, 0.4)
			var r := phys.pilot_helm(clampf(err * 2.2 + err_i * 0.8 + phys.r * 1.4, -0.75, 0.75))
			inp["rudder"] = r; inp["player"] = r
			inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22
			inp["crew_hike_z"] = loef_sign * 0.40
		elif t < t_slip:
			# 4-fase overstag
			if tack_phase == 0:
				if cur_twa < 0.0:
					tack_phase = 1; bak_t = 0.0
				else:
					var f0 := clampf(1.0 - absf(cur_twa) / 50.0, 0.0, 1.0)
					inp["sheet"] = lerpf(0.22, 0.16, f0)
					inp["jib_sheet"] = lerpf(0.46, 0.28, f0)
					inp["rudder"] = phys.pilot_helm(0.56); inp["player"] = inp["rudder"]
					inp["crew_hike_z"] = loef_sign * -0.30
			elif tack_phase == 1:
				bak_t += DT
				inp["sheet"] = float(cfg["main_bak"])
				inp["jib_sheet"] = 0.15
				inp["jib_mode"] = "bak"
				inp["rudder"] = phys.pilot_helm(float(cfg["rud_p1"])); inp["player"] = inp["rudder"]
				if (cur_twa <= float(cfg["bak_until"]) and bak_t >= 0.6) or bak_t > 6.0:
					tack_phase = 2; aan_t = 0.0
			elif tack_phase == 2:
				aan_t += DT
				inp["rudder"] = 0.0; inp["player"] = 0.0
				inp["jib_mode"] = "normal"
				inp["sheet"] = lerpf(float(cfg["main_bak"]), 0.22, clampf(aan_t / 2.5, 0.0, 1.0))
				inp["jib_sheet"] = lerpf(0.42, 0.22, clampf((aan_t - 1.2) / 2.0, 0.0, 1.0))
				inp["crew_hike_z"] = loef_sign * float(cfg["hike_approach"])
				inp["crew_trim_x"] = float(cfg["trim_approach"])
				if aan_t >= 3.2:
					tack_phase = 3; err_i = 0.0
			else:
				var th := fposmod(env.wind_from - deg_to_rad(-50.0), TAU)
				var err := wrapf(th - phys.get_compass_heading(), -PI, PI)
				err_i = clampf(err_i + err * DT, -0.4, 0.4)
				var r := phys.pilot_helm(clampf(err * 2.2 + err_i * 0.8 + phys.r * 1.4, -0.75, 0.75))
				inp["rudder"] = r; inp["player"] = r
				inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22
				inp["crew_hike_z"] = loef_sign * float(cfg["hike_approach"])
				inp["crew_trim_x"] = float(cfg["trim_approach"])
		elif t < t_curve:
			var frac := clampf((t - t_slip) / maxf(0.5, float(cfg["brake_dur"])), 0.0, 1.0)
			var tgt := lerpf(-50.0, float(cfg["slip_twa_mid"]), frac)
			var th := fposmod(env.wind_from - deg_to_rad(tgt), TAU)
			var err := wrapf(th - phys.get_compass_heading(), -PI, PI)
			err_i = clampf(err_i + err * DT, -0.4, 0.4)
			var r := phys.pilot_helm(clampf(err * 2.2 + err_i * 0.8 + phys.r * 1.4, -0.75, 0.75))
			inp["rudder"] = r; inp["player"] = r
			inp["sheet"] = lerpf(float(cfg["brake_start_sheet"]), float(cfg["brake_mid_sheet"]), frac)
			inp["jib_sheet"] = lerpf(float(cfg["brake_start_sheet"]), clampf(float(cfg["brake_mid_sheet"]) - 0.03, 0.15, 1.0), frac)
			inp["crew_hike_z"] = loef_sign * float(cfg["hike_approach"])
			inp["crew_trim_x"] = float(cfg["trim_approach"])
		else:
			var frac := clampf((t - t_curve) / maxf(0.5, float(cfg["curve_dur"])), 0.0, 1.0)
			var tgt := lerpf(float(cfg["slip_twa_mid"]), float(cfg["end_twa"]), frac)
			var th := fposmod(env.wind_from - deg_to_rad(tgt), TAU)
			var err := wrapf(th - phys.get_compass_heading(), -PI, PI)
			err_i = clampf(err_i + err * DT, -0.4, 0.4)
			var r := phys.pilot_helm(clampf(err * 2.2 + err_i * 0.8 + phys.r * 1.4, -0.75, 0.75))
			inp["rudder"] = r; inp["player"] = r
			inp["sheet"] = lerpf(float(cfg["brake_mid_sheet"]), float(cfg["brake_end_sheet"]), frac)
			inp["jib_sheet"] = lerpf(clampf(float(cfg["brake_mid_sheet"]) - 0.03, 0.15, 1.0), float(cfg["brake_end_sheet"]), frac)
			inp["crew_hike_z"] = loef_sign * float(cfg["hike_approach"])
			inp["crew_trim_x"] = float(cfg["trim_approach"])

		phys.step(inp, env, lake, DT)
		env.sim_time += DT
		t += DT
		if Sim.is_bad_state(phys):
			nan_hit = true
			break

		det.update_from_physics(phys, env, DT, inp)
		for ev in det.pop_events():
			if str(ev["type"]) == "overstag":
				tack_ok = true

		var f3 := phys.get_forward_xz()
		var f2 := Vector2(f3.x, f3.z).normalized()
		clr.update(Vector2(phys.pos.x, phys.pos.z), f2, Sim.vel_world_xz(phys), jinfo["jetty"], jinfo["normal"], jinfo["dir"], t)
		if t >= t_slip:
			lee_sum += Sim.leeway_deg(phys); lee_n += 1
			max_heel = maxf(max_heel, absf(rad_to_deg(phys.phi)))

	phys.impact.disconnect(cb)
	var sm := clr.summary()
	var along_err := absf((clr.last_closest_hull_pt - jinfo["center"]).dot(jinfo["dir"]))
	var end_clr := float(sm["clearance_m"])
	var end_twa := absf(Sim.signed_twa_deg(phys, env))

	return {
		"manoeuvre": "hogerwal",
		"group": cfg["group"],
		"tag": cfg["tag"],
		"ws": ws,
		"start_twa": cfg["start_twa"],
		"start_u": cfg["start_u"],
		"pos_x": cfg["pos_x"],
		"pos_z": cfg["pos_z"],
		"gust_enabled": cfg["gust_enabled"],
		"gust_amp": cfg["gust_amp"],
		"gust_shift": cfg["gust_shift"],
		"t_tack": t_tack,
		"end_twa_cmd": cfg["end_twa"],
		"brake_mid_sheet": cfg["brake_mid_sheet"],
		"hike_approach": cfg["hike_approach"],
		"trim_approach": cfg["trim_approach"],
		"main_bak": cfg["main_bak"],
		"bak_until": cfg["bak_until"],
		"board": cfg["board"],
		"nan_hit": nan_hit,
		"tack_ok": tack_ok,
		"impacts": _impacts,
		"max_impact_spd": _max_imp_spd,
		"min_clearance_m": float(sm["min_clearance_m"]),
		"end_clearance_m": end_clr,
		"err_from_5cm_m": absf(end_clr - 0.05),
		"lateral_err_m": along_err,
		"end_speed_ms": float(sm["speed_ms"]),
		"end_normal_speed_ms": float(sm["normal_speed_ms"]),
		"end_twa_deg": end_twa,
		"avg_lee_approach_deg": (lee_sum / float(lee_n)) if lee_n > 0 else 0.0,
		"max_heel_deg": max_heel,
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
