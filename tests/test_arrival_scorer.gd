extends SceneTree
## Headless test voor ArrivalScorer (1-5 sterren, WSA 1-4, snelheidsscore & verbetertips)
## + "Probeer zelf"-modus UI (uitlegkaart linksboven & onderbalk weg, auto-stop met scorekaart).
## Run: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_arrival_scorer.gd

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
	print("=== ArrivalScorer & Probeer-zelf Resultaatkaart ===")

	# 1. WSA 4 (5 sterren): superzacht, parallel, eitje speling
	var r4 := ArrivalScorer.score_dock({
		"clearance_m": 0.16, "speed_ms": 0.18, "normal_speed_ms": 0.10, "impact_ms": 0.0,
		"angle_deg": 2.0, "wal": "lager", "main_hoist": 0.0, "jib_hoist": 0.0, "hit_count": 0, "elapsed_s": 42.0,
	})
	_assert(int(r4["stars"]) == 5 and int(r4["wsa_level"]) == 4, "Superzachte strakke lagerwal = 5 sterren / WSA 4 (%d★, WSA %d)" % [int(r4["stars"]), int(r4["wsa_level"])])
	_assert(int(r4["speed_score_pct"]) >= 90, "Snelheidsscore hoog bij 0,18 m/s (%d%%)" % int(r4["speed_score_pct"]))

	# 2. WSA 3 (4 sterren): netjes & beheerst
	var r3 := ArrivalScorer.score_dock({
		"clearance_m": 0.50, "speed_ms": 0.32, "normal_speed_ms": 0.25, "impact_ms": 0.22,
		"angle_deg": 11.0, "wal": "lager", "main_hoist": 0.0, "jib_hoist": 0.0, "hit_count": 1, "elapsed_s": 48.0,
	})
	_assert(int(r3["stars"]) == 4 and int(r3["wsa_level"]) == 3, "Nette aanleg = 4 sterren / WSA 3 (%d★, WSA %d)" % [int(r3["stars"]), int(r3["wsa_level"])])
	_assert((r3["tips"] as Array).size() >= 1, "WSA 3 geeft concrete verbetertips")

	# 3. WSA 2 (2-3 sterren): redelijk maar te verbeteren
	var r2 := ArrivalScorer.score_dock({
		"clearance_m": 0.90, "speed_ms": 0.50, "normal_speed_ms": 0.42, "impact_ms": 0.40,
		"angle_deg": 18.0, "wal": "lager", "main_hoist": 0.0, "jib_hoist": 0.0, "hit_count": 1, "elapsed_s": 55.0,
	})
	_assert(int(r2["wsa_level"]) == 2 and int(r2["stars"]) in [2, 3], "Redelijke aanleg = WSA 2 (%d★, WSA %d)" % [int(r2["stars"]), int(r2["wsa_level"])])

	# 4. WSA 1 (1 ster): veel te hard & scheef & zeilen nog op
	var r1 := ArrivalScorer.score_dock({
		"clearance_m": 1.60, "speed_ms": 1.20, "normal_speed_ms": 1.00, "impact_ms": 1.05,
		"angle_deg": 48.0, "wal": "lager", "main_hoist": 1.0, "jib_hoist": 1.0, "hit_count": 3, "elapsed_s": 30.0,
	})
	_assert(int(r1["stars"]) == 1 and int(r1["wsa_level"]) == 1, "Harde scheve aanleg = 1 ster / WSA 1 (%d★, WSA %d)" % [int(r1["stars"]), int(r1["wsa_level"])])
	_assert((r1["tips"] as Array).size() >= 3, "Harde scheve aanleg geeft meerdere duidelijke verbetertips (%d)" % (r1["tips"] as Array).size())

	# 5. Hogerwal (sliplanding): 42° is ideaal (geen hoekstraf!)
	var rh := ArrivalScorer.score_dock({
		"clearance_m": 0.20, "speed_ms": 0.16, "normal_speed_ms": 0.10, "impact_ms": 0.0,
		"angle_deg": 42.0, "wal": "hoger", "main_hoist": 1.0, "jib_hoist": 1.0, "hit_count": 0, "elapsed_s": 28.0,
	})
	_assert(int(rh["stars"]) == 5 and int(rh["wsa_level"]) == 4, "Sliplanding hogerwal onder 42° = 5 sterren / WSA 4 (%d★, WSA %d)" % [int(rh["stars"]), int(rh["wsa_level"])])

	# 5b. Hogerwal: 3 m ervoor stilvallen = fout (1 ster), iets te hard tegen de steiger = acceptabel (2 sterren)
	var rh_short := ArrivalScorer.score_dock({
		"clearance_m": 3.0, "speed_ms": 0.05, "normal_speed_ms": 0.0, "impact_ms": 0.0,
		"angle_deg": 42.0, "wal": "hoger", "main_hoist": 1.0, "jib_hoist": 1.0, "hit_count": 0, "elapsed_s": 35.0,
	})
	_assert(int(rh_short["stars"]) == 1 and int(rh_short["wsa_level"]) == 1, "3 m voor de steiger stoppen = fout / 1 ster (%d★, WSA %d)" % [int(rh_short["stars"]), int(rh_short["wsa_level"])])
	var rh_bump := ArrivalScorer.score_dock({
		"clearance_m": 0.0, "speed_ms": 0.72, "normal_speed_ms": 0.60, "impact_ms": 0.72,
		"angle_deg": 42.0, "wal": "hoger", "main_hoist": 1.0, "jib_hoist": 1.0, "hit_count": 1, "elapsed_s": 26.0,
	})
	_assert(int(rh_bump["stars"]) == 2 and int(rh_bump["wsa_level"]) == 1, "Iets te hard tegen de steiger aankomen = acceptabel / 2 sterren (%d★, WSA %d)" % [int(rh_bump["stars"]), int(rh_bump["wsa_level"])])

	# 5c. Hogerwal: overstag-eis + WSA 1–4 mikpunt midden op de steiger (±1,5 / ±3 / ±6 / hele steiger)
	var rh_no_tack := ArrivalScorer.score_dock({
		"clearance_m": 0.05, "speed_ms": 0.15, "normal_speed_ms": 0.02, "impact_ms": 0.0,
		"angle_deg": 42.0, "wal": "hoger", "hit_count": 0, "along_err_m": 0.5, "jetty_half_len": 14.0,
		"tack_required": true, "tack_done": false,
	})
	_assert(int(rh_no_tack["stars"]) == 1 and int(rh_no_tack["wsa_level"]) == 1, "Hogerwal zonder overstag = max 1 ster / WSA 1 (%d★, WSA %d)" % [int(rh_no_tack["stars"]), int(rh_no_tack["wsa_level"])])
	var rh_w4 := ArrivalScorer.score_dock({
		"clearance_m": 0.05, "speed_ms": 0.15, "normal_speed_ms": 0.02, "impact_ms": 0.0,
		"angle_deg": 42.0, "wal": "hoger", "hit_count": 0, "along_err_m": 1.2, "jetty_half_len": 14.0,
		"tack_required": true, "tack_done": true,
	})
	_assert(int(rh_w4["wsa_level"]) == 4 and int(rh_w4["stars"]) == 5, "Hogerwal mikpunt 1,2 m (<=1,5 m) met overstag = WSA 4 / 5★")
	var rh_w3 := ArrivalScorer.score_dock({
		"clearance_m": 0.05, "speed_ms": 0.15, "normal_speed_ms": 0.02, "impact_ms": 0.0,
		"angle_deg": 42.0, "wal": "hoger", "hit_count": 0, "along_err_m": 2.8, "jetty_half_len": 14.0,
		"tack_required": true, "tack_done": true,
	})
	_assert(int(rh_w3["wsa_level"]) == 3, "Hogerwal mikpunt 2,8 m (<=3 m) = WSA 3 (got WSA %d)" % int(rh_w3["wsa_level"]))
	var rh_w2 := ArrivalScorer.score_dock({
		"clearance_m": 0.05, "speed_ms": 0.15, "normal_speed_ms": 0.02, "impact_ms": 0.0,
		"angle_deg": 42.0, "wal": "hoger", "hit_count": 0, "along_err_m": 5.5, "jetty_half_len": 14.0,
		"tack_required": true, "tack_done": true,
	})
	_assert(int(rh_w2["wsa_level"]) == 2, "Hogerwal mikpunt 5,5 m (<=6 m) = WSA 2 (got WSA %d)" % int(rh_w2["wsa_level"]))
	var rh_w1 := ArrivalScorer.score_dock({
		"clearance_m": 0.05, "speed_ms": 0.15, "normal_speed_ms": 0.02, "impact_ms": 0.0,
		"angle_deg": 42.0, "wal": "hoger", "hit_count": 0, "along_err_m": 9.0, "jetty_half_len": 14.0,
		"tack_required": true, "tack_done": true,
	})
	_assert(int(rh_w1["wsa_level"]) == 1 and int(rh_w1["stars"]) == 2, "Hogerwal mikpunt 9,0 m (>6 m, op steiger) = WSA 1 / 2★")

	# 6. MOB scoring: rustig & dichtbij aan loef vs snel aan lij
	var rm4 := ArrivalScorer.score_mob({"dist_m": 1.2, "speed_ms": 0.25, "windward_ok": true, "elapsed_s": 60.0})
	var rm1 := ArrivalScorer.score_mob({"dist_m": 3.5, "speed_ms": 1.10, "windward_ok": false, "elapsed_s": 80.0})
	_assert(int(rm4["stars"]) == 5 and int(rm4["wsa_level"]) == 4, "Goede MOB = 5 sterren / WSA 4")
	_assert(int(rm1["stars"]) == 1 and int(rm1["wsa_level"]) == 1, "Snelle MOB aan lij = 1 ster / WSA 1")

	# 6b. Overstag scoring (1–5 sterren) op basis van 6-DOF analyse
	var rt5 := ArrivalScorer.score_tack({
		"tack_done": true, "gybe_hit": false, "min_spd_ms": 0.71, "end_spd_ms": 1.02,
		"avg_lee_deg": 4.6, "max_rudder": 0.56, "max_trim_x": 0.0, "elapsed_s": 18.0,
	})
	_assert(int(rt5["stars"]) == 5 and int(rt5["wsa_level"]) == 4, "Optimale overstag = 5 sterren / WSA 4 (%d★, WSA %d)" % [int(rt5["stars"]), int(rt5["wsa_level"])])
	var rt_bad := ArrivalScorer.score_tack({
		"tack_done": true, "gybe_hit": false, "min_spd_ms": 0.42, "end_spd_ms": 0.70,
		"avg_lee_deg": 14.5, "max_rudder": 1.0, "max_trim_x": 0.65, "elapsed_s": 25.0,
	})
	_assert(int(rt_bad["stars"]) <= 2 and (rt_bad["tips"] as Array).size() >= 3, "Slechte overstag (vol roer, voorin, veel verlijeren) = max 2★ + tips (%d★)" % int(rt_bad["stars"]))

	# 7. Scène-integratie in ManoeuvreLab
	print("-- Scène-integratie: uitleg & onderbalk verborgen + auto-stop scorekaart --")
	change_scene_to_file("res://scenes/academy/manoeuvre_lab.tscn")
	await _wait(4)
	var lab: ManoeuvreLab = current_scene as ManoeuvreLab
	_assert(lab != null, "ManoeuvreLab geladen")
	lab.load_manoeuvre_by_id("M12")
	await _wait(2)
	_assert(lab._intro_card.visible and lab._bar_panel.visible and not lab._practice_top_btns.visible, "Uitlegmodus toont uitlegkaart en onderbalk")

	lab.start_practice()
	await _wait(2)
	_assert(not lab._intro_card.visible and not lab._bar_panel.visible, "Probeer-zelf modus verbergt uitlegkaart linksboven en onderbalk")
	_assert(lab._practice_top_btns.visible and not lab._result_panel.visible, "Compacte knoppen zichtbaar en scorekaart nog verborgen")

	# Simuleer aankomst: 1,0 m en 0,15 m ervoor mogen NIET stoppen; pas bij <= 2 cm stil (of raken)!
	var jc: Vector2 = lab.dock_checker.zone["center"]
	var jn: Vector2 = lab.dock_checker.zone["normal"]
	var jd: Vector2 = lab.dock_checker.zone["dir"]
	lab.phys.yaw = atan2(-jd.y, jd.x)
	lab.phys.u = 0.16
	lab.phys.v = 0.0
	lab.phys.main_hoist = 0.0
	lab.phys.jib_hoist = 0.0
	lab.practice_t = 35.0

	var p_far := jc + jn * 1.93 # ~1.00 m vrij
	lab.phys.pos = Vector3(p_far.x, lab.phys.pos.y, p_far.y)
	lab._update_target_prop(35.0, true)
	_assert(not lab.paused and not lab._result_panel.visible, "Op 1,0 m van de steiger stopt oefenmodus nog NIET")

	var p_near := jc + jn * 1.08 # ~0.15 m vrij -> start 30 cm-timer (5 s), stopt nog niet direct!
	lab.phys.pos = Vector3(p_near.x, lab.phys.pos.y, p_near.y)
	lab._update_target_prop(36.0, true)
	_assert(not lab.paused and not lab._result_panel.visible and lab._dock_near_active, "Op 0,15 m start de 5s-timer maar stopt oefenmodus nog NIET direct")

	lab._update_target_prop(41.1, true)
	_assert(lab.paused and lab._result_panel.visible, "Na 5 s binnen 30 cm zonder raken stopt oefenmodus automatisch met scorekaart")
	_assert(int(lab.last_result.get("stars", 0)) >= 4 and int(lab.last_result.get("wsa_level", 0)) >= 3, "Nette aankomst na timer scoort 4-5 sterren / WSA 3-4 (%s)" % str(lab.last_result.get("wsa_label", "")))

	# Test ook direct stoppen op <= 2 cm stil
	lab.restart_practice_attempt()
	await _wait(2)
	lab.phys.yaw = atan2(-jd.y, jd.x)
	lab.phys.u = 0.16
	lab.phys.v = 0.0
	lab.phys.main_hoist = 0.0
	lab.phys.jib_hoist = 0.0
	lab.practice_t = 37.0
	var boat_pos := jc + jn * 0.945 # ~0.015 m (1,5 cm) vrij
	lab.phys.pos = Vector3(boat_pos.x, lab.phys.pos.y, boat_pos.y)
	lab._update_target_prop(37.0, true)
	_assert(lab.paused and lab._result_panel.visible, "Op <= 2 cm stil voor de steiger stopt oefenmodus direct en verschijnt scorekaart")

	lab.stop_practice()
	await _wait(2)
	_assert(lab._intro_card.visible and lab._bar_panel.visible and not lab._result_panel.visible, "Terug naar uitleg herstelt uitlegkaart en onderbalk")

	print("=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)
