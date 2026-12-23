extends SceneTree
## Headless 6-DOF Lagerwal-simulaties (aanleggen zonder zeilen) voor de Zeilkennisbank.
## Optimalisatie: lage snelheid bij de steiger (< 0.30 m/s, geen voortijdige botsing),
## compactheid van de manoeuvre (kleinste afstand tot steiger & footprint), en parallel eindigen.

const Sim := preload("res://tools/knowledge_sim/sim_common.gd")
const DT := Sim.DT

var _impacts := 0
var _early_impacts := 0
var _first_imp_t := -1.0
var _max_imp_spd := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _make_jetty(center: Vector2, wf_rad: float, jetty_len: float = 32.0) -> Dictionary:
	# Lagerwal: wind waait OP de steiger; normal wijst tegen de wind in (richting bovenwinds water).
	var wv := Vector2(-sin(wf_rad), cos(wf_rad))
	var d := Vector2(-wv.y, wv.x).normalized()
	var n := -wv.normalized()
	var jc := center - n * (CourseLoader.JETTY_WIDTH * 0.5)
	return {
		"jetty": {"a": jc - d * jetty_len * 0.5, "b": jc + d * jetty_len * 0.5, "r": CourseLoader.JETTY_WIDTH * 0.5},
		"dir": d,
		"normal": n,
		"center": center,
	}


func _base_cfg(ws: float) -> Dictionary:
	return {
		"wind_speed": ws,
		"wind_from_deg": 225.0,
		"start_twa": 90.0,
		"start_u": 1.35 if ws <= 3.5 else (1.80 if ws <= 6.0 else 2.15),
		"start_dist_m": 15.0 if ws <= 3.5 else (18.8 if ws <= 6.0 else 23.0),
		"pos_along": 0.0,
		"sim_t0": 0.0,
		"gust_enabled": false,
		"gust_t0": -1.0,
		"gust_dur": 0.0,
		"gust_amp": 0.0,
		"gust_shift": 0.0,
		"luff_sheet": 0.22,         # 0.22 = grootzeil aantrekken bij oploeven, 0.90 = los
		"bak_release_twa": 115.0,   # wanneer fok uit bak gaat (voorkomt doorschieten!)
		"jib_drop_dist_m": 9.5,     # afstand tot steiger waarop fok gestreken wordt
		"turn_up_dist_m": 5.5,      # afstand waarop roer plat gaat om parallel op te draaien
		"turn_rudder": 1.0,
		"turn_trim_x": 0.0,         # voor/achter trim tijdens opdraaien/remmen
		"turn_hike_z": 0.0,         # loef/lij gewicht tijdens opdraaien/remmen
		"board": 1.0,
	}


func _build_jobs(mc_count: int) -> Array:
	var jobs: Array = []
	var winds := [3.0, 5.0, 7.5]

	for ws in winds:
		# 1. Startafstand tot steiger (compactheid vs botsrisico!)
		for sd in [11.0, 15.0, 19.0, 25.0]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_compactness"
			j["tag"] = "start_dist_%.0fm" % sd
			j["start_dist_m"] = sd
			jobs.append(j)
		# 2. Grootzeil aantrekken bij oploeven vs losgooien
		for ls in [0.20, 0.90]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_luff_sheet"
			j["tag"] = "luff_sheet_%.2f" % ls
			j["luff_sheet"] = ls
			jobs.append(j)
		# 3. Fok-bak loslaat-hoek (doorschieten voorkomen)
		for br in [105.0, 135.0, 175.0]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_bak_release"
			j["tag"] = "bak_rel_%.0f" % br
			j["bak_release_twa"] = br
			jobs.append(j)
		# 4. Wanneer fok strijken (afstand tot steiger)
		for jd in [5.5, 10.5, 16.0]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_jib_drop"
			j["tag"] = "jib_drop_%.0fm" % jd
			j["jib_drop_dist_m"] = jd
			jobs.append(j)
		# 5. Moment & sterkte van opdraaien (roer plat als rem)
		for td in [3.0, 5.5, 8.5]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_turn_up"
			j["tag"] = "turn_dist_%.1fm" % td
			j["turn_up_dist_m"] = td
			jobs.append(j)
		for rv in [0.50, 1.00]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_turn_rudder"
			j["tag"] = "turn_rud_%.0f" % (rv * 100.0)
			j["turn_rudder"] = rv
			jobs.append(j)
		# 6. Gewicht voor/achter & loef/lij bij opdraaien/remmen
		for tx in [-0.70, 0.0, 0.70]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_trim"
			j["tag"] = "trim_%+.0f" % (tx * 100.0)
			j["turn_trim_x"] = tx
			jobs.append(j)
		for hk in [-0.75, 0.0, 0.75]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_hike"
			j["tag"] = "hike_%+.0f" % (hk * 100.0)
			j["turn_hike_z"] = hk
			jobs.append(j)

	# 7. Windvlaag tijdens voor-de-wind nadering & opdraaien (5.0 & 7.5 m/s)
	for ws in [5.0, 7.5]:
		for jd in [8.0, 14.0]:
			for td in [4.5, 7.5]:
				var j := _base_cfg(ws)
				j["group"] = "hyp_gust"
				j["tag"] = "jd%.0f_td%.1f" % [jd, td]
				j["jib_drop_dist_m"] = jd
				j["turn_up_dist_m"] = td
				j["gust_t0"] = 38.0
				j["gust_dur"] = 8.0
				j["gust_amp"] = 0.45
				j["gust_shift"] = 8.0
				jobs.append(j)

	# 8. Monte Carlo met random startafstand, snelheid, windvlagen & dynamisch gewicht
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226
	for i in range(mc_count):
		var ws: float = winds[i % winds.size()]
		var j := _base_cfg(ws)
		j["group"] = "monte_carlo"
		j["tag"] = "mc_%04d" % i
		j["start_dist_m"] = rng.randf_range(10.0, 26.0)
		j["start_u"] = rng.randf_range(1.0, 2.5) * (0.8 + 0.04 * ws)
		j["pos_along"] = rng.randf_range(-4.0, 4.0)
		j["sim_t0"] = rng.randf_range(0.0, 40.0)
		j["gust_enabled"] = (i % 2 == 1)
		j["luff_sheet"] = rng.randf_range(0.18, 0.90)
		j["bak_release_twa"] = rng.randf_range(95.0, 175.0)
		j["jib_drop_dist_m"] = rng.randf_range(5.0, 17.0)
		j["turn_up_dist_m"] = rng.randf_range(2.5, 9.5)
		j["turn_rudder"] = rng.randf_range(0.45, 1.00)
		j["turn_trim_x"] = rng.randf_range(-0.75, 0.75)
		j["turn_hike_z"] = rng.randf_range(-0.85, 0.85)
		jobs.append(j)

	return jobs


func _sim_one(world: Dictionary, cfg: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]
	var lake: LakeData = world["lake"]
	var phys: BoatPhysics = world["phys"]

	var ws := float(cfg["wind_speed"])
	var wf_deg := float(cfg["wind_from_deg"])
	var wf_rad := deg_to_rad(wf_deg)
	var wv := Vector2(-sin(wf_rad), cos(wf_rad))
	var d_vec := Vector2(-wv.y, wv.x).normalized()
	var n_vec := -wv.normalized() # wijst bovenwinds (van steiger af)

	Sim.setup_boat(
		world, ws, wf_deg, 90.0, float(cfg["start_u"]),
		0.48, 0.48, d_vec * float(cfg["pos_along"]),
		bool(cfg["gust_enabled"]), float(cfg["sim_t0"])
	)
	var p0 := Vector2(phys.pos.x, phys.pos.z)
	# Plaats steiger op exact start_dist_m benedenwinds van de startlijn (en 20 m verderop langs d)
	var dock_center := p0 + wv * float(cfg["start_dist_m"]) + d_vec * 18.0
	var jinfo := _make_jetty(dock_center, wf_rad, 36.0)
	var clr := DockClearance.new()
	phys.obstacles = [jinfo["jetty"]]
	_impacts = 0
	_early_impacts = 0
	_first_imp_t = -1.0
	_max_imp_spd = 0.0
	var phase := 0 # 0: halve wind (0..4.5s), 1: oploeven tot 10°, 2: grootzeil strijken(8s)+oprollen(5s), 3: fok bak->180°, 4: voor de wind->fok strijken, 5: opdraaien parallel
	var cb := func(spd: float, _k: String, _pt: Vector2):
		_impacts += 1
		_max_imp_spd = maxf(_max_imp_spd, spd)
		if _first_imp_t < 0.0:
			_first_imp_t = env.sim_time
		if phase < 5:
			_early_impacts += 1
	phys.impact.connect(cb)

	var err_i := 0.0
	var phase_t := 0.0
	var bak_done := false
	var jib_down := false
	var jib_drop_t := 0.0
	var max_dist_from_dock := float(cfg["start_dist_m"])
	var min_along := 1e9
	var max_along := -1e9
	var nan_hit := false
	var arrived := false
	var arrival_t := -1.0
	var arrival_spd := 0.0
	var arrival_vn := 0.0
	var arrival_par_err := 90.0

	var t := 0.0
	var max_t := 95.0
	while t < max_t:
		if float(cfg["gust_dur"]) > 0.0:
			Sim.apply_targeted_gust(
				env, ws, wf_rad, t,
				float(cfg["gust_t0"]), float(cfg["gust_dur"]),
				float(cfg["gust_amp"]), float(cfg["gust_shift"])
			)
		var inp := DemoAutopilot.default_input()
		inp["board"] = float(cfg["board"])
		inp["auto_hike"] = false
		var cur_twa := Sim.signed_twa_deg(phys, env)
		var pos2 := Vector2(phys.pos.x, phys.pos.z)
		var j_center: Vector2 = jinfo["center"]
		var j_normal: Vector2 = jinfo["normal"]
		var j_dir: Vector2 = jinfo["dir"]
		var dist_n: float = (pos2 - j_center).dot(j_normal)
		var along_pos: float = (pos2 - j_center).dot(j_dir)
		max_dist_from_dock = maxf(max_dist_from_dock, dist_n)
		min_along = minf(min_along, along_pos)
		max_along = maxf(max_along, along_pos)

		phase_t += DT
		if phase == 0:
			# Halve wind (4.5 s)
			var th := fposmod(env.wind_from - deg_to_rad(90.0), TAU)
			var err := wrapf(th - phys.get_compass_heading(), -PI, PI)
			err_i = clampf(err_i + err * DT, -0.4, 0.4)
			var r := phys.pilot_helm(clampf(err * 2.2 + err_i * 0.8 + phys.r * 1.4, -0.75, 0.75))
			inp["rudder"] = r; inp["player"] = r
			inp["sheet"] = 0.48; inp["jib_sheet"] = 0.48
			if t >= 4.5:
				phase = 1; phase_t = 0.0; err_i = 0.0
		elif phase == 1:
			# Oploeven tot 10° (fok los)
			var th := fposmod(env.wind_from - deg_to_rad(10.0), TAU)
			var err := wrapf(th - phys.get_compass_heading(), -PI, PI)
			err_i = clampf(err_i + err * DT, -0.4, 0.4)
			var r := phys.pilot_helm(clampf(err * 2.4 + err_i * 0.9 + phys.r * 1.4, -0.85, 0.85))
			inp["rudder"] = r; inp["player"] = r
			inp["sheet"] = float(cfg["luff_sheet"])
			inp["jib_sheet"] = 1.0
			if absf(cur_twa) <= 16.0 or phase_t >= 5.5:
				phase = 2; phase_t = 0.0; err_i = 0.0
		elif phase == 2:
			# Grootzeil strijken (8 s) + oprollen (5 s), grootschoot strak vast, fok los
			var th := fposmod(env.wind_from - deg_to_rad(10.0), TAU)
			var err := wrapf(th - phys.get_compass_heading(), -PI, PI)
			var r := phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.85, 0.85))
			inp["rudder"] = r; inp["player"] = r
			inp["sheet"] = 0.0; inp["jib_sheet"] = 1.0
			inp["main_hoist"] = clampf(1.0 - phase_t / 8.0, 0.0, 1.0)
			inp["main_roll"] = clampf((phase_t - 8.0) / 5.0, 0.0, 1.0)
			if phase_t >= 13.0:
				phase = 3; phase_t = 0.0; bak_done = false
		elif phase == 3:
			# Fok bak met roer plat tot release_twa, dan recht voor de wind op steiger af
			inp["sheet"] = 0.0; inp["main_hoist"] = 0.0; inp["main_roll"] = 1.0
			if not bak_done and absf(cur_twa) >= float(cfg["bak_release_twa"]):
				bak_done = true
			if not bak_done:
				inp["jib_mode"] = "bak"; inp["jib_sheet"] = 0.16
				inp["rudder"] = -1.0; inp["player"] = -1.0
			else:
				inp["jib_mode"] = "normal"; inp["jib_sheet"] = 0.50
				var th := fposmod(env.wind_from - PI, TAU)
				var err := wrapf(th - phys.get_compass_heading(), -PI, PI)
				var r := phys.pilot_helm(clampf(err * 1.2 + phys.r * 1.8, -0.35, 0.35))
				inp["rudder"] = r; inp["player"] = r
			# Strijk fok zodra we dichtbij genoeg zijn (of max 26s)
			if (bak_done and dist_n <= float(cfg["jib_drop_dist_m"])) or phase_t > 28.0:
				phase = 4; phase_t = 0.0; jib_down = true; jib_drop_t = t
		elif phase == 4:
			# Fok gestreken & oprollen, rustig recht op steiger af tot turn_up_dist_m
			inp["sheet"] = 0.0; inp["main_hoist"] = 0.0; inp["main_roll"] = 1.0
			inp["jib_hoist"] = 0.0; inp["jib_sheet"] = 1.0
			inp["jib_roll"] = clampf((phase_t - 2.0) / 3.0, 0.0, 1.0)
			var th := fposmod(env.wind_from - PI, TAU)
			var err := wrapf(th - phys.get_compass_heading(), -PI, PI)
			var r := phys.pilot_helm(clampf(err * 1.0 + phys.r * 1.6, -0.30, 0.30))
			inp["rudder"] = r; inp["player"] = r
			if dist_n <= float(cfg["turn_up_dist_m"]) or phase_t > 24.0:
				phase = 5; phase_t = 0.0
		else:
			# Opdraaien met roer plat naar +90° (parallel aan steiger in oorspronkelijke richting!)
			inp["sheet"] = 0.0; inp["main_hoist"] = 0.0; inp["main_roll"] = 1.0
			inp["jib_hoist"] = 0.0; inp["jib_roll"] = 1.0
			inp["crew_trim_x"] = float(cfg["turn_trim_x"])
			inp["crew_hike_z"] = float(cfg["turn_hike_z"])
			var err_par := wrapf(fposmod(env.wind_from - deg_to_rad(90.0), TAU) - phys.get_compass_heading(), -PI, PI)
			if absf(err_par) > deg_to_rad(10.0) and phase_t < 14.0:
				var rv := float(cfg["turn_rudder"])
				inp["rudder"] = rv; inp["player"] = rv
			else:
				var r := phys.pilot_helm(clampf(err_par * 1.4 + phys.r * 1.6, -0.5, 0.5))
				inp["rudder"] = r; inp["player"] = r

		phys.step(inp, env, lake, DT)
		env.sim_time += DT
		t += DT
		if Sim.is_bad_state(phys):
			nan_hit = true
			break

		var f3 := phys.get_forward_xz()
		var f2 := Vector2(f3.x, f3.z).normalized()
		var vw := Sim.vel_world_xz(phys)
		clr.update(Vector2(phys.pos.x, phys.pos.z), f2, vw, jinfo["jetty"], jinfo["normal"], jinfo["dir"], t)

		if phase == 5 and not arrived:
			if clr.last_clearance_m <= 0.35 or _impacts > 0:
				arrived = true
				arrival_t = t
				arrival_spd = vw.length()
				arrival_vn = maxf(0.0, -vw.dot(jinfo["normal"]))
				arrival_par_err = absf(absf(Sim.signed_twa_deg(phys, env)) - 90.0)
				# Nog 4 s laten uitlopen om eventuele harde klap mee te pakken
				max_t = minf(max_t, t + 4.0)

	phys.impact.disconnect(cb)
	var sm := clr.summary()
	if not arrived:
		arrival_spd = float(sm["speed_ms"])
		arrival_vn = float(sm["normal_speed_ms"])
		arrival_par_err = absf(absf(Sim.signed_twa_deg(phys, env)) - 90.0)
	var along_span := maxf(0.0, max_along - min_along)
	var footprint_area := max_dist_from_dock * along_span

	return {
		"manoeuvre": "lagerwal",
		"group": cfg["group"],
		"tag": cfg["tag"],
		"ws": ws,
		"start_dist_m": cfg["start_dist_m"],
		"start_u": cfg["start_u"],
		"gust_enabled": cfg["gust_enabled"],
		"gust_amp": cfg["gust_amp"],
		"luff_sheet": cfg["luff_sheet"],
		"bak_release_twa": cfg["bak_release_twa"],
		"jib_drop_dist_m": cfg["jib_drop_dist_m"],
		"turn_up_dist_m": cfg["turn_up_dist_m"],
		"turn_rudder": cfg["turn_rudder"],
		"turn_trim_x": cfg["turn_trim_x"],
		"turn_hike_z": cfg["turn_hike_z"],
		"nan_hit": nan_hit,
		"arrived": arrived,
		"impacts": _impacts,
		"early_impacts": _early_impacts,
		"max_impact_spd": _max_imp_spd,
		"arrival_speed_ms": arrival_spd,
		"arrival_normal_ms": arrival_vn,
		"end_speed_ms": float(sm["speed_ms"]),
		"min_clearance_m": float(sm["min_clearance_m"]),
		"end_clearance_m": float(sm["clearance_m"]),
		"parallel_err_deg": arrival_par_err,
		"max_dist_from_dock_m": max_dist_from_dock,
		"along_span_m": along_span,
		"footprint_area_m2": footprint_area,
		"dur_s": arrival_t if arrival_t > 0.0 else t,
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
