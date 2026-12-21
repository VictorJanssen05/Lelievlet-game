extends SceneTree
## Headless test voor WP-2.1 — Manoeuvre-Lab Raamwerk (DemoAutopilot + ManoeuvreLab scène).
## Run: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_manoeuvre_lab.gd

const DT := 1.0 / 60.0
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
	var t0 := Time.get_ticks_msec()
	print("=== Manoeuvre-Lab Raamwerk (WP-2.1) ===")

	# 1. DemoAutopilot op de echte 6-DOF physics (M06 Overstag gaan)
	print("-- 1. DemoAutopilot M06 op 6-DOF physics --")
	var ap := DemoAutopilot.new(DemoAutopilot.load_manoeuvre("M06"))
	_assert(ap.step_count() == 4, "M06 heeft 4 uitlegstappen (%d)" % ap.step_count())
	_assert(DemoAutopilot.has_manoeuvre("M06"), "has_manoeuvre('M06') is true")

	var env := EnvState.new()
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	var det := ManoeuvreDetector.new()

	ap.apply_start_setup(phys, env, null)
	det.update_from_physics(phys, env, DT)
	_assert(det.wind_van_stuurboord, "M06 start met wind van stuurboord (TWA %+.0f°)" % det.twa_deg)

	var snap_start := DemoAutopilot.capture_snapshot(phys, env, 0.0)
	var events: Array = []
	var nan_found := false
	var demo_t := 0.0
	var total := ap.total_duration()
	var steps_seen := {}
	while demo_t < total:
		steps_seen[ap.current_step_index(demo_t)] = true
		var inp := ap.compute_input(phys, env, demo_t, DT)
		phys.step(inp, env, null, DT)
		env.sim_time += DT
		demo_t += DT
		det.update_from_physics(phys, env, DT, inp)
		events.append_array(det.pop_events())
		if is_nan(phys.pos.x) or is_nan(phys.yaw) or phys.pos.y < -2.0:
			nan_found = true
			break

	var ev_types: Array = events.map(func(e): return str(e["type"]))
	print("    M06 events: %s  (eind-TWA: %+.0f°, snelheid: %.2f m/s)" % [ev_types, det.twa_deg, det.snelheid_ms])
	_assert(not nan_found, "M06 demo loopt 29 s zonder NaN of zinken")
	_assert(steps_seen.size() == 4, "Alle 4 tijdlijn-stappen doorlopen (%d/4)" % steps_seen.size())
	_assert(not det.wind_van_stuurboord, "Na overstag waait de wind van bakboord (TWA %+.0f°)" % det.twa_deg)
	_assert(ev_types.count("overstag") == 1, "ManoeuvreDetector herkent 1x overstag (kreeg %d)" % ev_types.count("overstag"))
	_assert(ev_types.count("gijp") + ev_types.count("klapgijp") == 0, "Geen valse gijp/klapgijp tijdens overstag")

	# Snapshot restore + experiment override
	var restored_t := DemoAutopilot.restore_snapshot(phys, env, snap_start)
	_assert(absf(restored_t) < 0.001 and phys.pos.distance_to(snap_start["pos"]) < 0.001, "Snapshot restore herstelt positie en demo_t")
	ap.set_experiment("zwaard_omhoog")
	var exp_inp := ap.compute_input(phys, env, 1.0, DT)
	_assert(float(exp_inp["board"]) == 0.0, "Experiment 'zwaard_omhoog' zet midzwaard op 0.0")
	ap.clear_experiment()

	# 2. ManoeuvreLab scène: pauze, slow-motion, stap vooruit/terug, vrije camera op pauze
	print("-- 2. ManoeuvreLab scène (pauze, slow-motion, stappen, camera) --")
	change_scene_to_file("res://scenes/academy/manoeuvre_lab.tscn")
	await _wait(4)
	var lab: ManoeuvreLab = current_scene as ManoeuvreLab
	_assert(lab != null, "scenes/academy/manoeuvre_lab.tscn laadt als ManoeuvreLab")
	_assert(lab.current_step == 0 and not lab.paused, "Start bij stap 0 en speelt af")

	# Pauze via Spatie
	var sp := InputEventKey.new()
	sp.keycode = KEY_SPACE
	sp.pressed = true
	lab._unhandled_input(sp)
	_assert(lab.paused, "Spatie zet de demo op pauze")
	var t_paused := lab.demo_t
	await _wait(5)
	_assert(absf(lab.demo_t - t_paused) < 0.0001, "Op pauze loopt demo_t niet verder")

	# Vrije camera draaien terwijl demo op pauze staat
	lab.set_camera_mode(2)
	var yaw_before := lab.cam_yaw
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(40.0, -15.0)
	lab._dragging = true
	lab._unhandled_input(drag)
	lab._dragging = false
	_assert(absf(lab.cam_yaw - yaw_before) > 0.1, "Vrije 3D-camera draait ook terwijl de demo op pauze staat")

	# Slow-motion standen
	lab.set_speed(0.25)
	_assert(absf(lab.time_scale - 0.25) < 0.001, "Slow-motion 0.25x actief")
	lab.set_speed(0.5)
	_assert(absf(lab.time_scale - 0.5) < 0.001, "Slow-motion 0.5x actief")
	lab.set_speed(1.0)
	_assert(absf(lab.time_scale - 1.0) < 0.001, "Normale snelheid 1.0x actief")
	lab.set_speed(1.5)
	_assert(absf(lab.time_scale - 1.5) < 0.001, "Versneld 1.5x actief")
	lab.set_speed(2.0)
	_assert(absf(lab.time_scale - 2.0) < 0.001, "Versneld 2.0x actief")
	lab.set_speed(1.0)

	# Stap vooruit / stap terug / herstart
	lab.next_step()
	_assert(lab.current_step == 1 and lab.demo_t >= 5.9, "Stap vooruit springt naar stap 2 (t=%.1f s)" % lab.demo_t)
	lab.next_step()
	_assert(lab.current_step == 2 and lab.demo_t >= 9.9, "Nogmaals stap vooruit springt naar stap 3 (t=%.1f s)" % lab.demo_t)
	lab.prev_step()
	_assert(lab.current_step == 1 and lab.demo_t < 7.0, "Stap terug springt terug naar stap 2 (t=%.1f s)" % lab.demo_t)
	lab.restart_demo()
	_assert(lab.current_step == 0 and lab.demo_t == 0.0, "Herstart zet tijdlijn en stap terug op 0")

	# Tactiekbord en Stuurman camera's
	lab.set_camera_mode(0)
	await _wait(2)
	_assert(lab.camera.position.y > lab.phys.pos.y + 10.0, "Tactiekbord-camera hangt recht boven de boot (y=%.1f)" % lab.camera.position.y)
	lab.set_camera_mode(1)
	await _wait(2)
	_assert(lab.camera.position.distance_to(lab.phys.pos) < 5.0, "Stuurman-camera zit aan boord")

	# 3. Alle 21 manoeuvre-JSON's (WP-2.3, WP-2.4 & CWO/WSA 2 uitbreiding M17..M21) bereikbaar en geldig
	print("-- 3. Alle 21 manoeuvre-JSON's (M01..M21) --")
	var all_ids := DemoAutopilot.list_manoeuvre_ids()
	_assert(all_ids.size() == 21, "21 manoeuvre-definities gevonden (%d/21)" % all_ids.size())
	var bad_json: Array[String] = []
	for mid in all_ids:
		var def := DemoAutopilot.load_manoeuvre(mid)
		var st := def.get("stappen", []) as Array
		if def.is_empty() or str(def.get("id", "")) != mid or st.size() != 4 or not def.has("oefen_criteria"):
			bad_json.append(mid)
	_assert(bad_json.is_empty(), "Alle 21 JSON's hebben id, 4 stappen en oefen_criteria (fout: %s)" % [bad_json])

	# 4. Steigers (M11 hogerwal, M12 lagerwal, M17 opschieter) en dummy drenkeling (M14 MOB)
	print("-- 4. Steigers & MOB dummy in ManoeuvreLab --")
	lab.load_manoeuvre_by_id("M11")
	await _wait(2)
	_assert(lab.dock_checker != null and lab.dock_checker.kind == "dock", "M11 (Sliplanding) bouwt steiger + aanlegvak")
	_assert(lab.dock_checker.zone["normal"].dot(lab.env.wind_vec()) > 0.5, "M11 steiger staat aan de windzijde (echte hogerwal)")
	lab.start_practice()
	await _wait(2)
	_assert(lab.phys.obstacles.size() == 1, "M11 'Nu jij!' zet botsbare steiger actief in BoatPhysics")
	lab.stop_practice()

	lab.load_manoeuvre_by_id("M12")
	await _wait(2)
	_assert(lab.dock_checker != null and lab.dock_checker.kind == "dock", "M12 (Lagerwal) bouwt steiger + aanlegvak")
	_assert(lab.dock_checker.zone["normal"].dot(lab.env.wind_vec()) < -0.5, "M12 steiger staat aan de lijzijde (echte lagerwal)")
	_assert(not lab.target_props._beam.visible and not lab.target_props._tag.visible and not (lab.target_props._zones[0]["node"] as Node3D).visible, "Uitleg verbergt lichtkolom, zwevende tekst en aanlegvlak")
	lab.start_practice()
	await _wait(2)
	_assert(lab.phys.obstacles.size() == 1, "M12 'Nu jij!' zet botsbare steiger actief in BoatPhysics")
	_assert(lab.target_props._beam.visible and lab.target_props._tag.visible and (lab.target_props._zones[0]["node"] as Node3D).visible, "Oefenmodus toont lichtkolom, tekst en aanlegvlak")
	lab.stop_practice()

	lab.load_manoeuvre_by_id("M17")
	await _wait(2)
	_assert(lab.dock_checker != null and lab.dock_checker.kind == "dock", "M17 (Opschieter) bouwt steiger + aanlegvak")
	lab.start_practice()
	await _wait(2)
	_assert(lab.phys.obstacles.size() == 1, "M17 'Nu jij!' zet botsbare steiger actief in BoatPhysics")
	lab.stop_practice()

	lab.load_manoeuvre_by_id("M14")
	await _wait(2)
	_assert(lab.dock_checker != null and lab.dock_checker.kind == "mob", "M14 (MOB) plaatst dummy drenkeling op het water")
	lab.start_practice()
	await _wait(2)
	_assert(lab.phys.obstacles.size() == 0, "M14 heeft geen steiger-obstakel")
	# Simuleer dat de speler stil naast de drenkeling ligt -> coach telt poging!
	var mob_pos: Vector2 = lab.dock_checker.zone["center"]
	lab.phys.pos = Vector3(mob_pos.x, lab.phys.pos.y, mob_pos.y)
	lab.phys.u = 0.0; lab.phys.v = 0.0
	lab.practice_t = 1.0
	lab._update_target_prop(1.0, true)
	lab.practice_t = 1.5
	lab._update_target_prop(1.5, true)
	_assert(lab.dock_checker.is_done() and lab.coach.attempts_done == 1, "Stil naast de MOB-pop liggen telt als geslaagde poging (1/3)")
	lab.stop_practice()

	var dt_s := (Time.get_ticks_msec() - t0) / 1000.0
	print("=== DONE: %d failure(s) (%.1f s) ===" % [_failures, dt_s])
	quit(1 if _failures > 0 else 0)
