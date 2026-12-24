class_name RootCauseAnalyzer
extends RefCounted
## Diepe oorzaakanalyse (Root-Cause & Impact-Ranked Feedback Engine).
##
## Herkent uit de volledige vaartrace (en niet alleen het eindmoment!) zowel de meest voorkomende
## praktijkfouten als verborgen onderliggende oorzaken voor Hogerwal (M11), Lagerwal (M12) en
## MOB (M14), gekalibreerd op 1118 6-DOF simulaties (2 / 3 / 4–5 Bft + vlagen):
##
##   Hogerwal:
##     - Verlijeren NA de overstag (bijsturen bij aanspringen / vol roer / lang bak / lij)
##     - Verlijeren BIJ HET UITVAREN van de lijn (helemaal los onder kritische snelheid / zigzag / lij / knijpen)
##     - Te VROEG overstag (waardoor 2e overstag nodig is, of niet in 1 slag te bezeilen)
##     - Te LAAT overstag (waardoor te ruime lijn & te hoge snelheid / harde botsing)
##     - Verborgen: doodvallen in de overstag (te weinig aanloopvaart), zeilbalans (alleen grootzeil/fok los),
##       fok vergeten over te zetten (te lang bak), abrupte late opschieter, zwaard omhoog, voorin zitten.
##   Lagerwal:
##     - Al UIT DE WIND draaien tijdens grootzeil laten zakken (fok strak / al afvallen)
##     - Niet BOVEN HET MIKPUNT de manoeuvre beginnen (te vroeg of te laat langs steiger indraaien)
##     - Opdraai VERPESTEN (te laat, te vroeg, half roer, of te ver doordraaien voorbij parallel)
##     - Verborgen: geen fok bak (stuurloos wegdrijven), fok veel te vroeg gestreken (geen roerwerking),
##       te dicht bij lagerwal beginnen, grootzeil/fok nog gehesen.
##   MOB:
##     - Niet SNEL GENOEG afvallen (fase 1: geen bak, grootzeil niet los, zacht roer, gewicht aan lij)
##     - Te VER of NIET VER GENOEG doorvaren voor de wind (fase 2: < 2L te krap vs > 4,5L te grote lus)
##     - Fouten in inschatting DWARSPEILING (te vroeg < 76° -> niet te bezeilen/knijpen; te laat > 104° -> te ruim & te snel)
##     - Aan-de-windse lijn uitvaren fouten (gelijk aan hogerwal: verlijeren na overstag, verlijeren op sliplijn,
##       zeilen helemaal los onder kritische snelheid, knijpen, zwaard omhoog, voorin, te laat remmen)
##     - Verborgen: onbedoeld doorgijpen in fase 1, oploeven met losse zeilen (doodvallen in fase 2->3).
##
## Scenario-triage (altijd max 3 punten, gesorteerd op hoogste verbeterwinst):
##   - 'speed_only': bij harde botsing (bv. 7 km/u + 3 m naast mikpunt) -> ALLEEN snelheid & WAAROM, géén locatie!
##   - 'root_cause': bij onderliggende aanloop-/overstag-/verlijerfout -> echte oorzaak bovenaan, kleine symptomen weg.
##   - 'polish': bij nette aanleg (WSA 4 / EV-B / EV-C) -> fijne afstelling.

const TRACE_INTERVAL_S := 0.15


## Voegt één compact sample toe aan een manoeuvre-trace array.
static func record_sample(
	trace: Array,
	t: float,
	phys: BoatPhysics,
	env: EnvState,
	inp: Dictionary,
	dock_dist: float = -1.0,
	along_signed: float = 0.0,
	target_dist: float = -1.0,
	target_rel_angle_deg: float = -1.0
) -> void:
	if not trace.is_empty() and t - float(trace[trace.size() - 1]["t"]) < TRACE_INTERVAL_S:
		return
	var twa := rad_to_deg(wrapf(env.wind_from - phys.get_compass_heading(), -PI, PI))
	var spd := sqrt(phys.u * phys.u + phys.v * phys.v)
	var lee := absf(rad_to_deg(atan2(phys.v, maxf(0.10, absf(phys.u)))))
	trace.append({
		"t": t,
		"x": phys.pos.x,
		"z": phys.pos.z,
		"u": phys.u,
		"v": phys.v,
		"spd": spd,
		"twa": twa,
		"rud": float(inp.get("rudder", phys.rudder)),
		"sh": float(inp.get("sheet", phys.sheet)),
		"jsh": float(inp.get("jib_sheet", phys.jib_sheet)),
		"jmode": str(inp.get("jib_mode", "normal")),
		"board": float(inp.get("board", phys.board)),
		"mh": phys.main_hoist,
		"jh": phys.jib_hoist,
		"heel": rad_to_deg(phys.phi),
		"tx": float(inp.get("crew_trim_x", phys.crew_trim_x)),
		"hz": float(inp.get("crew_hike_z", phys.crew_hike_z)),
		"lee": lee,
		"dd": dock_dist,
		"along": along_signed,
		"td": target_dist,
		"trel": target_rel_angle_deg,
	})


## Extraheert rijke upstream-fase-metrics uit de volledige trace voor alle 11 praktijkfouten + verborgen fouten.
static func summarize_trace(trace: Array, wind_ms: float = 5.0) -> Dictionary:
	if trace.is_empty():
		return {"has_trace": false, "wind_ms": wind_ms}

	var n := trace.size()
	var t_end := float(trace[n - 1]["t"])
	var start_u := float(trace[0]["spd"])
	var start_dd := float(trace[0]["dd"])
	var min_board := 1.0
	var max_spd := 0.0
	var max_abs_twa_after_start := 0.0
	var min_abs_twa_approach := 180.0
	var max_heel := 0.0
	var max_rud_all := 0.0
	var max_rud_final := 0.0
	var max_tx_fwd := 0.0
	var max_tx_aft := 0.0
	var lee_sum_final := 0.0
	var lee_n_final := 0
	var sh_sum_final := 0.0
	var jsh_sum_final := 0.0
	var sh_n_final := 0
	var lij_time_final := 0.0
	var final_samples := 0
	var min_along := INF
	var max_along := -INF
	var max_dist_mob := 0.0

	# Overstag-detectie uit TWA sign-flip door de wind heen (|TWA| < 75°)
	var tack_count := 0
	var gybe_detected := false
	var first_tack_t := -1.0
	var last_tack_t := -1.0
	var first_tack_along := 0.0
	var mob_tack_rel_bearing := -1.0
	var last_side := 0
	var prev_atwa := absf(float(trace[0]["twa"]))
	var prev_twa := float(trace[0]["twa"])
	var prev_rel := float(trace[0].get("trel", -1.0))

	# Lagerwal events
	var main_drop_twa := -1.0
	var main_drop_max_twa := 0.0
	var main_drop_jsh_sum := 0.0
	var main_drop_n := 0
	var main_drop_start_along := 0.0
	var saw_main_drop := false
	var lw_used_bak := false
	var jib_drop_dist := -1.0
	var turn_up_dist := -1.0
	var turn_up_max_rud := 0.0
	var turn_up_min_twa := 180.0
	var turn_up_entry_spd := -1.0
	var turn_up_trim_sum := 0.0
	var turn_up_n := 0
	var luff_sh_sum := 0.0
	var luff_n := 0
	var prev_mh := float(trace[0]["mh"])
	var prev_jh := float(trace[0]["jh"])
	var saw_jib_down := false
	var saw_turn_up := false

	# MOB fase 1 & 2 events
	var mob_bear_away_s := -1.0
	var mob_p1_used_bak := false
	var mob_p1_max_rud := 0.0
	var mob_p1_sh_sum := 0.0
	var mob_p1_lij_n := 0
	var mob_p1_n := 0
	var mob_reached_downwind := false
	var mob_downwind_dist := -1.0
	var mob_luff_loose_n := 0
	var mob_luff_n := 0
	var mob_luff_min_spd := 99.0
	var mob_gybed_p1 := false

	var end_along_abs := absf(float(trace[n - 1]["along"]))
	var passed_center_m := 0.0

	# Pass 1: globale events, overstag-tijdstippen, lagerwal- en MOB-fasen
	for i in range(n):
		var s: Dictionary = trace[i]
		var t := float(s["t"])
		var spd := float(s["spd"])
		var twa := float(s["twa"])
		var atwa := absf(twa)
		var rud := absf(float(s["rud"]))
		var sh := float(s["sh"])
		var jsh := float(s["jsh"])
		var jmode := str(s.get("jmode", "normal"))
		var bd := float(s["board"])
		var mh := float(s["mh"])
		var jh := float(s["jh"])
		var heel := absf(float(s["heel"]))
		var tx := float(s["tx"])
		var hz := float(s["hz"])
		var dd := float(s["dd"])
		var along := float(s["along"])
		var td := float(s["td"])
		var trel := float(s.get("trel", -1.0))

		min_board = minf(min_board, bd)
		max_spd = maxf(max_spd, spd)
		max_heel = maxf(max_heel, heel)
		max_rud_all = maxf(max_rud_all, rud)
		max_tx_fwd = maxf(max_tx_fwd, tx)
		max_tx_aft = maxf(max_tx_aft, -tx)
		min_along = minf(min_along, along)
		max_along = maxf(max_along, along)
		if td >= 0.0:
			max_dist_mob = maxf(max_dist_mob, td)

		# Overstag vs gijp detecteren via sign-flip van TWA
		var side := 1 if twa > 12.0 else (-1 if twa < -12.0 else 0)
		if side != 0:
			if last_side != 0 and side != last_side:
				if minf(atwa, prev_atwa) < 75.0:
					tack_count += 1
					if first_tack_t < 0.0:
						first_tack_t = t
						first_tack_along = along
					last_tack_t = t
					if trel >= 0.0 or prev_rel >= 0.0:
						mob_tack_rel_bearing = prev_rel if prev_rel >= 0.0 else trel
				else:
					gybe_detected = true
					if t < 12.0 and td >= 0.0:
						mob_gybed_p1 = true
			last_side = side

		if t >= 2.0:
			max_abs_twa_after_start = maxf(max_abs_twa_after_start, atwa)
		if t >= maxf(2.0, t_end - 12.0):
			min_abs_twa_approach = minf(min_abs_twa_approach, atwa)

		var is_lij := (twa > 5.0 and hz < -0.25) or (twa < -5.0 and hz > 0.25)
		if t >= maxf(0.0, t_end - 10.0) or (dd >= 0.0 and dd <= 10.0):
			final_samples += 1
			sh_sum_final += sh
			jsh_sum_final += jsh
			sh_n_final += 1
			lee_sum_final += float(s["lee"])
			lee_n_final += 1
			max_rud_final = maxf(max_rud_final, rud)
			if is_lij:
				lij_time_final += TRACE_INTERVAL_S

		# Lagerwal events
		if atwa > 15.0 and atwa < 75.0 and mh > 0.9:
			luff_sh_sum += sh
			luff_n += 1
		if prev_mh >= 0.95 and mh < 0.95 and not saw_main_drop:
			saw_main_drop = true
			main_drop_twa = atwa
			main_drop_start_along = along
		if saw_main_drop and mh > 0.04 and mh < 0.98:
			main_drop_max_twa = maxf(main_drop_max_twa, atwa)
			main_drop_jsh_sum += jsh
			main_drop_n += 1
		if mh <= 0.10 and jmode == "bak":
			lw_used_bak = true
		if prev_jh >= 0.95 and jh < 0.95 and jib_drop_dist < 0.0:
			jib_drop_dist = dd
			saw_jib_down = true
		if saw_jib_down and not saw_turn_up and rud >= 0.45 and dd >= 0.0 and dd <= 18.0:
			turn_up_dist = dd
			turn_up_entry_spd = spd
			saw_turn_up = true
		if saw_turn_up:
			turn_up_max_rud = maxf(turn_up_max_rud, rud)
			turn_up_min_twa = minf(turn_up_min_twa, atwa)
			turn_up_trim_sum += tx
			turn_up_n += 1

		# MOB fase 1 (afvallen) & fase 2 (voor de wind -> oploeven)
		if td >= 0.0:
			if not mob_reached_downwind:
				if atwa >= 145.0:
					mob_reached_downwind = true
					mob_bear_away_s = t
				elif t <= 15.0:
					mob_p1_n += 1
					mob_p1_max_rud = maxf(mob_p1_max_rud, rud)
					mob_p1_sh_sum += sh
					if jmode == "bak":
						mob_p1_used_bak = true
					if is_lij:
						mob_p1_lij_n += 1
			elif mob_downwind_dist < 0.0 and atwa < 120.0:
				mob_downwind_dist = td
			elif mob_downwind_dist >= 0.0 and tack_count == 0 and atwa >= 45.0 and atwa <= 135.0:
				mob_luff_n += 1
				mob_luff_min_spd = minf(mob_luff_min_spd, spd)
				if sh > 0.72:
					mob_luff_loose_n += 1

		prev_mh = mh
		prev_jh = jh
		prev_atwa = atwa
		prev_twa = twa
		if trel >= 0.0:
			prev_rel = trel

	# Pass 2: Fout-specifieke fase-splitsing NA de laatste overstag (aanspringen vs sliplijn!)
	var pt_lee_sum := 0.0; var pt_lee_n := 0
	var pt_min_spd := 99.0; var pt_max_rud := 0.0; var pt_lij_n := 0; var pt_bak_s := 0.0
	var slip_lee_sum := 0.0; var slip_lee_n := 0
	var slip_twa_sum := 0.0; var slip_twa_max := 0.0; var slip_twa_min := 180.0
	var slip_loose_early_n := 0; var slip_low_spd_n := 0; var slip_pinch_n := 0
	var slip_lij_n := 0; var slip_jib_only_n := 0; var slip_main_only_n := 0
	var slip_rud_reversals := 0; var prev_rud_sign := 0
	var late_opschieter := false

	for i in range(n):
		var s: Dictionary = trace[i]
		var t := float(s["t"])
		var spd := float(s["spd"])
		var twa := float(s["twa"])
		var atwa := absf(twa)
		var rud_s := float(s["rud"])
		var rud := absf(rud_s)
		var sh := float(s["sh"])
		var jsh := float(s["jsh"])
		var jmode := str(s.get("jmode", "normal"))
		var hz := float(s["hz"])
		var dd := float(s["dd"])
		var td := float(s["td"])
		var is_lij := (twa > 5.0 and hz < -0.25) or (twa < -5.0 and hz > 0.25)

		if last_tack_t >= 0.0:
			if t >= last_tack_t - 1.5 and t <= last_tack_t + 5.0:
				pt_min_spd = minf(pt_min_spd, spd)
			if t >= last_tack_t and t <= last_tack_t + 5.0:
				pt_lee_sum += float(s["lee"]); pt_lee_n += 1
				if is_lij:
					pt_lij_n += 1
				if jmode == "bak":
					pt_bak_s += TRACE_INTERVAL_S
				if t >= last_tack_t + 1.0 and t <= last_tack_t + 4.2:
					pt_max_rud = maxf(pt_max_rud, rud)
			elif t > last_tack_t + 5.0:
				slip_lee_sum += float(s["lee"]); slip_lee_n += 1
				slip_twa_sum += atwa
				slip_twa_max = maxf(slip_twa_max, atwa)
				slip_twa_min = minf(slip_twa_min, atwa)
				var far_enough := (dd > 3.5) or (td > 5.0)
				if far_enough and sh > 0.85 and jsh > 0.85:
					slip_loose_early_n += 1
				if far_enough and spd < 0.48:
					slip_low_spd_n += 1
				if far_enough and atwa < 37.0 and atwa > 10.0:
					slip_pinch_n += 1
				if is_lij:
					slip_lij_n += 1
				if sh > 0.78 and jsh < 0.35:
					slip_jib_only_n += 1
				if jsh > 0.78 and sh < 0.35:
					slip_main_only_n += 1
				var rsign := 1 if rud_s > 0.28 else (-1 if rud_s < -0.28 else 0)
				if rsign != 0:
					if prev_rud_sign != 0 and rsign != prev_rud_sign:
						slip_rud_reversals += 1
					prev_rud_sign = rsign
				if dd >= 0.0 and dd < 5.0 and atwa < 14.0 and rud > 0.65:
					late_opschieter = true

	if min_along < -1.0 and max_along > 1.0:
		passed_center_m = maxf(absf(min_along), absf(max_along))
	elif end_along_abs > 1.5 and (max_along - min_along) > 5.0:
		passed_center_m = maxf(0.0, (max_along - min_along) - 2.0)

	var sn := maxf(1.0, float(slip_lee_n))
	return {
		"has_trace": true,
		"wind_ms": wind_ms,
		"duration_s": t_end,
		"start_u": start_u,
		"start_dd_m": start_dd,
		"max_spd": max_spd,
		"min_board": min_board,
		"max_approach_twa_deg": max_abs_twa_after_start,
		"min_approach_twa_deg": min_abs_twa_approach,
		"avg_final_sheet": (sh_sum_final / float(sh_n_final)) if sh_n_final > 0 else 0.5,
		"avg_final_jib_sheet": (jsh_sum_final / float(sh_n_final)) if sh_n_final > 0 else 0.5,
		"avg_final_lee_deg": (lee_sum_final / float(lee_n_final)) if lee_n_final > 0 else 0.0,
		"lij_frac_final": (lij_time_final / maxf(1.0, float(final_samples) * TRACE_INTERVAL_S)),
		"max_heel_deg": max_heel,
		"max_rud_all": max_rud_all,
		"max_rud_final": max_rud_final,
		"max_tx_fwd": max_tx_fwd,
		"max_tx_aft": max_tx_aft,
		"passed_center_m": passed_center_m,
		"along_span_m": maxf(0.0, max_along - min_along) if max_along > min_along else 0.0,
		"max_dist_mob_m": max_dist_mob,
		# Overstag & sliplijn metrics (Hogerwal + MOB)
		"tack_count": tack_count,
		"gybe_detected": gybe_detected,
		"first_tack_t": first_tack_t,
		"last_tack_t": last_tack_t,
		"first_tack_along_m": first_tack_along,
		"post_tack_lee_deg": (pt_lee_sum / float(pt_lee_n)) if pt_lee_n > 0 else 0.0,
		"post_tack_min_spd": 0.0 if pt_min_spd > 50.0 else pt_min_spd,
		"post_tack_max_rud": pt_max_rud,
		"post_tack_lij_frac": float(pt_lij_n) / maxf(1.0, float(pt_lee_n)),
		"post_tack_bak_s": pt_bak_s,
		"slip_lee_deg": (slip_lee_sum / float(slip_lee_n)) if slip_lee_n > 0 else 0.0,
		"slip_avg_twa_deg": (slip_twa_sum / float(slip_lee_n)) if slip_lee_n > 0 else 0.0,
		"slip_max_twa_deg": slip_twa_max,
		"slip_min_twa_deg": 0.0 if slip_twa_min > 170.0 else slip_twa_min,
		"slip_loose_early_frac": float(slip_loose_early_n) / sn,
		"slip_low_spd_frac": float(slip_low_spd_n) / sn,
		"slip_pinch_frac": float(slip_pinch_n) / sn,
		"slip_lij_frac": float(slip_lij_n) / sn,
		"slip_jib_only_frac": float(slip_jib_only_n) / sn,
		"slip_main_only_frac": float(slip_main_only_n) / sn,
		"slip_rud_reversals": slip_rud_reversals,
		"late_opschieter": late_opschieter,
		# Lagerwal metrics
		"luff_main_sheet_avg": (luff_sh_sum / float(luff_n)) if luff_n > 0 else 0.5,
		"main_drop_twa_deg": main_drop_twa,
		"main_drop_max_twa_deg": main_drop_max_twa,
		"main_drop_avg_jib_sheet": (main_drop_jsh_sum / float(main_drop_n)) if main_drop_n > 0 else 1.0,
		"main_drop_start_along_m": main_drop_start_along,
		"saw_main_drop": saw_main_drop,
		"lw_used_bak": lw_used_bak,
		"jib_drop_dist_m": jib_drop_dist,
		"turn_up_dist_m": turn_up_dist,
		"turn_up_max_rud": turn_up_max_rud,
		"turn_up_min_twa_deg": 90.0 if turn_up_min_twa > 170.0 else turn_up_min_twa,
		"turn_up_entry_spd": turn_up_entry_spd,
		"turn_up_trim_x": (turn_up_trim_sum / float(turn_up_n)) if turn_up_n > 0 else 0.0,
		# MOB fase 1–3 metrics
		"mob_bear_away_s": mob_bear_away_s,
		"mob_p1_used_bak": mob_p1_used_bak,
		"mob_p1_max_rud": mob_p1_max_rud,
		"mob_p1_avg_sheet": (mob_p1_sh_sum / float(mob_p1_n)) if mob_p1_n > 0 else 0.85,
		"mob_p1_lij_frac": float(mob_p1_lij_n) / maxf(1.0, float(mob_p1_n)),
		"mob_downwind_dist_m": mob_downwind_dist,
		"mob_luff_loose_frac": float(mob_luff_loose_n) / maxf(1.0, float(mob_luff_n)),
		"mob_luff_min_spd": 0.0 if mob_luff_min_spd > 50.0 else mob_luff_min_spd,
		"mob_tack_rel_bearing_deg": mob_tack_rel_bearing,
		"mob_gybed_p1": mob_gybed_p1,
	}


## Hoofdfunctie: geeft een gesorteerde, getriageerde diagnose terug:
##   { "mode": "speed_only" | "root_cause" | "polish", "primary_focus": String, "items": Array[Dictionary] }
static func diagnose_dock(m: Dictionary, trace_summary: Dictionary) -> Dictionary:
	var wal := str(m.get("wal", "lager"))
	var clearance := maxf(0.0, float(m.get("clearance_m", 0.0)))
	var speed_ms := maxf(0.0, float(m.get("speed_ms", 0.0)))
	var normal_ms := maxf(0.0, float(m.get("normal_speed_ms", 0.0)))
	var impact_ms := maxf(0.0, float(m.get("impact_ms", 0.0)))
	var angle_deg := absf(float(m.get("angle_deg", 0.0)))
	var along_err := float(m.get("along_err_m", -1.0))
	var tack_done := bool(m.get("tack_done", true))
	var tack_req := bool(m.get("tack_required", false))
	var tack_count := int(m.get("tack_count", int(trace_summary.get("tack_count", 1 if tack_done else 0))))
	var main_hoist := float(m.get("main_hoist", 0.0))
	var jib_hoist := float(m.get("jib_hoist", 0.0))
	var end_twa := float(m.get("end_twa_abs_deg", -1.0))
	var wind_ms := float(m.get("wind_ms", trace_summary.get("wind_ms", 5.0)))
	var has_tr := bool(trace_summary.get("has_trace", false))
	var max_twa := float(trace_summary.get("max_approach_twa_deg", angle_deg))
	var avg_sh := float(trace_summary.get("avg_final_sheet", 0.5))
	var max_spd := float(trace_summary.get("max_spd", speed_ms))
	var min_bd := float(trace_summary.get("min_board", 1.0))
	var max_rud_f := float(trace_summary.get("max_rud_final", 0.0))
	var passed_m := float(trace_summary.get("passed_center_m", 0.0))
	var lij_frac := float(trace_summary.get("lij_frac_final", 0.0))
	var tx_fwd := float(trace_summary.get("max_tx_fwd", 0.0))

	# Nieuwe overstag- & sliplijn-metrics
	var pt_lee := float(trace_summary.get("post_tack_lee_deg", float(m.get("post_tack_lee_deg", 0.0))))
	var pt_min_spd := float(trace_summary.get("post_tack_min_spd", 1.0))
	var pt_max_rud := float(trace_summary.get("post_tack_max_rud", 0.0))
	var pt_lij := float(trace_summary.get("post_tack_lij_frac", 0.0))
	var pt_bak_s := float(trace_summary.get("post_tack_bak_s", 0.0))
	var slip_lee := float(trace_summary.get("slip_lee_deg", 0.0))
	var slip_avg_twa := float(trace_summary.get("slip_avg_twa_deg", 0.0))
	var slip_max_twa := float(trace_summary.get("slip_max_twa_deg", 0.0))
	var slip_loose_early := float(trace_summary.get("slip_loose_early_frac", 0.0))
	var slip_low_spd := float(trace_summary.get("slip_low_spd_frac", 0.0))
	var slip_pinch := float(trace_summary.get("slip_pinch_frac", 0.0))
	var slip_lij := float(trace_summary.get("slip_lij_frac", 0.0))
	var slip_jib_only := float(trace_summary.get("slip_jib_only_frac", 0.0))
	var slip_main_only := float(trace_summary.get("slip_main_only_frac", 0.0))
	var slip_zig := int(trace_summary.get("slip_rud_reversals", 0))
	var late_opsch := bool(trace_summary.get("late_opschieter", false))

	# Lagerwal metrics
	var td_m := float(trace_summary.get("turn_up_dist_m", -1.0))
	var t_rud := float(trace_summary.get("turn_up_max_rud", 0.0))
	var t_min_twa := float(trace_summary.get("turn_up_min_twa_deg", 90.0))
	var t_entry_spd := float(trace_summary.get("turn_up_entry_spd", -1.0))
	var jd_m := float(trace_summary.get("jib_drop_dist_m", -1.0))
	var drop_max_twa := float(trace_summary.get("main_drop_max_twa_deg", 0.0))
	var drop_jsh := float(trace_summary.get("main_drop_avg_jib_sheet", 1.0))
	var drop_start_al := float(trace_summary.get("main_drop_start_along_m", 0.0))
	var saw_drop := bool(trace_summary.get("saw_main_drop", false))
	var lw_bak := bool(trace_summary.get("lw_used_bak", true))
	var start_dd := float(trace_summary.get("start_dd_m", -1.0))

	var eff_hit := maxf(impact_ms, normal_ms)
	var items: Array = []

	# ================ TRIAGE 1: HARDE BOTSING / TE SNEL (ALLEEN snelheid & WAAROM!) ================
	# Bv. 7 km/u (1,94 m/s) in de steiger en 3 m naast het mikpunt -> ALLEEN snelheid/oorzaak, NIET locatie!
	var hard_crash := (wal == "hoger" and (impact_ms >= 0.85 or eff_hit >= 0.85 or speed_ms >= 1.15)) \
		or (wal != "hoger" and (impact_ms >= 0.65 or normal_ms >= 0.55 or speed_ms >= 1.00))
	if hard_crash:
		var kmh := maxf(eff_hit, speed_ms) * 3.6
		if wal == "hoger":
			var late_tack_broad := has_tr and tack_done and (slip_avg_twa > 58.0 or slip_max_twa > 68.0)
			if late_tack_broad:
				var deg_show := slip_max_twa if slip_max_twa > 58.0 else slip_avg_twa
				items.append(_item("HW-SPD-LATE-TACK", 99, "snelheid",
					"Je ging te laat overstag, waardoor je op een te ruime lijn (%.0f°) met %.1f km/u de steiger in voer" % [deg_show, kmh],
					"Voorbij de aan-de-windse leylijn moet je afvallen om de steiger nog te halen; op zo'n ruime lijn bouw je 5–7 km/u op en kun je nauwelijks nog killend remmen (6-DOF: 1,43–1,65 m/s vs 0,14 m/s!).",
					"Ga eerder overstag zodat je het mikpunt scherp aan de wind (~45°–50° TWA) kunt bezeilen en rustig kunt afremmen."))
			elif has_tr and max_twa > 64.0:
				items.append(_item("HW-SPD-BROAD", 98, "snelheid",
					"Je ging veel te hard (%.1f km/u) omdat je te ruim aanvoer (tot %.0f°)" % [kmh, max_twa],
					"Op halve/ruime wind vangt de boot volle druk en bouw je makkelijk 6–7 km/u op (6-DOF: -82° strak = 7,3 km/u; scherp -50° haalt -4,4 km/u weg!).",
					"Kom veel scherper aan de wind (~45°–55° TWA) aanvaren zodat je vanzelf snelheid kunt doseren."))
			if has_tr and slip_jib_only > 0.25:
				items.append(_item("HW-SPD-JIB-ONLY", 96, "snelheid",
					"Alleen grootzeil gevierd terwijl de fok strak bleef — boot werd lijgierig en versnelde (%.1f km/u)" % kmh,
					"Met strakke fok en los grootzeil waait de boeg weg van de wind naar halve wind (6-DOF: tot 106° TWA en 1,07 m/s!).",
					"Vier bij het killen altijd fok én grootzeil samen (fok iets eerder los dan grootzeil)."))
			if has_tr and avg_sh < 0.68:
				var avg_pct := int(round((1.0 - avg_sh) * 100.0))
				items.append(_item("HW-SPD-SHEETS", 95, "snelheid",
					"Je ging te hard (%.1f km/u) omdat de zeilen niet killend gevierd waren (~%d%% aangetrokken)" % [kmh, avg_pct],
					"Killen haalt in onze 6-DOF simulatie direct -3,3 tot -4,7 km/u van een te snelle aanloop af.",
					"Vier beide schoten veel eerder killend (voorkant klappert, achterkant net aan) om rustig stil te vallen."))
			if has_tr and max_spd > 1.05 and items.size() < 2:
				items.append(_item("HW-SPD-APPROACH", 88, "snelheid",
					"Aanloopsnelheid was te hoog (piek %.1f km/u)" % (max_spd * 3.6),
					"Aanloopsnelheid is in onze 6-DOF simulaties de #1-oorzaak van botsingen tegen de hogerwal (r = +0,41).",
					"Haal de vaart er al ~10–15 m vóór de steiger uit met killende zeilen en curve naar ~24° TWA."))
			if items.is_empty():
				items.append(_item("HW-SPD-GENERIC", 90, "snelheid",
					"Je kwam veel te hard tegen de steiger (%.1f km/u)" % kmh,
					"Je hebt de zeilen te lang laten trekken richting de hogerwal.",
					"Kom scherper aan de wind aan en vier de schoten eerder killend om zachter (< 0,20 m/s) aan te komen."))
		else:
			# Lagerwal: WAAROM ging hij zo hard?
			if main_hoist > 0.35:
				items.append(_item("LW-SPD-MAIN", 99, "snelheid",
					"Je ramde de steiger (%.1f km/u) omdat het grootzeil nog op stond!" % kmh,
					"Met gehesen grootzeil blaast de wind je ongecontroleerd recht tegen de lagerwal.",
					"Draai eerst op tot 10° van de wind en strijk het grootzeil (toets 7) vóórdat je voor de wind gaat."))
			if has_tr and td_m >= 0.0 and td_m < 5.8 and wind_ms >= 3.8:
				items.append(_item("LW-SPD-LATE-TURN", 96, "snelheid",
					"Opdraai verpest: je draaide veel te laat op (op %.1f m i.p.v. 7,5–9,0 m)" % td_m,
					"De 5,6 m lange vlet heeft ~8 m nodig om 90° op te draaien; op 8 m + 100% roer verlaagt de loodrechte klap in 6-DOF van 1,41 → 0,05 m/s!",
					"Gooi op ~8–9 m (1,5 bootlengte) vóór de steiger het roer 100% plat als waterrem."))
			if jib_hoist > 0.35:
				items.append(_item("LW-SPD-JIB", 95, "snelheid",
					"De fok stond nog gehesen (%.1f km/u)!" % kmh,
					"Voor de wind blijft een gehesen fok de boot recht op de lagerwal afduwen (bij 4–5 Bft +0,65 m/s loodrecht!).",
					"Strijk de fok (toets 8) ruim op tijd (~13–16 m vóór de steiger)."))
			if has_tr and t_rud > 0.01 and t_rud < 0.80:
				items.append(_item("LW-SPD-SOFT-RUD", 88, "snelheid",
					"Opdraai te zacht ingezet: roer stond niet plat bij het remmen (max %.0f%%)" % (t_rud * 100.0),
					"Vol roer (100%) remt zonder zeilen 0,30–0,38 m/s loodrecht harder af dan half roer.",
					"Gooi het roer in de opdraaifase helemaal plat (100%) en verplaats gewicht iets naar voren."))
			if has_tr and drop_max_twa > 28.0:
				items.append(_item("LW-SPD-DROP-FALLOFF", 87, "snelheid",
					"Je draaide tijdens het grootzeil strijken al uit de wind (tot %.0f°)" % drop_max_twa,
					"Daardoor bleef het zakkende grootzeil druk vangen, verloor je bovenwindse ruimte en bouwde je extra vaart op.",
					"Houd de boeg op ~10° van de wind met de fok helemaal los (0% aangetrokken) tot het grootzeil opgerold is."))
			if has_tr and start_dd > 0.0 and start_dd < (13.0 if wind_ms >= 6.0 else 11.5):
				items.append(_item("LW-SPD-TOO-CLOSE", 85, "snelheid",
					"Te dicht bij de lagerwal begonnen (op %.0f m ruimte)" % start_dd,
					"Bij 3–5 Bft heb je 16–24 m bovenwindse ruimte nodig om rustig te strijken én op tijd af te remmen.",
					"Vaar eerst verder bovenwinds weg voordat je de lagerwal-manoeuvre inzet."))
			if has_tr and jd_m >= 0.0 and jd_m < 10.0 and wind_ms >= 4.0:
				items.append(_item("LW-SPD-LATE-JIB", 84, "snelheid",
					"Fok te laat gestreken (op %.1f m)" % jd_m,
					"Bij 3–5 Bft heb je minstens 13–16 m zonder fok nodig om genoeg af te remmen.",
					"Strijk de fok zodra je voor de wind recht op je aanlegpunt ligt."))
			if items.is_empty():
				items.append(_item("LW-SPD-GENERIC", 90, "snelheid",
					"Je kwam te hard tegen de lagerwal (%.1f km/u)" % kmh,
					"Er zat nog te veel voor-de-windse vaart in de boot bij het bereiken van de steiger.",
					"Strijk grootzeil & fok eerder en gooi het roer op ~8–9 m helemaal plat."))
		items.sort_custom(_sort_by_impact)
		return {
			"mode": "speed_only",
			"primary_focus": "Snelheid & oorzaak (locatie bewust overgeslagen)",
			"items": items.slice(0, 3),
		}

	# ================ TRIAGE 2: DIEPE OORZAAKANALYSE (ALLE PRAKTIJK- & VERBORGEN FOUTEN) ================
	if wal == "hoger":
		# 0. Zwaard omhoog
		if has_tr and min_bd < 0.45:
			items.append(_item("HW-RC-BOARD", 97, "oorzaak",
				"Je zwaard stond omhoog — daarom verlijerde je enorm benedenwinds weg",
				"In onze 6-DOF simulaties mis je zonder midzwaard het mikpunt met 8,9 tot 14,7 m!",
				"Houd het zwaard tijdens de hele hogerwal-manoeuvre 100% omlaag (toets Z)."))

		# 1. Geen overstag (incl. opname1-patroon)
		var missed_mark := along_err > 2.0
		var no_tack := tack_req and not tack_done
		var bore_away_beam := has_tr and max_twa > 65.0
		if no_tack and bore_away_beam:
			var err_txt := ("%.1f m naast het mikpunt" % along_err) if along_err >= 0.0 else "ver naast het mikpunt"
			items.append(_item("HW-RC-OPNAME1", 96, "oorzaak",
				"Je kwam %s omdat je geen overstag maakte en afviel naar %.0f° (halve wind)" % [err_txt, max_twa],
				"6-DOF bewijs (2–5 Bft): alleen zeilen killen redt slechts 0,3–0,6 m, maar wél overstag + aan de wind verbetert 22–31 m (40–68× grotere impact!).",
				"Vaar eerst aan de wind (~50°) weg, maak een strakke overstag en volg dan één rechte aan-de-windse sliplijn naar het oranje mikpunt."))
		elif no_tack:
			items.append(_item("HW-RC-NOTACK", 94, "oorzaak",
				"Je maakte geen overstag vóór de aanleg",
				"Bij de hogerwal hoort eerst een overstag zodat je met één rustige aan-de-windse sliplijn recht op het mikpunt uitkomt.",
				"Vaar eerst aan de wind weg, ga overstag met rustig roer (55–68%) en stuur daarna direct op het mikpunt af."))

		# 2. Verborgen fout H1: Doodvallen in de overstag (te weinig aanloopsnelheid!)
		if has_tr and tack_done and pt_min_spd > 0.01 and pt_min_spd < 0.36 and (clearance > 1.0 or missed_mark):
			items.append(_item("HW-RC-TACK-STALL", 95, "oorzaak",
				"Je viel stil in de overstag (min. %.2f m/s) — daardoor ging je extreem verlijeren" % pt_min_spd,
				"6-DOF bewijs: te weinig aanloopsnelheid laat de boeg in de wind hangen (26°–40° verlijeren en 20–28 m tekort!).",
				"Bouw eerst voldoende vaart op (~50° aan de wind, > 1,0 m/s) vóórdat je de overstag inzet."))

		# 3. Praktijkfout #3: Te VROEG overstag (2e overstag nodig, of 1 slag niet te bezeilen!)
		if tack_done and tack_count >= 2:
			items.append(_item("HW-RC-EARLY-2TACKS", 94, "oorzaak",
				"Je ging te vroeg overstag waardoor een %de overstag nodig was" % tack_count,
				"Een te vroege eerste overstag kost hoogte én tijd; in onze 6-DOF test levert een extra overstag 34,7° verlijeren en 6,8 m afwijking op!",
				"Vaar eerst iets verder aan de wind weg tot je het oranje mikpunt op ~45°–50° ruim kunt bezeilen (reken ~1–2 m verval mee)."))
		elif has_tr and tack_done and tack_count == 1 and slip_avg_twa > 0.0 and slip_avg_twa <= 54.0 and (along_err > 2.6 or clearance > 1.8) and pt_lee <= 12.0 and slip_loose_early < 0.35:
			var early_detail := ("%.1f m naast het mikpunt" % along_err) if along_err > 2.6 else ("%.1f m vóór de steiger" % clearance)
			items.append(_item("HW-RC-EARLY-1SLAG", 91, "oorzaak",
				"Waarschijnlijk te vroeg overstag gegaan — je haalde het mikpunt niet in één slag (%s)" % early_detail,
				"6-DOF bewijs (2–5 Bft): te vroeg overstag gaan zonder 2e wending laat je 3,6–5,1 m onder het mikpunt (of tot 14,8 m tekort bij 4–5 Bft) uitkomen.",
				"Vaar verder door op je eerste rak voordat je overstag gaat zodat de aan-de-windse leylijn recht door het mikpunt loopt."))

		# 4. Praktijkfout #4: Te LAAT overstag -> te ruime lijn & te hoge snelheid!
		if has_tr and tack_done and (slip_avg_twa > 58.0 or slip_max_twa > 68.0):
			var d_twa := slip_max_twa if slip_max_twa > 58.0 else slip_avg_twa
			items.append(_item("HW-RC-LATE-TACK", 93, "oorzaak",
				"Je ging te laat overstag — daardoor kreeg je een te ruime lijn (tot %.0f°) en te hoge snelheid" % d_twa,
				"Voorbij de aan-de-windse leylijn moet je afvallen naar het mikpunt; 6-DOF laat zien dat de snelheid dan 5–10× hoger wordt (0,96–1,65 m/s vs 0,14 m/s!).",
				"Ga eerder overstag zodat je de hele laatste rak aan de wind (~45°–50° TWA) op de steiger kunt afvaren en rustig kunt killen."))

		# 5. Verborgen fout H5: Fok te lang bak / vergeten over te zetten na overstag
		if has_tr and tack_done and pt_bak_s > 2.4:
			items.append(_item("HW-RC-LONG-BAK", 90, "oorzaak",
				"Fok bleef te lang bak staan na de overstag (%.1f s)" % pt_bak_s,
				"Te lang bak duwt de boeg te ver door naar halve wind en kost in 6-DOF 4,6–5,5 m extra afwijking op het mikpunt!",
				"Zet de fok al rond 18°–24° op de nieuwe boeg over (niet wachten tot 40°+) en spring dan rustig aan."))

		# 6. Praktijkfout #1: Verlijeren NA de overstag!
		if tack_done and pt_lee > 9.5:
			var pt_why := "Elke extra meter verval direct na de overstag schuift je hele aan-de-windse sliplijn benedenwinds naast het mikpunt (6-DOF: tot 7,2–9,7 m mis!)."
			var pt_fix := "Houd druk in het grootzeil, stuur rustig (55–68% roer), fok kort bak (-18°), boot vlak en roer kaarsrecht tijdens aanspringen."
			if has_tr and pt_max_rud > 0.42:
				pt_why = "Je stuurde tijdens het aanspringen al hard bij (roer %.0f%%) terwijl de boot nog vaart moest maken — dat remt en vergroot het verlijeren!" % (pt_max_rud * 100.0)
				pt_fix = "Houd tijdens de eerste 3 seconden van het aanspringen het roer kaarsrecht (0%) en stuur pas bij als je weer vaart hebt."
			elif has_tr and pt_lij > 0.30:
				pt_why = "Je hing direct na de overstag aan lij — extra helling laat water van het zwaard glijden (cos φ-effect) en vergroot je verlijeren."
				pt_fix = "Ga direct na het overstag gaan vlak / licht aan loef zitten tijdens het aanspringen."
			items.append(_item("HW-RC-POSTTACK-LEE", 89, "oorzaak",
				"Te veel verlijerd direct ná de overstag (gem. %.1f°)" % pt_lee, pt_why, pt_fix))

		# 7. Verborgen fout H2: Knijpen ('pinching') op de sliplijn!
		if has_tr and tack_done and slip_pinch > 0.25 and (slip_lee > 16.0 or clearance > 1.0 or missed_mark):
			items.append(_item("HW-RC-PINCH", 88, "oorzaak",
				"Je kneep te hoog aan de wind op de sliplijn (< 37° TWA) — daardoor ging je juist méér verlijeren (%.1f°)" % slip_lee,
				"6-DOF bewijs: knijpen om een te vroege overstag te redden laat je snelheid wegvallen, verlijeren explodeert (24°–51°!) en je valt 2,2–11,9 m tekort.",
				"Houd ~45°–50° TWA met constante druk om vaart/zwaardlift te houden, of maak eerlijk een korte extra slag."))

		# 8. Verborgen fout H3/H4: Scheve zeilbalans bij het killen
		if has_tr and slip_jib_only > 0.25:
			items.append(_item("HW-RC-BAL-JIB", 87, "oorzaak",
				"Verkeerde zeilbalans: alleen grootzeil gevierd terwijl de fok strak bleef (lijgierig!)",
				"Een strakke fok met los grootzeil drukt de boeg van de wind af (6-DOF: tot 106° TWA, 6,6 m mis en 1,07 m/s!).",
				"Vier fok én grootzeil gelijktijdig killend (fok liever iets eerder dan grootzeil)."))
		elif has_tr and slip_main_only > 0.25:
			items.append(_item("HW-RC-BAL-MAIN", 86, "oorzaak",
				"Verkeerde zeilbalans: alleen fok los terwijl grootzeil strak bleef (loefgierig!)",
				"Een strak grootzeil zonder fok duwt de boot de wind in en geeft in 6-DOF 25,9° verlijeren en 5,2 m afwijking.",
				"Vier beide zeilen in balans killend zodat de koers strak recht blijft."))

		# 9. Praktijkfout #2: Verlijeren BIJ HET UITVAREN van de lijn!
		var slip_lee_thresh := 21.0 if wind_ms >= 6.0 else 17.5
		if has_tr and tack_done and (slip_lee > slip_lee_thresh or (slip_loose_early > 0.30 and clearance > 0.9) or (slip_zig >= 3 and slip_lee > 13.0)):
			if slip_loose_early > 0.30 or slip_low_spd > 0.40:
				items.append(_item("HW-RC-SLIP-LOOSE", 88, "oorzaak",
					"Te veel verlijerd bij het uitvaren van de lijn (%.1f°): zeilen te vroeg helemaal los / onder kritische snelheid" % slip_lee,
					"Zonder laatste beetje zeildruk zakt de vlet onder haar kritische snelheid, valt zwaardlift weg en verlijert ze 26°–34° (3,1–12,2 m tekort!).",
					"Houd de zeilen killend bij (voorkant klappert, achterkant net aan) in plaats van helemaal los te gooien."))
			elif slip_zig >= 3:
				items.append(_item("HW-RC-SLIP-ZIGZAG", 85, "oorzaak",
					"Te veel verlijerd bij het uitvaren van de lijn (%.1f°) door onrustig heen-en-weer sturen (%d×)" % [slip_lee, slip_zig],
					"Elke roerbeweging op lage snelheid remt af en vergroot het verlijeren (6-DOF: 22,3° lee en 0,82 m tekort).",
					"Stuur één rustige rechte aan-de-windse lijn uit met minimale roercorrecties en regel snelheid vooral met de schoten."))
			elif slip_lij > 0.30:
				items.append(_item("HW-RC-SLIP-LIJ", 85, "oorzaak",
					"Te veel verlijerd bij het uitvaren van de lijn (%.1f°) omdat je aan lij bleef hangen" % slip_lee,
					"Aan lij hangen vergroot helling en zwaard-verlijeren (cos φ): -1,0 tot -3,7 m bereik in 6-DOF.",
					"Blijf op de sliplijn vlak of licht aan loef zitten."))
			else:
				items.append(_item("HW-RC-SLIP-LEE", 84, "oorzaak",
					"Te veel verlijerd tijdens het uitvaren van de sliplijn (gem. %.1f°)" % slip_lee,
					"Hoge drift op de sliplijn duwt je benedenwinds onder het mikpunt door.",
					"Houd constante druk (killend, niet dood), roer stil, gewicht vlak/loef en langsscheeps in het midden."))

		# 10. Abrupte opschieter op het laatst (H6)
		if has_tr and (late_opsch or (passed_m > 3.0 and not (no_tack and bore_away_beam))):
			items.append(_item("HW-RC-SHOOT", 80, "oorzaak",
				"Abrupte opschieter op het laatst in plaats van een vloeiende sliplanding",
				"Plotseling scherp de wind in draaien vlak voor de steiger laat je haaks (tot 79°) of scheef stilvallen.",
				"Houd één rechte aan-de-windse lijn aan en laat de boeg op lage snelheid slechts heel geleidelijk naar ~24° TWA curven."))

		# 11. Te ver vóór de steiger stilgevallen (als nog niet afgedekt door sliplijn-oorzaak)
		if clearance > 1.25 and items.size() < 2:
			if has_tr and avg_sh > 0.78 and wind_ms >= 5.5:
				items.append(_item("HW-RC-SHORT-WIND", 91, "oorzaak",
					"Je viel %.1f m vóór de steiger stil omdat je bij stevige wind te vroeg losgooide" % clearance,
					"Bij 4–5 Bft met golven remt het water veel harder af (6-DOF: 0,35→0,55 blijft nodig; helemaal los valt 5–12 m tekort!).",
					"Houd bij 4–5 Bft veel langer druk in de zeilen en kill pas vlak voor de steiger."))
			elif has_tr and tx_fwd > 0.40:
				items.append(_item("HW-RC-SHORT-BOW", 86, "oorzaak",
					"Je viel %.1f m vóór de steiger stil — mede doordat het gewicht te ver voorin zat" % clearance,
					"Voorin zitten ('blok varen') remde in onze simulaties 1,93 m extra af bij 3 Bft en +4,12 m bij 4–5 Bft!",
					"Blijf langsscheeps in het midden zitten tijdens de sliplanding."))
			elif has_tr and lij_frac > 0.30:
				items.append(_item("HW-RC-SHORT-LIJ", 84, "oorzaak",
					"Je viel %.1f m vóór de steiger stil omdat je aan lij bleef hangen" % clearance,
					"Aan lij hangen vergroot helling en zwaard-verlijeren (cos φ): -1,22 m (3 Bft) tot -3,74 m (4–5 Bft).",
					"Houd de boot op de sliplijn vlak/licht aan loef."))
			elif items.is_empty():
				items.append(_item("HW-RC-SHORT-EARLY", 83, "oorzaak",
					"Je viel %.1f m vóór de steiger stil — zeilen te vroeg helemaal los" % clearance,
					"Zonder laatste beetje druk verlies je vaart en ga je verlijeren vóór de steiger.",
					"Houd de zeilen killend bij (voorkant klappert, achterkant net aan) in plaats van helemaal los."))

		# 12. Zeilen bleven te strak (niet-crash, lichte botsing)
		if has_tr and avg_sh < 0.62 and not (no_tack and bore_away_beam and impact_ms <= 0.50) and items.size() < 3:
			items.append(_item("HW-RC-SHEET", 68, "oorzaak",
				"Zeilen bleven nog ~%d%% aangetrokken op de laatste meters" % int(round((1.0 - avg_sh) * 100.0)),
				"Daardoor remde de boot onvoldoende af vóór het aanlegpunt.",
				"Vier beide schoten geleidelijk killend zodat je zachter (< 0,18 m/s) bij het mikpunt aankomt."))

		# Fijn-afstelling (alleen als er geen grote oorzaak is!)
		if items.is_empty():
			if along_err > 0.8:
				items.append(_item("HW-POL-MARK", 50, "fijn",
					"Netjes! Nog %.1f m naast het mikpunt (WSA 4: ≤ 1,5 m · EV-B: ≤ 0,8 m · EV-C: ≤ 0,4 m)" % along_err,
					"Kleine verschuiving ontstaat meestal door 1–2 seconden eerder of later overstag gaan.",
					"Start je overstag net iets preciezer zodat je sliplijn exact door het oranje mikpunt loopt."))
			elif end_twa > 34.0:
				items.append(_item("HW-POL-CURVE", 40, "fijn",
					"Mooie aanleg — curve op het eind nog iets scherper (%.0f° → ~24° TWA)" % end_twa,
					"Dan kan zelfs een +45% zijvlaag je in de laatste seconden niet de steiger in blazen.",
					"Laat de boot op lage snelheid rustig doordraaien naar 22°–28° TWA."))
			elif impact_ms > 0.15 or speed_ms > 0.18:
				items.append(_item("HW-POL-SPD", 35, "fijn",
					"Nog iets zachter aankomen (nu %.2f m/s; EV-B: ≤ 0,18 · EV-C: ≤ 0,12 m/s)" % maxf(impact_ms, speed_ms),
					"Alles klopte verder al heel mooi!",
					"Vier de laatste paar meters nog iets eerder killend."))
	else:
		# ================ LAGERWAL: ALLE 3 PRAKTIJKFOUTEN + VERBORGEN FOUTEN ================
		if main_hoist > 0.35:
			items.append(_item("LW-RC-MAIN", 96, "oorzaak",
				"Grootzeil stond nog gehesen bij het aanleggen",
				"Bij lagerwal moet je eerst zonder zeilen op de steiger afdrijven om snelheid te beheersen.",
				"Draai op naar 10° van de wind en strijk eerst het grootzeil (toets 7)."))
		if jib_hoist > 0.35:
			items.append(_item("LW-RC-JIB", 90, "oorzaak",
				"Fok stond nog gehesen",
				"Een gehesen fok houdt extra vaart in de nadering.",
				"Strijk de fok (toets 8) ruim vóór de opdraaifase (~13–16 m)."))

		# Praktijkfout #1: Al UIT DE WIND draaien tijdens grootzeil laten zakken!
		if has_tr and drop_max_twa > 26.0:
			var jib_cause := " (fok stond nog ~%d%% aangetrokken!)" % int(round((1.0 - drop_jsh) * 100.0)) if drop_jsh < 0.78 else ""
			items.append(_item("LW-RC-DROP-FALLOFF", 93, "oorzaak",
				"Je draaide tijdens het grootzeil laten zakken al uit de wind (tot %.0f°)%s" % [drop_max_twa, jib_cause],
				"6-DOF bewijs: al uit de wind vallen terwijl het grootzeil zakt laat het zeil druk pakken, schuift je +3 m opzij en geeft bij 2 Bft zelfs 64° scheve aankomst!",
				"Houd de boeg strak op ~10° van de wind met de fok 100% los klapperend (0%) tot het grootzeil helemaal beneden én opgerold is."))

		# Verborgen fout L2: Geen fok bak gezet na grootzeil strijken!
		if has_tr and saw_drop and main_hoist <= 0.20 and not lw_bak and (clearance > 1.5 or angle_deg > 25.0):
			items.append(_item("LW-RC-NO-BAK", 92, "oorzaak",
				"Je zette de fok niet bak na het strijken van het grootzeil",
				"Zonder fok bak blijft de vlet in de wind liggen dobberen en drijft stuurloos/dwars op de lagerwal (6-DOF: 11,9 m tekort / 90° scheef!).",
				"Trek direct zodra het grootzeil opgerold is de fok bak met roer helemaal plat om vlot voor de wind te draaien."))

		# Praktijkfout #3: Opdraai verpesten (te laat / te vroeg / half roer / doorgedraaid / geen vaart!)
		if angle_deg > 14.0:
			if has_tr and td_m >= 0.0 and td_m < 6.0:
				items.append(_item("LW-RC-TURN-LATE", 91, "oorzaak",
					"Opdraai verpest: te laat opgedraaid (op %.1f m) — nog %.0f° scheef" % [td_m, angle_deg],
					"Opdraai-afstand is factor #1 (r = -0,70): de 5,6 m vlet heeft 7,5–9,0 m nodig (2 Bft: 5–7 m).",
					"Gooi eerder (bij 3–5 Bft op ~8–9 m) het roer 100% plat."))
			elif has_tr and td_m >= 10.5:
				items.append(_item("LW-RC-TURN-EARLY", 89, "oorzaak",
					"Opdraai verpest: te vroeg opgedraaid (op %.1f m) waardoor je weer scheef terugwaaide (%.0f°)" % [td_m, angle_deg],
					"Opdraaien ≥ 10,5 m laat de wind je boot weer dwars op de lagerwal blazen (6-DOF: 37°–69° scheef!).",
					"Wacht met opdraaien tot het venster 7,5–9,0 m (2 Bft: 5–7 m)."))
			elif has_tr and t_entry_spd >= 0.0 and t_entry_spd < 0.45 and jd_m > 16.5:
				items.append(_item("LW-RC-NO-RUDDERFLOW", 88, "oorzaak",
					"Fok te vroeg gestreken (op %.0f m): te weinig vaart (%.2f m/s) voor roerwerking bij het opdraaien" % [jd_m, t_entry_spd],
					"Zonder voorwaartse vaart stroomt er geen water langs het roerblad, waardoor de vlet niet meer 90° opdraait!",
					"Maak eerst iets voor-de-windse vaart met de fok en strijk de fok pas rond 12–16 m vóór de steiger."))
			elif has_tr and t_min_twa < 68.0:
				items.append(_item("LW-RC-TURN-OVERTURN", 87, "oorzaak",
					"Opdraai verpest: te ver doorgedraaid voorbij parallel (tot %.0f° TWA)" % t_min_twa,
					"Je hield het roer te lang plat waardoor de boeg voorbij parallel (90°) de wind in schoot.",
					"Zet het roer weer recht zodra de boot bijna parallel aan de steiger ligt."))
			elif has_tr and t_rud > 0.01 and t_rud < 0.80:
				items.append(_item("LW-RC-TURN-SOFTRUD", 86, "oorzaak",
					"Opdraai verpest: roer te zacht gezet (max %.0f%%) — nog %.0f° scheef" % [t_rud * 100.0, angle_deg],
					"Half roer draait te traag en remt 0,30–0,38 m/s minder af dan 100% plat roer.",
					"Gooi het roer op ~8–9 m direct 100% plat en zet het bij parallel weer recht."))
			else:
				items.append(_item("LW-RC-ANGLE", 80, "oorzaak",
					"Opdraai niet netjes uitgekomen: je lag nog %.0f° scheef naast de steiger" % angle_deg,
					"Timing van het opdraaien én op tijd roer recht zetten bepalen of je parallel eindigt.",
					"Gooi het roer bij 3–5 Bft op ~8–9 m helemaal plat en vang de draai tijdig op."))

		# Praktijkfout #2: Niet BOVEN HET MIKPUNT de manoeuvre beginnen!
		if has_tr and saw_drop and absf(drop_start_al) > 4.5 and (along_err < 0.0 or along_err > 3.5):
			var side_lbl := "te vroeg (vóór het mikpunt)" if drop_start_al < 0.0 else "te laat (al voorbij het mikpunt)"
			items.append(_item("LW-RC-NOT-UPWIND-MARK", 84, "oorzaak",
				"Je begon de manoeuvre niet recht boven het mikpunt (%s: %.1f m opzij)" % [side_lbl, absf(drop_start_al)],
				"6-DOF bewijs: elke meter die je op halve wind te vroeg of te laat indraait vertaalt zich bijna 1-op-1 naar waar je op de steiger aankomt!",
				"Vaar op halve wind door tot je recht bovenwinds van je gekozen aanlegpunt ligt en draai dán pas de wind in."))

		if has_tr and float(trace_summary.get("main_drop_twa_deg", -1.0)) > 25.0 and drop_max_twa <= 26.0:
			items.append(_item("LW-RC-DROP-EARLY", 60, "oorzaak",
				"Grootzeil al gestreken op %.0f° van de wind (beter rond ~10°)" % float(trace_summary["main_drop_twa_deg"]),
				"Eerder strijken kost bovenwindse ruimte waardoor de manoeuvre minder compact wordt.",
				"Houd het grootzeil aan tijdens het oploeven (+2,3 m ruimte!) en strijk pas rond 10° van de wind."))

		if items.is_empty() and (impact_ms > 0.16 or normal_ms > 0.18):
			items.append(_item("LW-POL-SPD", 45, "fijn",
				"Netjes parallel! Alleen de aankomst kan nog iets zachter (%.2f m/s; EV-B ≤ 0,20 · EV-C ≤ 0,15)" % maxf(impact_ms, normal_ms),
				"De techniek en opdraai waren al heel netjes.",
				"Strijk de fok nog iets eerder en trim tijdens het remmen licht naar voren."))

	items.sort_custom(_sort_by_impact)
	var top_impact := int(items[0]["impact"]) if not items.is_empty() else 0
	var mode := "root_cause" if top_impact >= 65 else "polish"
	var filtered: Array = []
	for it in items:
		if top_impact >= 70 and int(it["impact"]) < 48:
			continue
		filtered.append(it)
		if filtered.size() >= 3:
			break
	return {
		"mode": mode,
		"primary_focus": str(filtered[0]["cause_type"]) if not filtered.is_empty() else "top",
		"items": filtered,
	}


## Diagnose voor MOB (M14): herkent fase 1 (afvallen), fase 2 (raklengte), fase 3 (dwarspeiling)
## én fase 4 (alle hogerwal-sliplijnfouten!), getriageerd & max 3 punten op impact.
static func diagnose_mob(m: Dictionary, trace_summary: Dictionary) -> Dictionary:
	var dist_m := maxf(0.0, float(m.get("dist_m", 0.0)))
	var speed_ms := maxf(0.0, float(m.get("speed_ms", 0.0)))
	var windward_ok := bool(m.get("windward_ok", true))
	var max_d := float(m.get("max_dist_mob_m", trace_summary.get("max_dist_mob_m", 0.0)))
	var has_tr := bool(trace_summary.get("has_trace", false))
	var avg_sh := float(trace_summary.get("avg_final_sheet", 0.5))
	var tx_fwd := float(trace_summary.get("max_tx_fwd", 0.0))
	var lij_frac := float(trace_summary.get("lij_frac_final", 0.0))
	var min_bd := float(trace_summary.get("min_board", 1.0))
	var max_rud_all := float(trace_summary.get("max_rud_all", 0.0))
	var tack_count := int(m.get("tack_count", int(trace_summary.get("tack_count", 1))))
	var gybed_p1 := bool(trace_summary.get("mob_gybed_p1", false)) or bool(m.get("gybe_hit", false))

	var bear_s := float(trace_summary.get("mob_bear_away_s", -1.0))
	var p1_bak := bool(trace_summary.get("mob_p1_used_bak", true))
	var p1_sh := float(trace_summary.get("mob_p1_avg_sheet", 0.85))
	var p1_rud := float(trace_summary.get("mob_p1_max_rud", 1.0))
	var p1_lij := float(trace_summary.get("mob_p1_lij_frac", 0.0))
	var dw_dist := float(trace_summary.get("mob_downwind_dist_m", -1.0))
	var luff_loose := float(trace_summary.get("mob_luff_loose_frac", 0.0))
	var dwars := float(trace_summary.get("mob_tack_rel_bearing_deg", -1.0))

	var pt_lee := float(trace_summary.get("post_tack_lee_deg", float(m.get("post_tack_lee_deg", 0.0))))
	var pt_max_rud := float(trace_summary.get("post_tack_max_rud", 0.0))
	var slip_lee := float(trace_summary.get("slip_lee_deg", 0.0))
	var slip_avg_twa := float(trace_summary.get("slip_avg_twa_deg", 0.0))
	var slip_loose_early := float(trace_summary.get("slip_loose_early_frac", 0.0))
	var slip_pinch := float(trace_summary.get("slip_pinch_frac", 0.0))
	var slip_zig := int(trace_summary.get("slip_rud_reversals", 0))

	var items: Array = []

	# ================ TRIAGE 1: VEEL TE SNEL LANGS DRENKELING (speed_only -> ALLEEN snelheid & WAAROM!) ================
	if speed_ms >= 0.80:
		# Zoek de ECHTE oorzaak van de hoge snelheid (te laat overstag/dwarspeiling, te kort voor de wind, of te laat remmen!)
		if has_tr and ((dwars > 10.0 and dwars < 74.0) or slip_avg_twa > 60.0):
			items.append(_item("MOB-SPD-DWARS-LATE", 99, "snelheid",
				"Veel te snel langs de drenkeling (%.2f m/s / %.1f km/u) — te laat overstag (voorbij dwarspeiling!)" % [speed_ms, speed_ms * 3.6],
				"Doordat je voorbij de dwarspeiling doorvoer moest je op een te ruime lijn op de drenkeling af (6-DOF: 1,45–1,79 m/s!).",
				"Ga exact op dwarspeiling (~90° haaks op de boot) overstag zodat je aan de wind rustig kunt afremmen."))
		if has_tr and dw_dist > 0.0 and dw_dist < 11.5:
			items.append(_item("MOB-SPD-TOO-SHORT", 97, "snelheid",
				"Niet ver genoeg voor de wind doorgevaren (%.1f m ≈ %.1fL) — daardoor te krap & te snel (%.2f m/s)" % [dw_dist, dw_dist / 5.6, speed_ms],
				"6-DOF bewijs: bij slechts 1,2L (6,7 m) heb je geen ruimte voor een rustige aan-de-windse sliplijn (snelheid verdubbelt naar 0,96 m/s!).",
				"Vaar 2,5–3,5 bootlengtes (14–20 m) voor de wind door voordat je oploefde naar dwarspeiling."))
		if has_tr and bear_s > 5.8:
			items.append(_item("MOB-SPD-SLOW-BEAR", 94, "snelheid",
				"In fase 1 niet snel genoeg afgevallen (%.1f s) — daardoor ontregelde aanloop (%.2f m/s)" % [bear_s, speed_ms],
				"6-DOF bewijs: traag afvallen duwt de oppiksnelheid naar 0,93–1,14 m/s (2–3× te hard!).",
				"Gooi direct bij MOB: fok bak, grootzeil helemaal los, roer plat en gewicht aan loef!"))
		var why_brk := "Je kwam nog met te hoge snelheid op de drenkeling af."
		if has_tr and avg_sh < 0.65:
			why_brk = "Je zeilen bleven ~%d%% aangetrokken op de laatste meters." % int(round((1.0 - avg_sh) * 100.0))
		items.append(_item("MOB-SPD", 96, "snelheid",
			"Te laat killend afgeremd langs de drenkeling (%.2f m/s / %.1f km/u)" % [speed_ms, speed_ms * 3.6],
			why_brk + " (6-DOF: remmen op 5,5 m geeft 0,86 m/s vs 0,45 m/s vanaf 13 m!)",
			"Begin al op ~10–13 m vóór de drenkeling killend te remmen (nooit pas op 6–7 m!)."))
		items.sort_custom(_sort_by_impact)
		return {"mode": "speed_only", "primary_focus": "Snelheid & oorzaak", "items": items.slice(0, 3)}

	# ================ TRIAGE 2: DIEPE MOB OORZAAKANALYSE ================
	# Verborgen fout M1: Onbedoeld doorgijpen in fase 1
	if gybed_p1:
		items.append(_item("MOB-RC-GYBE", 98, "oorzaak",
			"Je gijpte onbedoeld door bij het afvallen in fase 1!",
			"6-DOF bewijs: een onbedoelde klapgijp gooit je naar de verkeerde boeg en kost 14,3 m afwijking!",
			"Val snel af tot vlak voor de wind (~160° TWA) zonder de wind achterlangs over te laten komen; zet het roer op tijd recht."))

	# Zwaard omhoog
	if has_tr and min_bd < 0.45:
		items.append(_item("MOB-RC-BOARD", 97, "oorzaak",
			"Je zwaard stond omhoog — daarom miste je de drenkeling ruim (%.1f m)" % dist_m,
			"In onze 6-DOF MOB-ablatie is zwaard omhoog de #1 enkele fout: +9,75 m mis, +15,5 m grotere lus en > 115 s!",
			"Houd het midzwaard tijdens de hele MOB-manoeuvre 100% omlaag (toets Z)."))

	# Praktijkfout #1: Niet snel genoeg afvallen (fase 1)
	if has_tr and bear_s > 5.8:
		var miss_p1: Array[String] = []
		if not p1_bak: miss_p1.append("fok niet bak")
		if p1_sh < 0.65: miss_p1.append("grootzeil niet helemaal los")
		if p1_rud < 0.75: miss_p1.append("roer niet plat")
		if p1_lij > 0.30: miss_p1.append("gewicht aan lij i.p.v. loef")
		var detail := (" (%s)" % ", ".join(miss_p1)) if not miss_p1.is_empty() else ""
		items.append(_item("MOB-RC-SLOW-BEAR", 95, "oorzaak",
			"Je viel in fase 1 niet snel genoeg af (%.1f s tot voor de wind)%s" % [bear_s, detail],
			"6-DOF bewijs: traag afvallen vergroot de lus en maakt de hele rest van de aanloop rommelig/te snel (0,93–1,14 m/s).",
			"Direct bij 'Man over boord': fok bak, grootzeil 100% los, roer helemaal plat op afvallen en gewicht aan loef!"))

	# Praktijkfout #2A: Te VER voor de wind doorvaren
	if (max_d > 38.0 or dw_dist > 25.0) and dist_m > 3.5:
		items.append(_item("MOB-WIDE", 96, "compactheid",
			"Je voer veel te ver voor de wind door (lus %.0f m) — hoofdoorzaak van de %.1f m afwijking" % [max_d, dist_m],
			"6-DOF ablatie: 6L → 3,5L alleen al redt 12,5 m (13,96 → 1,50 m), herstelt LOEF en bespaart 17,6 s! Alleen remtiming fixen hielp 0,00 m.",
			"Vaar slechts 2,5–3,5 bootlengtes (14–20 m) voor de wind door voordat je oploefde."))
	# Praktijkfout #2B: NIET VER GENOEG voor de wind doorvaren!
	elif has_tr and dw_dist > 0.0 and dw_dist < 11.5:
		items.append(_item("MOB-RC-TOO-SHORT", 94, "oorzaak",
			"Je voer niet ver genoeg voor de wind door (slechts %.1f m ≈ %.1f bootlengte)" % [dw_dist, dw_dist / 5.6],
			"Met minder dan 2 bootlengtes heb je te weinig ruimte voor een nette dwarspeiling en rustige aan-de-windse sliplijn (6-DOF: TWA tot 100°, 0,96 m/s!).",
			"Vaar 2,5–3,5 bootlengtes (14–20 m) voor de wind door vóórdat je rustig oploefde."))

	# Verborgen fout M2: Oploeven uit voor-de-wind met losse zeilen
	if has_tr and luff_loose > 0.35:
		items.append(_item("MOB-RC-LUFF-LOOSE", 93, "oorzaak",
			"Tijdens het oploeven naar aan de wind bleven de zeilen los — de boot verloor vaart",
			"6-DOF bewijs: zonder zeilen aan te trekken zakt de vaart weg naar 0,47 m/s en drijf je bij 4–5 Bft tot 36 m weg!",
			"Trek tijdens het oploeven uit voor-de-wind het grootzeil (en fok) rustig aan om direct snelheid te maken."))

	# Praktijkfout #3: Verkeerde inschatting DWARSPEILING (te vroeg > 106° of 2e overstag vs te laat < 74°)
	if has_tr and (tack_count >= 2 or (dwars > 106.0 and dist_m > 2.2)):
		var dw_txt := ("2e overstag nodig!" if tack_count >= 2 else ("overstag al bij peiling %.0f° i.p.v. ~90°" % dwars))
		items.append(_item("MOB-RC-DWARS-EARLY", 93, "oorzaak",
			"Fout in dwarspeiling: te vroeg overstag gegaan (%s)" % dw_txt,
			"Als je vóór de dwarspeiling overstag gaat ligt de drenkeling te hoog aan de wind; knijpen geeft 23°–42° verlijeren en 7–10 m mis!",
			"Vaar aan de wind door tot de drenkeling exact dwars (~90° haaks op de mast/boot) zit en ga dán pas overstag."))
	elif has_tr and ((dwars > 10.0 and dwars < 74.0) or slip_avg_twa > 60.0):
		items.append(_item("MOB-RC-DWARS-LATE", 92, "oorzaak",
			"Fout in dwarspeiling: te laat overstag gegaan — daardoor een te ruime lijn op de drenkeling",
			"6-DOF bewijs: doorvaren voorbij de dwarspeiling vergroot de lus (50 m) en maakt afremmen veel lastiger (tot 1,45–1,79 m/s!).",
			"Ga eerder overstag zodra de drenkeling dwars (90°) naast de boot zit."))

	# Verkeerde (lij)zijde
	if not windward_ok:
		items.append(_item("MOB-LEE", 94, "oorzaak",
			"Drenkeling kwam aan de lijzijde in plaats van loefzijde uit",
			"Aan lij hangt de boot lager en loop je risico om over de drenkeling heen te drijven.",
			"Mik iets aan lij van de drenkeling op een aan-de-windse sliplijn zodat hij aan loef achter de zijstag langszij komt."))

	# Praktijkfout #4: Aan-de-windse lijn uitvaren fouten (gelijk aan hogerwal!)
	if has_tr and (pt_lee > 11.5 or (dist_m > 4.5 and max_rud_all >= 0.90 and pt_lee > 8.0)):
		var pt_m_why := "6-DOF bewijs: verlijeren na een slordige overstag (%.1f°) duwt je 9,2–9,8 m uit koers én naar de lijzijde!" % pt_lee
		if pt_max_rud > 0.42:
			pt_m_why = "Je stuurde tijdens het aanspringen al bij (roer %.0f%%) waardoor je direct na de overstag %.1f° verlijerde." % [pt_max_rud * 100.0, pt_lee]
		items.append(_item("MOB-RC-POSTTACK-LEE", 92, "oorzaak",
			"Te veel verlijerd direct ná de overstag (gem. %.1f°)" % pt_lee,
			pt_m_why,
			"Stuur na dwarspeiling rustig overstag (55–68% roer, kort bak -18°, boot vlak, roer recht tijdens aanspringen)."))

	if has_tr and slip_pinch > 0.25 and dist_m > 2.2:
		items.append(_item("MOB-RC-PINCH", 91, "oorzaak",
			"Je kneep te hoog aan de wind op de MOB-sliplijn (< 37°) — daardoor ging je sterk verlijeren (%.1f°)" % slip_lee,
			"6-DOF bewijs: knijpen op de MOB-sliplijn geeft 23°–42° verlijeren en laat je 7–10 m naast de drenkeling uitkomen!",
			"Houd ~45°–50° TWA met constante druk zodat het zwaard blijft dragen."))
	elif has_tr and (slip_loose_early > 0.30 and dist_m > 2.5):
		items.append(_item("MOB-RC-SLIP-LOOSE", 91, "oorzaak",
			"Te veel verlijerd op de sliplijn (%.1f°): zeilen te vroeg helemaal los gegooid" % slip_lee,
			"6-DOF bewijs: helemaal los op de MOB-sliplijn laat je 20–23 m vóór de drenkeling doodvallen!",
			"Houd de zeilen killend bij en begin pas vanaf ~10–13 m echt af te remmen."))
	elif has_tr and slip_zig >= 3 and slip_lee > 15.0:
		items.append(_item("MOB-RC-SLIP-ZIGZAG", 85, "oorzaak",
			"Verlijerd op de sliplijn door onrustig heen-en-weer sturen (%d×)" % slip_zig,
			"Onrustig sturen op de sliplijn kost snelheid en vergroot het verlijeren.",
			"Stuur één rechte aan-de-windse lijn uit en doseer snelheid met de schoten."))

	if dist_m > 2.4:
		if has_tr and tx_fwd > 0.40:
			items.append(_item("MOB-SHORT-BOW", 90, "oorzaak",
				"Je kwam %.1f m tekort omdat het gewicht te ver voorin zat" % dist_m,
				"6-DOF ablatie: voorin zitten remt de sliplijn met +2,1 m (3 Bft) tot +4,1 m (4–5 Bft); trim fixen redde 8,2 m!",
				"Houd het gewicht langsscheeps in het midden op de sliplijn."))
		elif has_tr and lij_frac > 0.30:
			items.append(_item("MOB-SHORT-LIJ", 84, "oorzaak",
				"Je dreef %.1f m langs de drenkeling door aan lij te hangen" % dist_m,
				"Helling verlaagt de zwaardwerking (cos φ) en geeft meer verlijeren.",
				"Houd de boot vlak/licht aan loef op de sliplijn."))
		elif items.is_empty():
			items.append(_item("MOB-DIST", 82, "oorzaak",
				"Nog %.1f m van de drenkeling vandaan" % dist_m,
				"Waarschijnlijk niet strak genoeg op de sliplijn gestuurd of te vroeg stilgevallen.",
				"Stuur na dwarspeiling + overstag in één rechte aan-de-windse lijn op de drenkeling af."))

	if max_d > 38.0 and dist_m <= 3.5 and items.size() < 2:
		items.append(_item("MOB-WIDE", 70, "compactheid",
			"MOB-lus was onnodig groot (%.0f m van drenkeling)" % max_d,
			"Te lang voor de wind doorvaren (r(maxD) = +0,53) vergroot het risico de drenkeling kwijt te raken.",
			"Vaar slechts 2,5–3,5 bootlengtes voor de wind voordat je oploefde."))

	if items.is_empty() and speed_ms > 0.25:
		items.append(_item("MOB-POL-SPD", 45, "fijn",
			"Netjes opgepikt! Alleen nog iets zachter (%.2f m/s; EV-B ≤ 0,30 · EV-C ≤ 0,22)" % speed_ms,
			"Goede loefzijde-aankomst.",
			"Start het killend afremmen op ~12–13 m."))

	items.sort_custom(_sort_by_impact)
	var top_imp := int(items[0]["impact"]) if not items.is_empty() else 0
	var out: Array = []
	for it in items:
		if top_imp >= 70 and int(it["impact"]) < 48:
			continue
		out.append(it)
		if out.size() >= 3:
			break
	return {
		"mode": "root_cause" if top_imp >= 65 else "polish",
		"primary_focus": str(out[0]["cause_type"]) if not out.is_empty() else "top",
		"items": out,
	}


static func _item(id: String, impact: int, cause_type: String, headline: String, why: String, fix: String) -> Dictionary:
	return {
		"id": id,
		"impact": impact,
		"cause_type": cause_type,
		"headline": headline,
		"why": why,
		"fix": fix,
	}


static func _sort_by_impact(a: Dictionary, b: Dictionary) -> bool:
	return int(a["impact"]) > int(b["impact"])
