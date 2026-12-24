extends SceneTree
## Headless tests voor de Root-Cause & Impact-Ranked Feedback Engine (RootCauseAnalyzer)
## + max 3 feedbackpunten + random oefenvariatie in ManoeuvreLab.
## Run: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_root_cause.gd

const RCA := preload("res://scripts/academy/root_cause_analyzer.gd")

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _wait(frames: int) -> void:
	for _i in frames:
		await process_frame


func _run() -> void:
	print("=== RootCauseAnalyzer, Max-3 Feedback & Oefenvariatie Test ===")

	# 1. opname1.mp4 scenario: 0,43 m/s, 72°, 6,9 m naast mikpunt, geen overstag, afgevallen naar -100°, late opschieter, zeilen 42/50%
	var tr_op1 := {
		"has_trace": true, "wind_ms": 4.8, "max_approach_twa_deg": 100.0,
		"avg_final_sheet": 0.58, "avg_final_jib_sheet": 0.50, "max_spd": 1.08,
		"min_board": 1.0, "max_rud_final": 0.85, "passed_center_m": 6.9,
		"lij_frac_final": 0.0, "max_tx_fwd": 0.0,
	}
	var res_op1 := ArrivalScorer.score_dock({
		"clearance_m": 0.0, "speed_ms": 0.43, "normal_speed_ms": 0.40, "impact_ms": 0.43,
		"angle_deg": 72.0, "wal": "hoger", "along_err_m": 6.9, "jetty_half_len": 14.0,
		"tack_required": true, "tack_done": false, "trace_summary": tr_op1, "elapsed_s": 40.1,
	})
	var tips_op1: Array = res_op1["tips"]
	_assert(str(res_op1["feedback_mode"]) == "root_cause", "opname1.mp4 -> mode is 'root_cause' (got '%s')" % str(res_op1["feedback_mode"]))
	_assert(tips_op1.size() >= 1 and tips_op1.size() <= 3, "opname1.mp4 geeft max 3 feedbackpunten (%d)" % tips_op1.size())
	_assert(str(tips_op1[0]).find("overstag") != -1 and str(tips_op1[0]).find("100°") != -1, "#1 feedback legt ECHTE oorzaak uit (geen overstag + halve wind 100°): %s" % str(tips_op1[0]).get_slice("\n", 0))
	var has_minor_spd := false
	for t in tips_op1:
		if str(t).find("Iets zachter aankomen") != -1:
			has_minor_spd = true
	_assert(not has_minor_spd, "Kleine snelheidstip is onderdrukt bij grote koers-/overstagfout")

	# 2. Harde botsing (7 km/u = 1,94 m/s) + 3 m naast mikpunt -> ALLEEN snelheid & WAAROM, GEEN locatie-feedback!
	var tr_ram := {
		"has_trace": true, "wind_ms": 5.0, "max_approach_twa_deg": 84.0,
		"avg_final_sheet": 0.25, "avg_final_jib_sheet": 0.25, "max_spd": 1.98,
		"min_board": 1.0, "max_rud_final": 0.30, "passed_center_m": 3.0,
		"lij_frac_final": 0.0, "max_tx_fwd": 0.0,
	}
	var res_ram := ArrivalScorer.score_dock({
		"clearance_m": 0.0, "speed_ms": 1.94, "normal_speed_ms": 1.40, "impact_ms": 1.94,
		"angle_deg": 52.0, "wal": "hoger", "along_err_m": 3.0, "jetty_half_len": 14.0,
		"tack_required": true, "tack_done": true, "trace_summary": tr_ram, "elapsed_s": 22.0,
	})
	var tips_ram: Array = res_ram["tips"]
	_assert(str(res_ram["feedback_mode"]) == "speed_only", "7 km/u botsing + 3 m naast -> mode is 'speed_only' (got '%s')" % str(res_ram["feedback_mode"]))
	_assert(tips_ram.size() >= 1 and tips_ram.size() <= 3, "7 km/u scenario geeft max 3 punten (%d)" % tips_ram.size())
	var mentions_location := false
	for t in tips_ram:
		var low := str(t).to_lower()
		if low.find("3.0 m") != -1 or low.find("3,0 m") != -1 or low.find("mikpunt") != -1 or low.find("naast het") != -1:
			mentions_location = true
	_assert(not mentions_location, "7 km/u crash geeft GEEN locatie-/mikpunt-feedback!")
	_assert(str(tips_ram[0]).find("ruim") != -1 or str(tips_ram[0]).find("killend") != -1, "#1 punt legt uit WAAROM hij zo hard ging: %s" % str(tips_ram[0]).get_slice("\n", 0))

	# 3. Lagerwal harde botsing: grootzeil nog op staat #1, fok #2, laat opdraaien #3 (max 3!)
	var tr_lw := {
		"has_trace": true, "wind_ms": 5.0, "turn_up_dist_m": 3.2, "turn_up_max_rud": 0.50,
		"jib_drop_dist_m": 6.0, "max_spd": 1.6,
	}
	var res_lw := ArrivalScorer.score_dock({
		"clearance_m": 0.0, "speed_ms": 1.35, "normal_speed_ms": 1.15, "impact_ms": 1.35,
		"angle_deg": 75.0, "wal": "lager", "main_hoist": 1.0, "jib_hoist": 1.0,
		"trace_summary": tr_lw, "elapsed_s": 30.0,
	})
	_assert(str(res_lw["feedback_mode"]) == "speed_only" and (res_lw["tips"] as Array).size() == 3, "Lagerwal crash -> speed_only + max 3 oorzaken (%d)" % (res_lw["tips"] as Array).size())
	_assert(str(res_lw["tips"][0]).to_lower().find("grootzeil") != -1, "Lagerwal crash #1 = grootzeil nog gehesen")

	# 4. Lagerwal zacht maar te vroeg opgedraaid (12 m) -> diagnose 'te vroeg opgedraaid'
	var tr_lwe := {"has_trace": true, "wind_ms": 5.0, "turn_up_dist_m": 12.2, "turn_up_max_rud": 1.0}
	var res_lwe := ArrivalScorer.score_dock({
		"clearance_m": 0.25, "speed_ms": 0.22, "normal_speed_ms": 0.19, "impact_ms": 0.0,
		"angle_deg": 39.0, "wal": "lager", "main_hoist": 0.0, "jib_hoist": 0.0,
		"trace_summary": tr_lwe, "elapsed_s": 60.0,
	})
	_assert(str(res_lwe["tips"][0]).to_lower().find("vroeg") != -1, "Lagerwal 12 m opdraai -> #1 'te vroeg opgedraaid'")

	# 5. MOB te snel -> speed_only + rem op 10-13 m tip
	var res_mob := ArrivalScorer.score_mob({
		"dist_m": 1.8, "speed_ms": 1.10, "windward_ok": false, "max_dist_mob_m": 44.0,
		"trace_summary": {"has_trace": true, "wind_ms": 5.0, "avg_final_sheet": 0.35},
	})
	_assert(str(res_mob["feedback_mode"]) == "speed_only" and (res_mob["tips"] as Array).size() <= 3, "MOB 1,10 m/s -> speed_only & max 3 punten")

	# 5b. MOB zwaard omhoog (#1 enkele fout: +9,75 m!)
	var res_mob_bd := ArrivalScorer.score_mob({
		"dist_m": 10.9, "speed_ms": 0.44, "windward_ok": true, "max_dist_mob_m": 46.5,
		"trace_summary": {"has_trace": true, "wind_ms": 5.0, "min_board": 0.0, "max_tx_fwd": 0.0},
	})
	_assert(str(res_mob_bd["tips"][0]).to_lower().find("zwaard") != -1, "MOB zwaard omhoog -> #1 'zwaard stond omhoog'")

	# 5c. MOB multi-fault (6L + voorin + lij) -> #1 = te ver voor de wind (12,5 m winst!), max 3 punten
	var res_mob_mf := ArrivalScorer.score_mob({
		"dist_m": 13.9, "speed_ms": 0.14, "windward_ok": false, "max_dist_mob_m": 42.4,
		"trace_summary": {"has_trace": true, "wind_ms": 5.0, "min_board": 1.0, "max_tx_fwd": 0.70, "lij_frac_final": 0.6},
	})
	_assert((res_mob_mf["tips"] as Array).size() == 3 and str(res_mob_mf["tips"][0]).to_lower().find("voor de wind") != -1, "MOB multi-fault -> #1 'te ver voor de wind' + max 3 (%d)" % (res_mob_mf["tips"] as Array).size())

	# 5d. ALLE 11 PRAKTIJKFOUTEN + VERBORGEN FOUTEN HERKENNING
	# HW1: verlijeren NA overstag (bijsturen bij aanspringen)
	var hw_f1 := ArrivalScorer.score_dock({
		"clearance_m": 0.3, "speed_ms": 0.25, "normal_speed_ms": 0.10, "impact_ms": 0.0,
		"angle_deg": 42.0, "wal": "hoger", "along_err_m": 4.2, "tack_required": true, "tack_done": true, "tack_count": 1,
		"trace_summary": {"has_trace": true, "wind_ms": 5.0, "min_board": 1.0, "post_tack_lee_deg": 15.0, "post_tack_max_rud": 0.72, "slip_avg_twa_deg": 48.0, "slip_lee_deg": 12.0},
	})
	_assert(str(hw_f1["tips"][0]).to_lower().find("ná de overstag") != -1, "HW1 herkent verlijeren NA de overstag")

	# HW2: verlijeren BIJ HET UITVAREN van de lijn (helemaal los / onder kritische snelheid)
	var hw_f2 := ArrivalScorer.score_dock({
		"clearance_m": 2.9, "speed_ms": 0.16, "normal_speed_ms": 0.0, "impact_ms": 0.0,
		"angle_deg": 44.0, "wal": "hoger", "along_err_m": 1.0, "tack_required": true, "tack_done": true, "tack_count": 1,
		"trace_summary": {"has_trace": true, "wind_ms": 5.0, "min_board": 1.0, "post_tack_lee_deg": 4.0, "slip_lee_deg": 26.3, "slip_loose_early_frac": 0.55, "slip_avg_twa_deg": 47.0},
	})
	_assert(str(hw_f2["tips"][0]).to_lower().find("uitvaren van de lijn") != -1, "HW2 herkent verlijeren bij uitvaren van de lijn (helemaal los)")

	# HW3: te VROEG overstag -> 2e overstag nodig!
	var hw_f3 := ArrivalScorer.score_dock({
		"clearance_m": 0.2, "speed_ms": 0.18, "normal_speed_ms": 0.05, "impact_ms": 0.0,
		"angle_deg": 42.0, "wal": "hoger", "along_err_m": 1.2, "tack_required": true, "tack_done": true, "tack_count": 2,
		"trace_summary": {"has_trace": true, "wind_ms": 5.0, "min_board": 1.0, "tack_count": 2},
	})
	_assert(str(hw_f3["tips"][0]).to_lower().find("te vroeg overstag") != -1 and int(hw_f3["wsa_level"]) <= 3, "HW3 herkent te vroeg overstag (2e overstag -> max WSA 3)")

	# HW4: te LAAT overstag -> te ruime lijn & te hoge snelheid!
	var hw_f4 := ArrivalScorer.score_dock({
		"clearance_m": 0.0, "speed_ms": 1.45, "normal_speed_ms": 0.90, "impact_ms": 1.20,
		"angle_deg": 45.0, "wal": "hoger", "along_err_m": 2.4, "tack_required": true, "tack_done": true, "tack_count": 1,
		"trace_summary": {"has_trace": true, "wind_ms": 5.0, "min_board": 1.0, "slip_avg_twa_deg": 64.0, "slip_max_twa_deg": 75.0, "avg_final_sheet": 0.30},
	})
	_assert(str(hw_f4["feedback_mode"]) == "speed_only" and str(hw_f4["tips"][0]).to_lower().find("te laat overstag") != -1, "HW4 herkent te laat overstag -> te ruime lijn & hoge snelheid (speed_only)")

	# HW Verborgen H1 (doodvallen in overstag) & H2 (knijpen) & H3 (zeilbalans)
	var hw_h1 := ArrivalScorer.score_dock({
		"clearance_m": 15.0, "speed_ms": 0.30, "normal_speed_ms": 0.0, "impact_ms": 0.0,
		"angle_deg": 55.0, "wal": "hoger", "along_err_m": 7.0, "tack_required": true, "tack_done": true, "tack_count": 1,
		"trace_summary": {"has_trace": true, "wind_ms": 5.0, "min_board": 1.0, "post_tack_min_spd": 0.29},
	})
	_assert(str(hw_h1["tips"][0]).to_lower().find("stil in de overstag") != -1, "HW Verborgen H1 herkent doodvallen in overstag")

	# LW1: al uit de wind draaien tijdens grootzeil strijken
	var lw_f1 := ArrivalScorer.score_dock({
		"clearance_m": 0.30, "speed_ms": 0.34, "normal_speed_ms": 0.18, "impact_ms": 0.0,
		"angle_deg": 12.0, "wal": "lager", "main_hoist": 0.0, "jib_hoist": 0.0,
		"trace_summary": {"has_trace": true, "wind_ms": 5.0, "saw_main_drop": true, "main_drop_max_twa_deg": 48.0, "main_drop_avg_jib_sheet": 0.35, "lw_used_bak": true},
	})
	_assert(str(lw_f1["tips"][0]).to_lower().find("uit de wind") != -1, "LW1 herkent al uit de wind draaien tijdens grootzeil strijken")

	# LW2: niet boven mikpunt manoeuvre beginnen
	var lw_f2 := ArrivalScorer.score_dock({
		"clearance_m": 0.30, "speed_ms": 0.24, "normal_speed_ms": 0.16, "impact_ms": 0.0,
		"angle_deg": 7.0, "wal": "lager", "main_hoist": 0.0, "jib_hoist": 0.0, "along_err_m": 11.5,
		"trace_summary": {"has_trace": true, "wind_ms": 5.0, "saw_main_drop": true, "main_drop_max_twa_deg": 16.0, "main_drop_start_along_m": 10.2, "lw_used_bak": true},
	})
	_assert(str(lw_f2["tips"][0]).to_lower().find("boven het mikpunt") != -1, "LW2 herkent niet boven mikpunt beginnen")

	# LW3: opdraai verpesten (overturn) + LW Verborgen L2 (geen fok bak)
	var lw_f3 := ArrivalScorer.score_dock({
		"clearance_m": 0.30, "speed_ms": 0.28, "normal_speed_ms": 0.20, "impact_ms": 0.0,
		"angle_deg": 26.0, "wal": "lager", "main_hoist": 0.0, "jib_hoist": 0.0,
		"trace_summary": {"has_trace": true, "wind_ms": 5.0, "saw_main_drop": true, "lw_used_bak": true, "turn_up_dist_m": 8.2, "turn_up_max_rud": 1.0, "turn_up_min_twa_deg": 55.0},
	})
	_assert(str(lw_f3["tips"][0]).to_lower().find("doorgedraaid") != -1, "LW3 herkent te ver doordraaien bij opdraai")

	# MOB1 (traag afvallen), MOB2 (te kort voor de wind), MOB3 (dwarspeiling fout), MOB Verborgen M1 (klapgijp)
	var mob_f1 := ArrivalScorer.score_mob({
		"dist_m": 2.0, "speed_ms": 0.55, "windward_ok": true, "max_dist_mob_m": 34.0,
		"trace_summary": {"has_trace": true, "wind_ms": 5.0, "min_board": 1.0, "mob_bear_away_s": 7.4, "mob_p1_used_bak": false, "mob_p1_avg_sheet": 0.35},
	})
	_assert(str(mob_f1["tips"][0]).to_lower().find("snel genoeg af") != -1, "MOB1 herkent niet snel genoeg afvallen (+ oorzaak fok bak / grootzeil)")

	var mob_f2 := ArrivalScorer.score_mob({
		"dist_m": 1.6, "speed_ms": 0.58, "windward_ok": true, "max_dist_mob_m": 25.0,
		"trace_summary": {"has_trace": true, "wind_ms": 5.0, "min_board": 1.0, "mob_downwind_dist_m": 6.8},
	})
	_assert(str(mob_f2["tips"][0]).to_lower().find("niet ver genoeg voor de wind") != -1, "MOB2 herkent niet ver genoeg voor de wind doorvaren (1,2L)")

	var mob_f3 := ArrivalScorer.score_mob({
		"dist_m": 4.2, "speed_ms": 0.45, "windward_ok": true, "max_dist_mob_m": 32.0,
		"trace_summary": {"has_trace": true, "wind_ms": 5.0, "min_board": 1.0, "mob_tack_rel_bearing_deg": 116.0, "tack_count": 1},
	})
	_assert(str(mob_f3["tips"][0]).to_lower().find("dwarspeiling") != -1, "MOB3 herkent fout in inschatting dwarspeiling")

	var mob_m1 := ArrivalScorer.score_mob({
		"dist_m": 14.0, "speed_ms": 0.20, "windward_ok": true, "max_dist_mob_m": 32.0,
		"trace_summary": {"has_trace": true, "wind_ms": 5.0, "min_board": 1.0, "mob_gybed_p1": true},
	})
	_assert(str(mob_m1["tips"][0]).to_lower().find("gijpte") != -1, "MOB Verborgen M1 herkent onbedoeld doorgijpen in fase 1")

	# 6. Random variatie in ManoeuvreLab zelf-oefenmodus (M11)
	change_scene_to_file("res://scenes/academy/manoeuvre_lab.tscn")
	await _wait(4)
	var lab: ManoeuvreLab = current_scene as ManoeuvreLab
	lab.load_manoeuvre_by_id("M11")
	await _wait(2)
	lab.practice_randomize = true
	var seen_pos: Dictionary = {}
	var seen_spd: Dictionary = {}
	for i in range(6):
		if i == 0:
			lab.start_practice()
		else:
			lab.restart_practice_attempt()
		await _wait(1)
		seen_pos["%.2f,%.2f" % [lab.phys.pos.x, lab.phys.pos.z]] = true
		seen_spd["%.2f" % lab.phys.u] = true
	_assert(seen_pos.size() >= 4, "Oefenmodus varieert startpositie/afstand tot steiger (%d/6 uniek)" % seen_pos.size())
	_assert(seen_spd.size() >= 4, "Oefenmodus varieert beginsnelheid (%d/6 uniek)" % seen_spd.size())

	print("=== DONE: %d failure(s) ===" % _failures)
	quit(0 if _failures == 0 else 1)
