extends SceneTree
## Gerichte 6-DOF causale simulaties voor de 4 meest gemaakte MOB-fouten (M14):
##   1. Niet snel genoeg afvallen (fase 1: zacht roer, geen fok bak, grootzeil nog aangetrokken, aan lij)
##   2. Te VER of NIET VER GENOEG doorvaren voor de wind (1,2L te kort vs 6,0L te ver)
##   3. Fouten in inschatting dwarspeiling:
##        - te VROEG overstag (dwarspeiling 65° i.p.v. ~90°) -> haalt drenkeling niet in 1 slag / ver benedenwinds!
##        - te LAAT overstag (dwarspeiling 118° i.p.v. ~90°) -> te ruime lijn -> te hoge snelheid / lijzijde!
##   4. Aan-de-windse lijn uitvaren fouten (gelijk aan hogerwal):
##        - verlijeren NA de overstag (vol roer / lang bak / bijsturen bij aanspringen)
##        - verlijeren BIJ HET UITVAREN van de lijn (te vroeg helemaal los onder kritische snelheid / zigzag / aan lij)
## Getest op 2 Bft (3,0 m/s), 3 Bft (5,0 m/s) en 4-5 Bft (7,5 m/s).

const Sim := preload("res://tools/knowledge_sim/sim_common.gd")
const DT := Sim.DT


func _initialize() -> void:
	_run.call_deferred()


func _build_jobs() -> Array:
	return [
		# --- 3 Bft (5,0 m/s): referentie + alle 4 foutgroepen ---
		{"id": "mob50_ref_opt",           "ws": 5.0, "case": "ref",               "rl": 3.5, "dwars": 90.0},
		# Fout 1: Niet snel genoeg afvallen
		{"id": "mob50_f1_slow_bearaway",  "ws": 5.0, "case": "f1_slow_bearaway",  "rl": 3.5, "dwars": 90.0},
		# Fout 2: Te kort (1,2L) vs te ver (6,0L) voor de wind
		{"id": "mob50_f2_too_short_12L",  "ws": 5.0, "case": "ref",               "rl": 1.2, "dwars": 90.0},
		{"id": "mob50_f2_too_far_60L",    "ws": 5.0, "case": "ref",               "rl": 6.0, "dwars": 90.0},
		# Fout 3: Verkeerde inschatting dwarspeiling (te vroeg 62° vs te laat 118°)
		{"id": "mob50_f3_dwars_early_62", "ws": 5.0, "case": "ref",               "rl": 3.5, "dwars": 62.0},
		{"id": "mob50_f3_dwars_late_118", "ws": 5.0, "case": "ref",               "rl": 3.5, "dwars": 118.0},
		{"id": "mob50_f3_dwars_late_fast","ws": 5.0, "case": "f3_late_no_brake",  "rl": 3.5, "dwars": 118.0},
		# Fout 4: Aan-de-windse sliplijn fouten (gelijk aan hogerwal)
		{"id": "mob50_f4_post_tack_lee",  "ws": 5.0, "case": "f4_post_tack_lee",  "rl": 3.5, "dwars": 90.0},
		{"id": "mob50_f4_slip_loose_slow","ws": 5.0, "case": "f4_slip_loose_slow","rl": 3.5, "dwars": 90.0},
		{"id": "mob50_f4_slip_zigzag",    "ws": 5.0, "case": "f4_slip_zigzag",    "rl": 3.5, "dwars": 90.0},

		# --- 2 Bft (3,0 m/s) ---
		{"id": "mob30_ref_opt",           "ws": 3.0, "case": "ref",               "rl": 3.5, "dwars": 90.0},
		{"id": "mob30_f1_slow_bearaway",  "ws": 3.0, "case": "f1_slow_bearaway",  "rl": 3.5, "dwars": 90.0},
		{"id": "mob30_f2_too_short_12L",  "ws": 3.0, "case": "ref",               "rl": 1.2, "dwars": 90.0},
		{"id": "mob30_f3_dwars_early_62", "ws": 3.0, "case": "ref",               "rl": 3.5, "dwars": 62.0},

		# --- 4-5 Bft (7,5 m/s) ---
		{"id": "mob75_ref_opt",           "ws": 7.5, "case": "ref",               "rl": 3.5, "dwars": 90.0},
		{"id": "mob75_f1_slow_bearaway",  "ws": 7.5, "case": "f1_slow_bearaway",  "rl": 3.5, "dwars": 90.0},
		{"id": "mob75_f3_dwars_late_118", "ws": 7.5, "case": "f3_late_no_brake",  "rl": 3.5, "dwars": 118.0},
		{"id": "mob75_f4_slip_loose_slow","ws": 7.5, "case": "f4_slip_loose_slow","rl": 3.5, "dwars": 90.0},
	]


func _run_case(world: Dictionary, c: Dictionary) -> Dictionary:
	var env: EnvState = world["env"]; var lake: LakeData = world["lake"]; var phys: BoatPhysics = world["phys"]
	var ws := float(c["ws"]); var cname := str(c["case"])
	var rl := float(c["rl"]); var dwars_tgt := float(c["dwars"])
	var u0 := 1.45 if ws <= 3.5 else (1.85 if ws <= 6.0 else 2.20)
	Sim.setup_boat(world, ws, 225.0, 75.0, u0, 0.35, 0.35)
	var mob_pos := Vector2(phys.pos.x, phys.pos.z)

	var phase := 0; var pt := 0.0; var tp := 0; var bak_t := 0.0; var aan_t := 0.0
	var bear_away_s := -1.0; var downwind_dist_m := 0.0; var tack_rel_ang := -1.0; var tack_done_t := -1.0
	var pt_lee_sum := 0.0; var pt_lee_n := 0
	var slip_lee_sum := 0.0; var slip_lee_n := 0
	var slip_twa_sum := 0.0; var slip_twa_max := 0.0; var slip_twa_n := 0
	var max_d := 0.0; var best_d := 999.0; var best_spd := 99.0; var best_t := -1.0; var loef_ok := false
	var t := 0.0

	while t < 115.0:
		var inp := DemoAutopilot.default_input(); inp["auto_hike"] = false
		var cur_twa := Sim.signed_twa_deg(phys, env)
		var loef_s := 1.0 if cur_twa >= 0.0 else -1.0
		var pos2 := Vector2(phys.pos.x, phys.pos.z)
		var to_mob := mob_pos - pos2
		var dm := to_mob.length()
		max_d = maxf(max_d, dm); pt += DT

		if phase == 0:
			if cname == "f1_slow_bearaway":
				# Fout 1: zacht roer, geen fok bak, grootzeil blijft op 35% aangetrokken, gewicht aan lij!
				inp["sheet"] = 0.35; inp["jib_sheet"] = 0.35; inp["jib_mode"] = "normal"
				inp["rudder"] = -0.35; inp["player"] = -0.35
				inp["crew_hike_z"] = -loef_s * 0.70
			else:
				inp["sheet"] = 0.85; inp["jib_sheet"] = 0.40; inp["jib_mode"] = "bak"
				inp["rudder"] = -1.0; inp["player"] = -1.0
				inp["crew_hike_z"] = loef_s * 0.90
			if cur_twa >= 152.0 or pt >= 14.0:
				bear_away_s = t; phase = 1; pt = 0.0
		elif phase == 1:
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(162.0), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 1.8 + phys.r * 1.6, -0.65, 0.65))
			inp["player"] = inp["rudder"]; inp["sheet"] = 0.80; inp["jib_sheet"] = 0.72
			if dm >= rl * 5.6 or pt >= 22.0:
				downwind_dist_m = dm; phase = 2; pt = 0.0
		elif phase == 2:
			var tgt := lerpf(150.0, 55.0, clampf(pt / 5.5, 0.0, 1.0))
			var err := wrapf(fposmod(env.wind_from - deg_to_rad(tgt), TAU) - phys.get_compass_heading(), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.4, -0.75, 0.75))
			inp["player"] = inp["rudder"]; inp["sheet"] = lerpf(0.65, 0.24, clampf(pt / 5.5, 0.0, 1.0)); inp["jib_sheet"] = inp["sheet"]
			inp["crew_hike_z"] = loef_s * 0.50
			var f3 := phys.get_forward_xz()
			var rel_ang := rad_to_deg(acos(clampf(Vector2(f3.x, f3.z).normalized().dot(to_mob.normalized()), -1.0, 1.0))) if dm > 0.5 else 0.0
			if pt >= 4.0 and (rel_ang >= dwars_tgt or pt >= 22.0):
				tack_rel_ang = rel_ang; phase = 3; pt = 0.0; tp = 0; bak_t = 0.0; aan_t = 0.0
		elif phase == 3:
			var bad_t := cname == "f4_post_tack_lee"
			if tp == 0:
				if cur_twa < 0.0: tp = 1; bak_t = 0.0
				else:
					inp["sheet"] = 0.18; inp["jib_sheet"] = 0.35
					inp["rudder"] = phys.pilot_helm(0.98 if bad_t else 0.56); inp["player"] = inp["rudder"]
					if bad_t: inp["crew_hike_z"] = -loef_s * 0.80
			elif tp == 1:
				bak_t += DT; inp["sheet"] = 0.22; inp["jib_sheet"] = 0.15; inp["jib_mode"] = "bak"
				inp["rudder"] = phys.pilot_helm(0.98 if bad_t else 0.56); inp["player"] = inp["rudder"]
				var bu := -38.0 if bad_t else -20.0
				if (cur_twa <= bu and bak_t >= (1.5 if bad_t else 0.6)) or bak_t > 6.5:
					tp = 2; aan_t = 0.0; tack_done_t = t
			else:
				aan_t += DT
				if bad_t:
					inp["rudder"] = phys.pilot_helm(-0.75 if aan_t < 1.6 else 0.65); inp["player"] = inp["rudder"]
					inp["sheet"] = 0.14; inp["jib_sheet"] = 0.14; inp["crew_hike_z"] = -loef_s * 0.80
				else:
					inp["rudder"] = 0.0; inp["player"] = 0.0
					inp["sheet"] = 0.22; inp["jib_sheet"] = lerpf(0.42, 0.22, clampf((aan_t - 1.2) / 2.0, 0.0, 1.0))
					inp["crew_hike_z"] = loef_s * 0.45
				if aan_t >= 3.2: phase = 4; pt = 0.0
		else:
			var dir_t := to_mob.normalized() if dm > 0.1 else Vector2.RIGHT
			var lee_sign := 1.0 if cur_twa < 0.0 else -1.0
			var aim := mob_pos + Vector2(-dir_t.y, dir_t.x) * (lee_sign * 0.70)
			var err := wrapf(CourseLoader.dir_to_compass((aim - pos2).normalized()) - phys.get_compass_heading(), -PI, PI)
			if cname == "f4_slip_zigzag":
				err = wrapf(err + deg_to_rad(20.0 * sin(pt * 2.2)), -PI, PI)
			inp["rudder"] = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.9, -0.55, 0.55)) if dm > 1.2 else 0.0
			inp["player"] = inp["rudder"]; inp["crew_hike_z"] = loef_s * 0.45
			var brk := 13.0
			var frac := clampf((brk - dm) / maxf(1.0, brk - 1.5), 0.0, 1.0)
			var cur_spd := sqrt(phys.u * phys.u + phys.v * phys.v)
			if cname == "f4_slip_loose_slow":
				# Zeilen te vroeg helemaal los -> onder kritische snelheid & sterk verlijeren!
				inp["sheet"] = 1.00; inp["jib_sheet"] = 1.00
			elif cname == "f3_late_no_brake":
				# Te laat overstag op ruime lijn met te strakke zeilen -> schiet veel te hard voorbij!
				inp["sheet"] = 0.35; inp["jib_sheet"] = 0.35
			else:
				var sh := lerpf(0.22, 0.96, frac)
				if dm < brk and cur_spd > 0.45: sh = maxf(sh, clampf(0.45 + (cur_spd - 0.30) * 0.55, 0.0, 1.0))
				elif dm < brk and cur_spd < 0.25: sh = minf(sh, 0.30)
				inp["sheet"] = sh; inp["jib_sheet"] = clampf(sh + 0.02, 0.0, 1.0)

		phys.step(inp, env, lake, DT); env.sim_time += DT; t += DT
		var lee := Sim.leeway_deg(phys)
		if tack_done_t >= 0.0 and t <= tack_done_t + 5.0:
			pt_lee_sum += lee; pt_lee_n += 1
		if phase == 4:
			slip_lee_sum += lee; slip_lee_n += 1
			slip_twa_sum += absf(cur_twa); slip_twa_max = maxf(slip_twa_max, absf(cur_twa)); slip_twa_n += 1
			var spd := Sim.vel_world_xz(phys).length()
			var d_now := Vector2(phys.pos.x, phys.pos.z).distance_to(mob_pos)
			if d_now < best_d:
				best_d = d_now; best_spd = spd; best_t = t
				var f3 := phys.get_forward_xz(); var fn := Vector2(f3.x, f3.z).normalized()
				var cs := (mob_pos - Vector2(phys.pos.x, phys.pos.z)).dot(Vector2(-fn.y, fn.x))
				var tw := Sim.signed_twa_deg(phys, env)
				loef_ok = (cs < 0.0) if tw < 0.0 else (cs > 0.0)
			if d_now < 1.8 and spd < 0.32: break
	return {
		"id": c["id"], "ws": ws, "case": cname,
		"bearS": bear_away_s, "dwDist": downwind_dist_m, "dwars": tack_rel_ang,
		"best_d": best_d, "vPick": best_spd, "tPick": best_t, "maxD": max_d, "loef": loef_ok,
		"ptLee": pt_lee_sum / maxf(1.0, float(pt_lee_n)),
		"slipLee": slip_lee_sum / maxf(1.0, float(slip_lee_n)),
		"slipTwaAvg": slip_twa_sum / maxf(1.0, float(slip_twa_n)),
		"slipTwaMax": slip_twa_max,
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
