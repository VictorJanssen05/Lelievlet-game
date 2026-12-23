extends SceneTree
## Headless 6-DOF Overstag-simulaties voor de Zeilkennisbank.
## - Deel A: Gecontroleerde factor- & hypothese-sweeps op 3 windsterktes (3.0, 5.0, 7.5 m/s)
##   incl. expliciete test van lij-zitten vs. zwaard-verlijeren (cos(phi) / _zwaard_sep) & roll-tack,
##   voor/achter trim, roeruitslag, zeildruk, fok bak, aanspringen én windvlaag-reacties.
## - Deel B: Monte Carlo met random startcondities (TWA, snelheid, positie, natuurlijke vlagen)
##   én random dynamische gewichtsverdeling & stuur-/zeilkeuzes tijdens de overstag.

const Sim := preload("res://tools/knowledge_sim/sim_common.gd")
const DT := Sim.DT


func _initialize() -> void:
	_run.call_deferred()


func _build_jobs(mc_count: int) -> Array:
	var jobs: Array = []
	var winds := [3.0, 5.0, 7.5]

	# ---- DEEL A1: Lij-zitten vs. verlijeren & roll-tack hypothese (alle 3 windsterktes) ----
	var hike_profiles := [
		{"tag": "hike_continu_lij_sterk", "h0": -0.85, "h1": -0.85, "h2": -0.85, "auto": false},
		{"tag": "hike_continu_lij_licht", "h0": -0.35, "h1": -0.35, "h2": -0.35, "auto": false},
		{"tag": "hike_vlak",              "h0":  0.00, "h1":  0.00, "h2":  0.00, "auto": false},
		{"tag": "hike_continu_loef_licht","h0":  0.35, "h1":  0.35, "h2":  0.35, "auto": false},
		{"tag": "hike_continu_loef_sterk","h0":  0.85, "h1":  0.85, "h2":  0.85, "auto": false},
		{"tag": "hike_roll_mild",         "h0": -0.40, "h1":  0.00, "h2":  0.50, "auto": false},
		{"tag": "hike_roll_deep",         "h0": -0.85, "h1": -0.20, "h2":  0.85, "auto": false},
		{"tag": "hike_laat_verzit",       "h0": -0.45, "h1": -0.60, "h2": -0.55, "auto": false},
		{"tag": "hike_auto",              "h0":  0.00, "h1":  0.00, "h2":  0.00, "auto": true},
	]
	for ws in winds:
		for hp in hike_profiles:
			var j := _base_cfg(ws)
			j["group"] = "hyp_hike"
			j["tag"] = hp["tag"]
			j["hike_p0"] = hp["h0"]
			j["hike_p1"] = hp["h1"]
			j["hike_p2"] = hp["h2"]
			j["auto_hike"] = hp["auto"]
			jobs.append(j)

	# ---- DEEL A2: Voor/achter trim (alle 3 windsterktes) ----
	var trims := [
		{"tag": "trim_achter_sterk", "t0": -0.75, "t2": -0.75},
		{"tag": "trim_achter_licht", "t0": -0.35, "t2": -0.35},
		{"tag": "trim_midden",       "t0":  0.00, "t2":  0.00},
		{"tag": "trim_voor_licht",   "t0":  0.35, "t2":  0.35},
		{"tag": "trim_voor_sterk",   "t0":  0.75, "t2":  0.75},
		{"tag": "trim_dyn_inzet_voor_uit_mid", "t0": 0.45, "t2": 0.00},
		{"tag": "trim_dyn_inzet_mid_uit_voor", "t0": 0.00, "t2": 0.40},
	]
	for ws in winds:
		for tr in trims:
			var j := _base_cfg(ws)
			j["group"] = "hyp_trim"
			j["tag"] = tr["tag"]
			j["trim_p0"] = tr["t0"]
			j["trim_p2"] = tr["t2"]
			jobs.append(j)

	# ---- DEEL A3: Roeruitslag (alle 3 windsterktes) ----
	for ws in winds:
		for rv in [0.28, 0.42, 0.55, 0.70, 0.85, 1.00]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_rudder"
			j["tag"] = "rud_%.0f" % (rv * 100.0)
			j["rud_p0"] = rv
			j["rud_p1"] = rv
			jobs.append(j)
		# Ook: roer niet recht tijdens aanspringen (te vroeg bijsturen)
		for sr in [0.0, 0.35, 0.70]:
			var j2 := _base_cfg(ws)
			j2["group"] = "hyp_rudder_exit"
			j2["tag"] = "exit_rud_%.0f" % (sr * 100.0)
			j2["exit_rud_bias"] = sr
			jobs.append(j2)

	# ---- DEEL A4: Zeildruk, fok bak, aanspringen & zwaard (alle 3 windsterktes) ----
	for ws in winds:
		for mb in [0.18, 0.35, 0.65, 0.92]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_main_bak"
			j["tag"] = "main_bak_%.2f" % mb
			j["main_bak"] = mb
			jobs.append(j)
		# Grootzeil losgooien tijdens oploeven vs op druk houden
		for p0s in [0.18, 0.45, 0.85]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_main_luff"
			j["tag"] = "main_luff_%.2f" % p0s
			j["main_p0_end"] = p0s
			jobs.append(j)
		# Fok bak hoek
		for ba in [-5.0, -14.0, -20.0, -30.0, -42.0]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_bak_angle"
			j["tag"] = "bak_%.0f" % absf(ba)
			j["bak_until"] = ba
			jobs.append(j)
		# Aanspring-duur (direct strak 0.2s vs rustig 2.5s vs traag 5.0s) & fok-delay
		for ad in [0.2, 1.2, 2.5, 4.2]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_aanspring"
			j["tag"] = "aanspring_%.1fs" % ad
			j["main_dur"] = ad
			j["jib_delay"] = ad * 0.45
			j["jib_dur"] = maxf(0.2, ad * 0.8)
			jobs.append(j)
		# Zwaard half op / op
		for bd in [1.0, 0.5, 0.0]:
			var j := _base_cfg(ws)
			j["group"] = "hyp_board"
			j["tag"] = "board_%.1f" % bd
			j["board"] = bd
			jobs.append(j)

	# ---- DEEL A5: Windvlaag-scenario's tijdens overstag (5.0 & 7.5 m/s) ----
	# Vlaag van +45% + draaiing (0°, +12° ruimend, -12° schralend) tijdens aanspringen (t=8.5..13.5 s)
	var gust_scenarios := [
		{"gtag": "vlaag_recht",     "amp": 0.45, "shift":   0.0},
		{"gtag": "vlaag_ruimend",   "amp": 0.45, "shift":  12.0},
		{"gtag": "vlaag_schralend", "amp": 0.45, "shift": -12.0},
	]
	var gust_responses := [
		{"rtag": "geen_reactie",  "ease": 0.00, "hike": 0.00, "luff": 0.0},
		{"rtag": "schoot_vieren", "ease": 0.22, "hike": 0.00, "luff": 0.0},
		{"rtag": "loef_hangen",   "ease": 0.00, "hike": 0.90, "luff": 0.0},
		{"rtag": "combi_loef_vier","ease": 0.18, "hike": 0.85, "luff": 0.0},
		{"rtag": "iets_oploeven", "ease": 0.08, "hike": 0.65, "luff": 7.0},
		{"rtag": "blijf_lij",     "ease": 0.00, "hike": -0.60, "luff": 0.0},
	]
	for ws in [5.0, 7.5]:
		for gs in gust_scenarios:
			for gr in gust_responses:
				var j := _base_cfg(ws)
				j["group"] = "hyp_gust"
				j["tag"] = "%s__%s" % [gs["gtag"], gr["rtag"]]
				j["gust_t0"] = 7.5
				j["gust_dur"] = 5.0
				j["gust_amp"] = gs["amp"]
				j["gust_shift"] = gs["shift"]
				j["gust_ease"] = gr["ease"]
				j["gust_hike"] = gr["hike"]
				j["gust_luff"] = gr["luff"]
				j["auto_hike"] = false
				jobs.append(j)

	# ---- DEEL B: Monte Carlo (random starts + random dynamisch gewicht/stuur/zeil) ----
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261223
	for i in range(mc_count):
		var ws: float = winds[i % winds.size()]
		var j := _base_cfg(ws)
		j["group"] = "monte_carlo"
		j["tag"] = "mc_%04d" % i
		j["start_twa"] = rng.randf_range(44.0, 68.0)
		j["start_u"] = rng.randf_range(0.75, 2.30) * (0.75 + 0.06 * ws)
		j["pos_x"] = rng.randf_range(-18.0, 18.0)
		j["pos_z"] = rng.randf_range(-18.0, 18.0)
		j["sim_t0"] = rng.randf_range(0.0, 40.0)
		j["gust_enabled"] = (i % 2 == 1)
		j["auto_hike"] = false
		j["hike_p0"] = rng.randf_range(-0.90, 0.90)
		j["hike_p1"] = rng.randf_range(-0.90, 0.90)
		j["hike_p2"] = rng.randf_range(-0.90, 0.90)
		j["trim_p0"] = rng.randf_range(-0.75, 0.75)
		j["trim_p2"] = rng.randf_range(-0.75, 0.75)
		j["rud_p0"] = rng.randf_range(0.28, 1.00)
		j["rud_p1"] = rng.randf_range(0.28, 1.00)
		j["main_bak"] = rng.randf_range(0.16, 0.95)
		j["main_p0_end"] = rng.randf_range(0.14, 0.85)
		j["bak_until"] = rng.randf_range(-42.0, -6.0)
		j["main_dur"] = rng.randf_range(0.2, 4.5)
		j["jib_delay"] = rng.randf_range(0.0, 2.5)
		j["jib_dur"] = rng.randf_range(0.3, 3.5)
		j["jib_start"] = rng.randf_range(0.25, 0.80)
		j["exit_rud_bias"] = rng.randf_range(0.0, 0.55) if rng.randf() < 0.35 else 0.0
		jobs.append(j)

	return jobs


func _base_cfg(ws: float) -> Dictionary:
	return {
		"wind_speed": ws,
		"wind_from_deg": 225.0,
		"start_twa": 54.0,
		"start_u": 1.15 if ws <= 3.5 else (1.55 if ws <= 6.0 else 1.85),
		"pos_x": 0.0,
		"pos_z": 0.0,
		"sim_t0": 0.0,
		"gust_enabled": false,
		"gust_t0": -1.0,
		"gust_dur": 0.0,
		"gust_amp": 0.0,
		"gust_shift": 0.0,
		"gust_ease": 0.0,
		"gust_hike": 0.0,
		"gust_luff": 0.0,
		"auto_hike": false,
		"hike_p0": -0.30,
		"hike_p1": 0.0,
		"hike_p2": 0.45,
		"trim_p0": 0.0,
		"trim_p2": 0.0,
		"rud_p0": 0.55,
		"rud_p1": 0.55,
		"main_p0_end": 0.16,
		"main_bak": 0.22,
		"bak_until": -18.0,
		"bak_min_t": 0.6,
		"main_dur": 2.5,
		"jib_delay": 1.2,
		"jib_dur": 2.0,
		"jib_start": 0.42,
		"exit_rud_bias": 0.0,
		"board": 1.0,
		"target_twa": -52.0,
	}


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

	var upw := Sim.upwind_vec(wf_rad)
	var lat_new := Vector2(-upw.y, upw.x) # + = leeward on new starboard-wind/port-wind? we compute dynamically on exit
	var p_start := Vector2(phys.pos.x, phys.pos.z)
	var p_tack_start := p_start
	var p_exit := p_start

	var phase := -1 # -1 = aanloop (0..4s), 0 = oploeven, 1 = fok bak, 2 = aanspringen, 3 = hold
	var bak_t := 0.0
	var aan_t := 0.0
	var exit_t := -1.0
	var crossed_t := -1.0
	var err_i := 0.0

	var min_u := 99.0
	var u_exit8 := 0.0
	var u_end := 0.0
	var lee_sum := 0.0
	var lee_n := 0
	var max_lee := 0.0
	var max_heel := 0.0
	var heel_p0_sum := 0.0
	var heel_p0_n := 0
	var heel_p2_sum := 0.0
	var heel_p2_n := 0
	var max_cb_sep := 0.0
	var cb_sep_sum := 0.0
	var cb_sep_n := 0
	var max_rud_sep := 0.0
	var max_rud_vent := 0.0
	var lat_drift_8 := 0.0
	var upw_post8 := 0.0
	var exit_recorded_8 := false
	var nan_hit := false
	var gybe_hit := false
	var det := ManoeuvreDetector.new()
	var tack_ok := false

	var t := 0.0
	var total_t := 18.0
	while t < total_t:
		var g_env := 0.0
		if float(cfg["gust_dur"]) > 0.0:
			g_env = Sim.apply_targeted_gust(
				env, ws, wf_rad, t,
				float(cfg["gust_t0"]), float(cfg["gust_dur"]),
				float(cfg["gust_amp"]), float(cfg["gust_shift"])
			)

		var inp := DemoAutopilot.default_input()
		inp["board"] = float(cfg["board"])
		var cur_twa := Sim.signed_twa_deg(phys, env)
		# Sign convention: hike_z > 0 = stuurboord. When cur_twa > 0 (wind from SB), SB (+1) is loef, BB (-1) is lij!
		# So loef_sign = +1 if cur_twa >= 0 else -1. cfg hike > 0 = loef, < 0 = lij!
		var loef_sign := 1.0 if cur_twa >= 0.0 else -1.0

		if t < 3.0:
			# Aanloop aan de wind
			var target_hdg := fposmod(env.wind_from - deg_to_rad(float(cfg["start_twa"])), TAU)
			var err := wrapf(target_hdg - phys.get_compass_heading(), -PI, PI)
			err_i = clampf(err_i + err * DT, -0.4, 0.4)
			var r := phys.pilot_helm(clampf(err * 2.2 + err_i * 0.8 + phys.r * 1.4, -0.7, 0.7))
			inp["rudder"] = r; inp["player"] = r
			inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22
			inp["auto_hike"] = bool(cfg["auto_hike"])
			inp["crew_hike_z"] = loef_sign * 0.55 if not bool(cfg["auto_hike"]) else 0.0
			inp["crew_trim_x"] = float(cfg["trim_p0"])
		else:
			if phase == -1:
				phase = 0
				p_tack_start = Vector2(phys.pos.x, phys.pos.z)
			if phase == 0:
				if cur_twa < 0.0:
					phase = 1
					bak_t = 0.0
					crossed_t = t
				else:
					var frac := clampf(1.0 - absf(cur_twa) / maxf(25.0, float(cfg["start_twa"])), 0.0, 1.0)
					inp["sheet"] = lerpf(0.22, float(cfg["main_p0_end"]), frac)
					inp["jib_sheet"] = lerpf(0.46, 0.28, frac)
					inp["jib_mode"] = "normal"
					inp["rudder"] = phys.pilot_helm(float(cfg["rud_p0"]))
					inp["player"] = inp["rudder"]
					inp["auto_hike"] = bool(cfg["auto_hike"])
					inp["crew_hike_z"] = loef_sign * float(cfg["hike_p0"])
					inp["crew_trim_x"] = float(cfg["trim_p0"])
			if phase == 1:
				bak_t += DT
				inp["sheet"] = float(cfg["main_bak"])
				inp["jib_sheet"] = 0.15
				inp["jib_mode"] = "bak"
				inp["rudder"] = phys.pilot_helm(float(cfg["rud_p1"]))
				inp["player"] = inp["rudder"]
				inp["auto_hike"] = bool(cfg["auto_hike"])
				# In fase 1 op nieuwe boeg (cur_twa < 0) is loef_sign = -1 (BB)
				inp["crew_hike_z"] = loef_sign * float(cfg["hike_p1"])
				inp["crew_trim_x"] = lerpf(float(cfg["trim_p0"]), float(cfg["trim_p2"]), clampf(bak_t / 1.5, 0.0, 1.0))
				if (cur_twa <= float(cfg["bak_until"]) and bak_t >= float(cfg["bak_min_t"])) or bak_t > 6.5:
					phase = 2
					aan_t = 0.0
					exit_t = t
					p_exit = Vector2(phys.pos.x, phys.pos.z)
			elif phase == 2:
				aan_t += DT
				var rud_b := float(cfg["exit_rud_bias"])
				inp["rudder"] = phys.pilot_helm(rud_b) if rud_b > 0.01 else 0.0
				inp["player"] = inp["rudder"]
				inp["jib_mode"] = "normal"
				var mf := clampf(aan_t / maxf(0.15, float(cfg["main_dur"])), 0.0, 1.0)
				var jf := clampf((aan_t - float(cfg["jib_delay"])) / maxf(0.15, float(cfg["jib_dur"])), 0.0, 1.0)
				inp["sheet"] = lerpf(float(cfg["main_bak"]), 0.22, mf)
				inp["jib_sheet"] = lerpf(float(cfg["jib_start"]), 0.22, jf)
				inp["auto_hike"] = bool(cfg["auto_hike"])
				inp["crew_hike_z"] = loef_sign * float(cfg["hike_p2"])
				inp["crew_trim_x"] = float(cfg["trim_p2"])
				if aan_t >= maxf(float(cfg["main_dur"]), float(cfg["jib_delay"]) + float(cfg["jib_dur"])):
					phase = 3
					err_i = 0.0
			elif phase == 3:
				var tgt := float(cfg["target_twa"]) + (float(cfg["gust_luff"]) * g_env)
				var target_hdg := fposmod(env.wind_from - deg_to_rad(tgt), TAU)
				var err := wrapf(target_hdg - phys.get_compass_heading(), -PI, PI)
				err_i = clampf(err_i + err * DT, -0.4, 0.4)
				var r := phys.pilot_helm(clampf(err * 2.2 + err_i * 0.8 + phys.r * 1.4, -0.75, 0.75))
				inp["rudder"] = r; inp["player"] = r
				inp["sheet"] = 0.22; inp["jib_sheet"] = 0.22
				inp["jib_mode"] = "normal"
				inp["auto_hike"] = bool(cfg["auto_hike"])
				inp["crew_hike_z"] = loef_sign * float(cfg["hike_p2"])
				inp["crew_trim_x"] = float(cfg["trim_p2"])

		# Pas expliciete vlaag-reactie toe tijdens gerichte windvlaag
		if g_env > 0.05 and phase >= 2:
			inp["sheet"] = clampf(float(inp["sheet"]) + float(cfg["gust_ease"]) * g_env, 0.15, 0.95)
			if absf(float(cfg["gust_hike"])) > 0.01:
				inp["auto_hike"] = false
				inp["crew_hike_z"] = loef_sign * float(cfg["gust_hike"])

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
			elif str(ev["type"]) == "gijp" or str(ev["type"]) == "klapgijp":
				gybe_hit = true

		# Telemetrie vanaf start overstag (t >= 3.0)
		if t >= 3.0:
			min_u = minf(min_u, phys.u)
			var h_deg := absf(rad_to_deg(phys.phi))
			max_heel = maxf(max_heel, h_deg)
			max_rud_sep = maxf(max_rud_sep, phys.rudder_sep)
			max_rud_vent = maxf(max_rud_vent, phys.rudder_ventilation)
			if phase == 0:
				heel_p0_sum += h_deg; heel_p0_n += 1
			if exit_t > 0.0 and t <= exit_t + 8.0:
				var lee := Sim.leeway_deg(phys)
				lee_sum += lee; lee_n += 1
				max_lee = maxf(max_lee, lee)
				var cbs := Sim.cb_sep_max(phys)
				max_cb_sep = maxf(max_cb_sep, cbs)
				cb_sep_sum += cbs; cb_sep_n += 1
				heel_p2_sum += h_deg; heel_p2_n += 1
				var f3 := phys.get_forward_xz()
				var fn := Vector2(f3.x, f3.z).normalized()
				var port := Vector2(fn.y, -fn.x)
				# zijwaartse drift loodrecht op boeg (v-component)
				lat_drift_8 += absf(phys.v) * DT
			if exit_t > 0.0 and not exit_recorded_8 and t >= exit_t + 8.0:
				exit_recorded_8 = true
				u_exit8 = phys.u
				upw_post8 = (Vector2(phys.pos.x, phys.pos.z) - p_exit).dot(upw)

	var p_end := Vector2(phys.pos.x, phys.pos.z)
	u_end = phys.u
	if exit_t > 0.0 and not exit_recorded_8:
		u_exit8 = phys.u
		upw_post8 = (p_end - p_exit).dot(upw)

	return {
		"manoeuvre": "overstag",
		"group": cfg["group"],
		"tag": cfg["tag"],
		"ws": ws,
		"start_twa": cfg["start_twa"],
		"start_u": cfg["start_u"],
		"gust_enabled": cfg["gust_enabled"],
		"gust_amp": cfg["gust_amp"],
		"gust_shift": cfg["gust_shift"],
		"auto_hike": cfg["auto_hike"],
		"hike_p0": cfg["hike_p0"],
		"hike_p1": cfg["hike_p1"],
		"hike_p2": cfg["hike_p2"],
		"trim_p0": cfg["trim_p0"],
		"trim_p2": cfg["trim_p2"],
		"rud_p0": cfg["rud_p0"],
		"rud_p1": cfg["rud_p1"],
		"main_bak": cfg["main_bak"],
		"main_p0_end": cfg["main_p0_end"],
		"bak_until": cfg["bak_until"],
		"main_dur": cfg["main_dur"],
		"jib_delay": cfg["jib_delay"],
		"exit_rud_bias": cfg["exit_rud_bias"],
		"board": cfg["board"],
		"tack_ok": tack_ok and not nan_hit and exit_t > 0.0,
		"gybe_hit": gybe_hit,
		"nan_hit": nan_hit,
		"tack_dur_s": (exit_t - 3.0) if exit_t > 0.0 else -1.0,
		"upwind_gain_m": (p_end - p_tack_start).dot(upw),
		"upw_post8_m": upw_post8,
		"min_u": min_u if min_u < 50.0 else 0.0,
		"u_exit8": u_exit8,
		"u_end": u_end,
		"avg_lee_deg": (lee_sum / float(lee_n)) if lee_n > 0 else 0.0,
		"max_lee_deg": max_lee,
		"lat_drift_8m": lat_drift_8,
		"max_heel_deg": max_heel,
		"heel_p0_deg": (heel_p0_sum / float(heel_p0_n)) if heel_p0_n > 0 else 0.0,
		"heel_p2_deg": (heel_p2_sum / float(heel_p2_n)) if heel_p2_n > 0 else 0.0,
		"max_cb_sep": max_cb_sep,
		"avg_cb_sep": (cb_sep_sum / float(cb_sep_n)) if cb_sep_n > 0 else 0.0,
		"max_rud_sep": max_rud_sep,
		"max_rud_vent": max_rud_vent,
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
