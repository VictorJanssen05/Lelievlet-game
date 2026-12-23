extends SceneTree
## Headless 6-DOF Man-over-Boord (MOB) simulaties voor de Zeilkennisbank.
## Optimalisatie: compactheid van de manoeuvre (kleinste max afstand & footprint + korte reddingstijd)
## én lage naderingssnelheid aan loefzijde achter de zijstag, vanaf alle 3 hoofdkoersen
## (aan de wind 55°, halve wind 90°, ruime wind 135°).

const Sim := preload("res://tools/knowledge_sim/sim_common.gd")
const DT := Sim.DT


func _initialize() -> void:
	_run.call_deferred()


func _base_cfg(ws: float, start_twa: float = 75.0) -> Dictionary:
	return {
		"wind_speed": ws,
		"wind_from_deg": 225.0,
		"start_twa": start_twa,
		"start_u": 1.35 if ws <= 3.5 else (1.85 if ws <= 6.0 else 2.20),
		"sim_t0": 0.0,
		"gust_enabled": false,
		"gust_t0": -1.0,
		"gust_dur": 0.0,
		"gust_amp": 0.0,
		"gust_shift": 0.0,
		"p1_hike": 0.90,         # + = loef (versnelt afvallen!), - = lij
		"p1_trim": 0.0,
		"p1_run_lengths": 4.5,   # aantal bootlengtes (~5.6 m) voor de wind
		"dwars_deg": 90.0,       # dwarspeiling hoek (90° = exact dwars)
		"tack_main_bak": 0.22,
		"tack_bak_until": -18.0,
		"slip_hike": 0.40,       # + = loef op de sliplijn
		"slip_trim": 0.0,
		"brake_start_m": 15.0,
		"target_spd": 0.35,
		"board": 1.0,
	}


func _build_jobs(mc_count: int) -> Array:
	var jobs: Array = []
	var winds := [3.0, 5.0, 7.5]
	var courses := [
		{"tag": "aan_de_wind", "twa": 55.0},
		{"tag": "halve_wind",  "twa": 90.0},
		{"tag": "ruime_wind",  "twa": 135.0},
	]

	for ws in winds:
		# 1. Startkoers-vergelijking (aan de wind / halve wind / ruime wind)
		for co in courses:
			for rl in [2.5, 4.0, 5.5]:
				var j := _base_cfg(ws, co["twa"])
				j["group"] = "hyp_course_compact"
				j["tag"] = "%s_rl%.1f" % [co["tag"], rl]
				j["p1_run_lengths"] = rl
				jobs.append(j)
		# 2. Fase-1 gewicht (loef vs midden vs lij bij snel afvallen)
		for hk in [-0.80, 0.0, 0.90]:
			var j := _base_cfg(ws, 75.0)
			j["group"] = "hyp_p1_hike"
			j["tag"] = "p1_hike_%+.0f" % (hk * 100.0)
			j["p1_hike"] = hk
			jobs.append(j)
		# 3. Dwarspeiling hoek (75°..105°)
		for dw in [75.0, 90.0, 105.0]:
			var j := _base_cfg(ws, 75.0)
			j["group"] = "hyp_dwarspeiling"
			j["tag"] = "dwars_%.0f" % dw
			j["dwars_deg"] = dw
			jobs.append(j)
		# 4. Sliplijn-gewicht & rem-afstand
		for hk in [-0.75, 0.0, 0.75]:
			var j := _base_cfg(ws, 75.0)
			j["group"] = "hyp_slip_hike"
			j["tag"] = "slip_hike_%+.0f" % (hk * 100.0)
			j["slip_hike"] = hk
			jobs.append(j)
		for tx in [-0.70, 0.0, 0.70]:
			var j := _base_cfg(ws, 75.0)
			j["group"] = "hyp_slip_trim"
			j["tag"] = "slip_trim_%+.0f" % (tx * 100.0)
			j["slip_trim"] = tx
			jobs.append(j)
		for bs in [9.0, 15.0, 21.0]:
			var j := _base_cfg(ws, 75.0)
			j["group"] = "hyp_brake_dist"
			j["tag"] = "brake_%.0fm" % bs
			j["brake_start_m"] = bs
			jobs.append(j)

	# 5. Windvlaag tijdens sliplijn (5.0 & 7.5 m/s)
	for ws in [5.0, 7.5]:
		for sh in [0.0, 12.0, -12.0]:
			var j := _base_cfg(ws, 75.0)
			j["group"] = "hyp_gust"
			j["tag"] = "sh%+.0f" % sh
			j["gust_t0"] = 36.0
			j["gust_dur"] = 8.0
			j["gust_amp"] = 0.45
			j["gust_shift"] = sh
			jobs.append(j)

	# 6. Monte Carlo over alle 3 startkoersen + random snelheid, windvlagen & dynamisch gewicht
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261227
	for i in range(mc_count):
		var ws: float = winds[i % winds.size()]
		var co: Dictionary = courses[(i / winds.size()) % courses.size()]
		var j := _base_cfg(ws, float(co["twa"]) + rng.randf_range(-10.0, 10.0))
		j["group"] = "monte_carlo"
		j["tag"] = "mc_%s_%04d" % [co["tag"], i]
		j["start_u"] = rng.randf_range(0.90, 2.40) * (0.8 + 0.04 * ws)
		j["sim_t0"] = rng.randf_range(0.0, 40.0)
		j["gust_enabled"] = (i % 2 == 1)
		j["p1_hike"] = rng.randf_range(-0.85, 0.90)
		j["p1_trim"] = rng.randf_range(-0.70, 0.70)
		j["p1_run_lengths"] = rng.randf_range(2.2, 6.5)
		j["dwars_deg"] = rng.randf_range(72.0, 108.0)
		j["tack_main_bak"] = rng.randf_range(0.18, 0.90)
		j["tack_bak_until"] = rng.randf_range(-34.0, -12.0)
		j["slip_hike"] = rng.randf_range(-0.85, 0.85)
		j["slip_trim"] = rng.randf_range(-0.70, 0.70)
		j["brake_start_m"] = rng.randf_range(8.0, 22.0)
		jobs.append(j)

	return jobs


func _sim_one(world: Dictionary, cfg: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]
	var lake: LakeData = world["lake"]
	var phys: BoatPhysics = world["phys"]

	var ws := float(cfg["wind_speed"])
	var wf_deg := float(cfg["wind_from_deg"])
	var wf_rad := deg_to_rad(wf_deg)
	var stwa := float(cfg["start_twa"])
	var sh0 := 0.24 if stwa < 70.0 else (0.45 if stwa < 110.0 else 0.70)
	Sim.setup_boat(
		world, ws, wf_deg, stwa, float(cfg["start_u"]),
		sh0, sh0, Vector2.ZERO,
		bool(cfg["gust_enabled"]), float(cfg["sim_t0"])
	)
	var mob_pos := Vector2(phys.pos.x, phys.pos.z)
	var det := ManoeuvreDetector.new()

	var phase := 0 # 0: bear away (fok bak+loef), 1: run downwind N lengths, 2: luff to 55° & dwarspeiling, 3: tack + aanspringen, 4: sliplijn to MOB
	var phase_t := 0.0
	var tack_phase := 0
	var bak_t := 0.0
	var aan_t := 0.0
	var err_i := 0.0
	var p1_bear_s := 0.0
	var gybe_p1 := false
	var tack_ok := false
	var nan_hit := false

	var max_dist := 0.0
	var min_x := mob_pos.x; var max_x := mob_pos.x
	var min_z := mob_pos.y; var max_z := mob_pos.y
	var best_d := 999.0
	var best_spd := 99.0
	var best_t := -1.0
	var best_cas_stbd := 0.0
	var best_twa := 0.0
	var ran_over := false
	var run_target_m := float(cfg["p1_run_lengths"]) * 5.6

	var t := 0.0
	var max_t := 88.0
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
		var loef_sign := 1.0 if cur_twa >= 0.0 else -1.0
		var pos2 := Vector2(phys.pos.x, phys.pos.z)
		var to_mob := mob_pos - pos2
		var dist_mob := to_mob.length()
		max_dist = maxf(max_dist, dist_mob)
		min_x = minf(min_x, pos2.x); max_x = maxf(max_x, pos2.x)
		min_z = minf(min_z, pos2.y); max_z = maxf(max_z, pos2.y)

		phase_t += DT
		if phase == 0:
			# Direct afvallen naar voor de wind (~158°, geen gijp!)
			inp["sheet"] = 0.85; inp["jib_sheet"] = 0.40; inp["jib_mode"] = "bak"
			inp["rudder"] = -1.0; inp["player"] = -1.0
			inp["crew_hike_z"] = loef_sign * float(cfg["p1_hike"])
			inp["crew_trim_x"] = float(cfg["p1_trim"])
			if cur_twa >= 152.0 or cur_twa < -140.0 or phase_t >= 5.0:
				p1_bear_s = phase_t
				phase = 1; phase_t = 0.0; err_i = 0.0
		elif phase == 1:
			# Voor de wind doorvaren tot run_target_m afstand (zonder gijp: TWA 162°)
			var th := fposmod(env.wind_from - deg_to_rad(162.0), TAU)
			var err := wrapf(th - phys.get_compass_heading(), -PI, PI)
			err_i = clampf(err_i + err * DT, -0.4, 0.4)
			var r := phys.pilot_helm(clampf(err * 1.8 + err_i * 0.5 + phys.r * 1.6, -0.65, 0.65))
			inp["rudder"] = r; inp["player"] = r
			inp["sheet"] = 0.80; inp["jib_sheet"] = 0.72; inp["jib_mode"] = "normal"
			inp["crew_hike_z"] = 0.0
			if dist_mob >= run_target_m or phase_t >= 18.0:
				phase = 2; phase_t = 0.0; err_i = 0.0
		elif phase == 2:
			# Oploeven tot hoog aan de wind (55°) en doorvaren tot dwarspeiling
			var tgt := lerpf(150.0, 55.0, clampf(phase_t / 5.5, 0.0, 1.0))
			var th := fposmod(env.wind_from - deg_to_rad(tgt), TAU)
			var err := wrapf(th - phys.get_compass_heading(), -PI, PI)
			err_i = clampf(err_i + err * DT, -0.4, 0.4)
			var r := phys.pilot_helm(clampf(err * 2.2 + err_i * 0.8 + phys.r * 1.4, -0.75, 0.75))
			inp["rudder"] = r; inp["player"] = r
			inp["sheet"] = lerpf(0.65, 0.24, clampf(phase_t / 5.5, 0.0, 1.0))
			inp["jib_sheet"] = lerpf(0.60, 0.25, clampf(phase_t / 5.5, 0.0, 1.0))
			inp["crew_hike_z"] = loef_sign * 0.50
			# Check dwarspeiling: hoek tussen boeg-voorwaarts en vector naar MOB (stuurboord-zijde)
			var f3 := phys.get_forward_xz()
			var fn := Vector2(f3.x, f3.z).normalized()
			var rel_ang := rad_to_deg(acos(clampf(fn.dot(to_mob.normalized()), -1.0, 1.0))) if dist_mob > 0.5 else 0.0
			# Wanneer we op aan de wind liggen (~55°) en de MOB op/voorbij dwarspeiling ligt (rel_ang <= dwars_deg als we voorbij zeilen, of >= dwars_deg afhankelijk van geometrie)
			# Bij SB-wind (twa +55°) ligt de MOB aan SB-zijde; we varen schuin omhoog en als MOB dwars (90°) aan SB zit, gaan we overstag!
			if phase_t >= 5.5 and (rel_ang >= float(cfg["dwars_deg"]) or phase_t >= 16.0):
				phase = 3; phase_t = 0.0; tack_phase = 0; bak_t = 0.0; aan_t = 0.0
		elif phase == 3:
			# Overstag + aanspringen
			if tack_phase == 0:
				if cur_twa < 0.0:
					tack_phase = 1; bak_t = 0.0
				else:
					inp["sheet"] = 0.18; inp["jib_sheet"] = 0.35
					inp["rudder"] = phys.pilot_helm(0.56); inp["player"] = inp["rudder"]
					inp["crew_hike_z"] = loef_sign * -0.30
			elif tack_phase == 1:
				bak_t += DT
				inp["sheet"] = float(cfg["tack_main_bak"]); inp["jib_sheet"] = 0.15; inp["jib_mode"] = "bak"
				inp["rudder"] = phys.pilot_helm(0.56); inp["player"] = inp["rudder"]
				if (cur_twa <= float(cfg["tack_bak_until"]) and bak_t >= 0.6) or bak_t > 6.0:
					tack_phase = 2; aan_t = 0.0
			else:
				aan_t += DT
				inp["rudder"] = 0.0; inp["player"] = 0.0; inp["jib_mode"] = "normal"
				inp["sheet"] = lerpf(float(cfg["tack_main_bak"]), 0.24, clampf(aan_t / 2.5, 0.0, 1.0))
				inp["jib_sheet"] = lerpf(0.45, 0.24, clampf((aan_t - 1.2) / 2.0, 0.0, 1.0))
				inp["crew_hike_z"] = loef_sign * float(cfg["slip_hike"])
				inp["crew_trim_x"] = float(cfg["slip_trim"])
				if aan_t >= 3.2:
					phase = 4; phase_t = 0.0
		else:
			# Fase 4: Rechte sliplijn naar MOB, drenkeling aan loefzijde achter de zijstag
			var dir_t := to_mob.normalized() if dist_mob > 0.1 else Vector2.RIGHT
			var stbd_t := Vector2(-dir_t.y, dir_t.x)
			var lee_sign := 1.0 if cur_twa < 0.0 else -1.0
			# Mik 0.55 m aan lij van drenkeling zodat drenkeling aan loefzijde langszij komt
			var aim := mob_pos + stbd_t * (lee_sign * 0.55)
			var to_aim := aim - pos2
			var des_hdg := CourseLoader.dir_to_compass(to_aim.normalized()) if to_aim.length() > 0.3 else CourseLoader.dir_to_compass(dir_t)
			var err := wrapf(des_hdg - phys.get_compass_heading(), -PI, PI)
			var rud := phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.9, -0.50, 0.50)) if dist_mob > 1.2 else 0.0
			inp["rudder"] = rud; inp["player"] = rud
			inp["crew_hike_z"] = loef_sign * float(cfg["slip_hike"])
			inp["crew_trim_x"] = float(cfg["slip_trim"])
			var bstart := float(cfg["brake_start_m"])
			var frac := clampf((bstart - dist_mob) / maxf(1.0, bstart - 1.8), 0.0, 1.0)
			var cur_spd := sqrt(phys.u * phys.u + phys.v * phys.v)
			var sh := lerpf(0.24, 0.96, frac)
			if dist_mob < bstart and cur_spd > float(cfg["target_spd"]) + 0.15:
				sh = maxf(sh, clampf(0.45 + (cur_spd - float(cfg["target_spd"])) * 0.55, 0.0, 1.0))
			elif dist_mob < bstart and cur_spd < float(cfg["target_spd"]) - 0.12:
				sh = minf(sh, 0.34)
			inp["sheet"] = sh; inp["jib_sheet"] = clampf(sh + 0.02, 0.0, 1.0)

		phys.step(inp, env, lake, DT)
		env.sim_time += DT
		t += DT
		if Sim.is_bad_state(phys):
			nan_hit = true
			break

		det.update_from_physics(phys, env, DT, inp)
		for ev in det.pop_events():
			var et := str(ev["type"])
			if et == "overstag":
				tack_ok = true
			elif (et == "gijp" or et == "klapgijp") and phase <= 1:
				gybe_p1 = true

		if phase == 4 and t > 18.0:
			var spd := Sim.vel_world_xz(phys).length()
			var pnow := Vector2(phys.pos.x, phys.pos.z)
			var dm := pnow.distance_to(mob_pos)
			if dm < 0.70 and spd > 0.65:
				ran_over = true
			if dm < best_d:
				best_d = dm
				best_spd = spd
				best_t = t
				var f3 := phys.get_forward_xz()
				var fn := Vector2(f3.x, f3.z).normalized()
				var stbd := Vector2(-fn.y, fn.x)
				best_cas_stbd = (mob_pos - pnow).dot(stbd)
				best_twa = Sim.signed_twa_deg(phys, env)
			if dm < 2.2 and spd < 0.35 and phase_t > 4.0:
				break

	# Windward pickup check: als best_twa < 0 (wind van BB), dan is loef aan BB -> best_cas_stbd < 0!
	var windward_ok := (best_cas_stbd < 0.0) if best_twa < 0.0 else (best_cas_stbd > 0.0)
	var footprint := (max_x - min_x) * (max_z - min_z)
	var picked_up := (best_d <= 2.4 and best_spd <= 0.60 and not ran_over and not nan_hit)

	return {
		"manoeuvre": "mob",
		"group": cfg["group"],
		"tag": cfg["tag"],
		"ws": ws,
		"start_twa": stwa,
		"start_u": cfg["start_u"],
		"gust_enabled": cfg["gust_enabled"],
		"gust_amp": cfg["gust_amp"],
		"gust_shift": cfg["gust_shift"],
		"p1_hike": cfg["p1_hike"],
		"p1_trim": cfg["p1_trim"],
		"p1_run_lengths": cfg["p1_run_lengths"],
		"dwars_deg": cfg["dwars_deg"],
		"slip_hike": cfg["slip_hike"],
		"slip_trim": cfg["slip_trim"],
		"brake_start_m": cfg["brake_start_m"],
		"nan_hit": nan_hit,
		"tack_ok": tack_ok,
		"gybe_p1": gybe_p1,
		"p1_bear_s": p1_bear_s,
		"picked_up": picked_up,
		"ran_over": ran_over,
		"windward_ok": windward_ok,
		"best_dist_m": best_d if best_d < 500.0 else 99.0,
		"pickup_speed_ms": best_spd if best_spd < 50.0 else 9.9,
		"t_pickup_s": best_t,
		"max_dist_mob_m": max_dist,
		"footprint_area_m2": footprint,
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
