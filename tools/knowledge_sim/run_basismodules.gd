extends SceneTree
## Headless 6-DOF Basismodules-simulaties voor de Zeilkennisbank:
##   1. Rondje om 1 boei (360° boeironding: wijd erin vs krap erin, trim, gewicht, roer)
##   2. Rondje om 3 boeien in een driehoek (opkruisen -> halve/ruime wind -> voor de wind -> weer aan de wind)
##   3. Achtje varen om 2 boeien (continu wisselen van boeg, overstag + gijp + koersovergangen)
## Test op 3 windsterktes (3.0, 5.0, 7.5 m/s) + windvlagen + random startvariaties & dynamisch gewicht.

const Sim := preload("res://tools/knowledge_sim/sim_common.gd")
const DT := Sim.DT


func _initialize() -> void:
	_run.call_deferred()


func _base_cfg(exercise: String, ws: float) -> Dictionary:
	return {
		"exercise": exercise,    # "boei_rondje" | "driehoek" | "achtje"
		"wind_speed": ws,
		"wind_from_deg": 225.0,
		"start_u": 1.25 if ws <= 3.5 else (1.70 if ws <= 6.0 else 2.05),
		"pos_x": 0.0,
		"pos_z": 0.0,
		"sim_t0": 0.0,
		"gust_enabled": false,
		"gust_amp": 0.0,
		"rudder_max": 0.58,      # max roeruitslag bij bochten (0.35 zacht vs 0.58 midden vs 1.00 plat)
		"trim_mode": "optimal",  # "optimal" | "te_strak" | "te_los" | "vast_midden"
		"hike_mode": "loef",     # "loef" (+0.75) | "vlak" (0.0) | "lij" (-0.65) | "auto"
		"trim_x": 0.0,           # voor/achter trim (-0.7..+0.7)
		"rounding_margin_m": 4.5,# wijd erin (6m) vs krap (2.5m)
		"board_downwind": 1.0,   # zwaard neer (1.0) vs half op voor de wind (0.35)
	}


func _build_jobs(mc_count: int) -> Array:
	var jobs: Array = []
	var winds := [3.0, 5.0, 7.5]
	var exercises := ["boei_rondje", "driehoek", "achtje"]

	for ex in exercises:
		for ws in winds:
			# 0. Basisconfig (optimaal: rud 58%, optimal trim, loef, trim_x 0, margin 4.5, board 1.0)
			var jb := _base_cfg(ex, ws)
			jb["group"] = "hyp_base"
			jb["tag"] = "%s_optimaal" % ex
			jobs.append(jb)
			# 1. Roergebruik in bochten (zacht 35% vs bruut 98%; 58% is basis)
			for rv in [0.35, 0.98]:
				var j := _base_cfg(ex, ws)
				j["group"] = "hyp_rudder"
				j["tag"] = "%s_rud%.0f" % [ex, rv * 100.0]
				j["rudder_max"] = rv
				jobs.append(j)
			# 2. Zeiltrim fouten (te strak / te los; optimal is basis)
			for tm in ["te_strak", "te_los"]:
				var j := _base_cfg(ex, ws)
				j["group"] = "hyp_trim_sail"
				j["tag"] = "%s_sail_%s" % [ex, tm]
				j["trim_mode"] = tm
				jobs.append(j)
			# 3. Gewicht loef/lij (vlak / lij; loef is basis)
			for hm in ["vlak", "lij"]:
				var j := _base_cfg(ex, ws)
				j["group"] = "hyp_hike"
				j["tag"] = "%s_hike_%s" % [ex, hm]
				j["hike_mode"] = hm
				jobs.append(j)
			# 4. Gewicht voor/achter (-65% achterin / +65% voorin; 0% is basis)
			for tx in [-0.65, 0.65]:
				var j := _base_cfg(ex, ws)
				j["group"] = "hyp_trim_x"
				j["tag"] = "%s_tx%+.0f" % [ex, tx * 100.0]
				j["trim_x"] = tx
				jobs.append(j)
			# 5. Boeironding krap vs wijd (4.5 m is basis)
			for rm in [2.5, 7.0]:
				var j := _base_cfg(ex, ws)
				j["group"] = "hyp_margin"
				j["tag"] = "%s_margin%.1f" % [ex, rm]
				j["rounding_margin_m"] = rm
				jobs.append(j)
			if ex == "driehoek":
				var jbd := _base_cfg(ex, ws)
				jbd["group"] = "hyp_board_downwind"
				jbd["tag"] = "driehoek_bd0.35"
				jbd["board_downwind"] = 0.35
				jobs.append(jbd)
			# 6. Natuurlijke vlagen aan vs uit
			var jg := _base_cfg(ex, ws)
			jg["group"] = "hyp_gusts"
			jg["tag"] = "%s_gusts_on" % ex
			jg["gust_enabled"] = true
			jobs.append(jg)

	# 7. Monte Carlo over alle 3 basismodules met random starts & dynamisch gewicht
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261228
	var tmodes := ["optimal", "te_strak", "te_los", "vast_midden"]
	var hmodes := ["loef", "vlak", "lij", "auto"]
	for i in range(mc_count):
		var ex: String = exercises[i % exercises.size()]
		var ws: float = winds[(i / exercises.size()) % winds.size()]
		var j := _base_cfg(ex, ws)
		j["group"] = "monte_carlo"
		j["tag"] = "mc_%s_%04d" % [ex, i]
		j["start_u"] = rng.randf_range(0.8, 2.3) * (0.8 + 0.04 * ws)
		j["pos_x"] = rng.randf_range(-5.0, 5.0)
		j["pos_z"] = rng.randf_range(-5.0, 5.0)
		j["sim_t0"] = rng.randf_range(0.0, 40.0)
		j["gust_enabled"] = (i % 2 == 1)
		j["rudder_max"] = rng.randf_range(0.30, 1.00)
		j["trim_mode"] = tmodes[rng.randi() % tmodes.size()]
		j["hike_mode"] = hmodes[rng.randi() % hmodes.size()]
		j["trim_x"] = rng.randf_range(-0.75, 0.75)
		j["rounding_margin_m"] = rng.randf_range(2.2, 8.0)
		j["board_downwind"] = rng.randf_range(0.20, 1.00)
		jobs.append(j)

	return jobs


## Kiest optimale schootstand op basis van |TWA|
static func _optimal_sheet(abs_twa: float) -> float:
	if abs_twa <= 55.0:
		return 0.22
	elif abs_twa <= 95.0:
		return lerpf(0.22, 0.50, (abs_twa - 55.0) / 40.0)
	elif abs_twa <= 145.0:
		return lerpf(0.50, 0.78, (abs_twa - 95.0) / 50.0)
	return 0.85


func _build_waypoints(ex: String, origin: Vector2, wf_rad: float, margin: float) -> Array:
	var upw := Sim.upwind_vec(wf_rad)
	var right := Vector2(-upw.y, upw.x) # haaks op wind (halve wind)
	var wps: Array = []
	if ex == "boei_rondje":
		# 1 boei op 20 m halve wind voor de boot: rondje (4 kwadranten) eromheen en terug naar start
		var buoy := origin + right * 20.0
		var r := 7.0 + margin
		wps = [
			buoy - upw * r,
			buoy + right * r,
			buoy + upw * r,
			buoy - right * r,
			origin,
		]
	elif ex == "driehoek":
		# 3 boeien in een driehoek:
		# B1 bovenwinds (+36 m), B2 halve/ruime wind (+18 m upw, +34 m right), B3 benedenwinds (0, 0)
		var b1 := origin + upw * 36.0
		var b2 := origin + upw * 16.0 + right * 34.0
		var b3 := origin
		wps = [
			b1 + upw * margin,
			b2 + right * margin,
			b3 - upw * margin,
			b3 + right * 6.0,
		]
	else:
		# Achtje om 2 boeien op halve-wind-lijn (afstand 34 m): linksom om B1, dan rechtsom om B2!
		var b1 := origin + right * 17.0
		var b2 := origin - right * 17.0
		var r := 6.5 + margin
		wps = [
			b1 - upw * r,
			b1 + right * r,
			b1 + upw * r,
			origin,
			b2 - upw * r,
			b2 - right * r,
			b2 + upw * r,
			origin,
		]
	return wps


func _sim_one(world: Dictionary, cfg: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]
	var lake: LakeData = world["lake"]
	var phys: BoatPhysics = world["phys"]

	var ws := float(cfg["wind_speed"])
	var wf_deg := float(cfg["wind_from_deg"])
	var wf_rad := deg_to_rad(wf_deg)
	var ex := str(cfg["exercise"])
	var start_twa := 90.0 if ex != "driehoek" else 52.0
	Sim.setup_boat(
		world, ws, wf_deg, start_twa, float(cfg["start_u"]),
		_optimal_sheet(start_twa), _optimal_sheet(start_twa),
		Vector2(float(cfg["pos_x"]), float(cfg["pos_z"])),
		bool(cfg["gust_enabled"]), float(cfg["sim_t0"])
	)
	var origin := Vector2(lake.oefen_punt.x, lake.oefen_punt.y)
	var wps := _build_waypoints(ex, origin, wf_rad, float(cfg["rounding_margin_m"]))
	var det := ManoeuvreDetector.new()

	var wp_idx := 0
	var tack_sign := 1.0 # +1 of -1 bij opkruisen in no-go zone
	var tack_lock_t := 0.0
	var err_i := 0.0
	var dist_sailed := 0.0
	var prev_pos := Vector2(phys.pos.x, phys.pos.z)

	var spd_sum := 0.0
	var spd_n := 0
	var min_u := 99.0
	var lee_sum := 0.0
	var max_heel := 0.0
	var max_rud_sep := 0.0
	var klapgijp_n := 0
	var tack_n := 0
	var gybe_n := 0
	var nan_hit := false

	var t := 0.0
	var max_t := 115.0 if ex != "boei_rondje" else 75.0
	while t < max_t and wp_idx < wps.size():
		var pos2 := Vector2(phys.pos.x, phys.pos.z)
		var target: Vector2 = wps[wp_idx]
		var to_t := target - pos2
		if to_t.length() < 4.5:
			wp_idx += 1
			err_i = 0.0
			if wp_idx >= wps.size():
				break
			target = wps[wp_idx]
			to_t = target - pos2

		var desired_hdg := CourseLoader.dir_to_compass(to_t.normalized())
		var desired_twa := rad_to_deg(wrapf(env.wind_from - desired_hdg, -PI, PI))
		# No-go zone bewaking (|TWA| < 48°): opkruisen op 50°!
		tack_lock_t = maxf(0.0, tack_lock_t - DT)
		if absf(desired_twa) < 48.0:
			if tack_lock_t <= 0.0:
				var cur_twa_s := Sim.signed_twa_deg(phys, env)
				# Kies boeg naar het dichtstbijzijnde layline-doel
				if absf(desired_twa) > 22.0:
					tack_sign = 1.0 if desired_twa >= 0.0 else -1.0
					tack_lock_t = 6.0
				elif cur_twa_s * tack_sign < 0.0:
					tack_sign = -tack_sign
					tack_lock_t = 6.0
			desired_hdg = fposmod(env.wind_from - deg_to_rad(tack_sign * 50.0), TAU)

		var err := wrapf(desired_hdg - phys.get_compass_heading(), -PI, PI)
		err_i = clampf(err_i + err * DT, -0.35, 0.35)
		var rmax := float(cfg["rudder_max"])
		var r := phys.pilot_helm(clampf(err * 2.1 + err_i * 0.5 + phys.r * 1.4, -rmax, rmax))

		var cur_twa := Sim.signed_twa_deg(phys, env)
		var abs_twa := absf(cur_twa)
		var opt_sh := _optimal_sheet(abs_twa)
		var sh := opt_sh
		match str(cfg["trim_mode"]):
			"te_strak": sh = clampf(opt_sh * 0.45, 0.14, 0.38)
			"te_los": sh = clampf(opt_sh + 0.35, 0.55, 0.96)
			"vast_midden": sh = 0.45
		# Bij gijp (|TWA| > 162° en sturend door 180°): schoot even inhalen als trim_mode == optimal
		if str(cfg["trim_mode"]) == "optimal" and abs_twa > 162.0 and absf(err) > 0.35:
			sh = 0.22

		var inp := DemoAutopilot.default_input()
		inp["rudder"] = r; inp["player"] = r
		inp["sheet"] = sh; inp["jib_sheet"] = clampf(sh + 0.02, 0.15, 0.98)
		inp["board"] = float(cfg["board_downwind"]) if abs_twa > 125.0 else 1.0
		inp["crew_trim_x"] = float(cfg["trim_x"])
		var loef_sign := 1.0 if cur_twa >= 0.0 else -1.0
		match str(cfg["hike_mode"]):
			"auto": inp["auto_hike"] = true
			"loef": inp["auto_hike"] = false; inp["crew_hike_z"] = loef_sign * 0.75
			"vlak": inp["auto_hike"] = false; inp["crew_hike_z"] = 0.0
			"lij":  inp["auto_hike"] = false; inp["crew_hike_z"] = -loef_sign * 0.65

		phys.step(inp, env, lake, DT)
		env.sim_time += DT
		t += DT
		if Sim.is_bad_state(phys):
			nan_hit = true
			break

		var pnow := Vector2(phys.pos.x, phys.pos.z)
		dist_sailed += pnow.distance_to(prev_pos)
		prev_pos = pnow

		det.update_from_physics(phys, env, DT, inp)
		for ev in det.pop_events():
			var et := str(ev["type"])
			if et == "overstag": tack_n += 1
			elif et == "gijp": gybe_n += 1
			elif et == "klapgijp": klapgijp_n += 1

		var spd := Sim.vel_world_xz(phys).length()
		spd_sum += spd; spd_n += 1
		min_u = minf(min_u, phys.u)
		lee_sum += Sim.leeway_deg(phys)
		max_heel = maxf(max_heel, absf(rad_to_deg(phys.phi)))
		max_rud_sep = maxf(max_rud_sep, phys.rudder_sep)

	var completed := (wp_idx >= wps.size() and not nan_hit)
	return {
		"manoeuvre": "basis_" + ex,
		"exercise": ex,
		"group": cfg["group"],
		"tag": cfg["tag"],
		"ws": ws,
		"start_u": cfg["start_u"],
		"gust_enabled": cfg["gust_enabled"],
		"rudder_max": cfg["rudder_max"],
		"trim_mode": cfg["trim_mode"],
		"hike_mode": cfg["hike_mode"],
		"trim_x": cfg["trim_x"],
		"rounding_margin_m": cfg["rounding_margin_m"],
		"board_downwind": cfg["board_downwind"],
		"nan_hit": nan_hit,
		"completed": completed,
		"wps_reached": wp_idx,
		"wps_total": wps.size(),
		"time_s": t,
		"dist_sailed_m": dist_sailed,
		"avg_speed_ms": (spd_sum / float(spd_n)) if spd_n > 0 else 0.0,
		"min_u": min_u if min_u < 50.0 else 0.0,
		"avg_lee_deg": (lee_sum / float(spd_n)) if spd_n > 0 else 0.0,
		"max_heel_deg": max_heel,
		"max_rud_sep": max_rud_sep,
		"tacks": tack_n,
		"gybes": gybe_n,
		"klapgijpen": klapgijp_n,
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
