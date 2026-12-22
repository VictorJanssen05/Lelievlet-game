extends SceneTree
## Headless test voor WP-2.2 — InstructorCoach & "Nu jij!"-oefenmodus in ManoeuvreLab.
## Run: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_instructor_coach.gd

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


func _make_phys() -> BoatPhysics:
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var p := BoatPhysics.new()
	p.load_config("res://data/vlet_physics.json")
	p.init_geometry(model)
	p.u = 1.5
	p.v = 0.0
	p.board = 1.0
	p.phi = 0.0
	p.rudder = 0.0
	p.flap = 0.05
	p.jflap = 0.05
	p.stall_main = false
	p.flooded = false
	p.leeway = 0.0
	p.telemetry = {}
	return p


func _reset_tip_state(p: BoatPhysics) -> void:
	p.flooded = false
	p.hydro.water_in_boat_kg = 0.0
	p.phi = 0.0
	p.board = 1.0
	p.leeway = 0.0
	p.rudder = 0.0
	p.flap = 0.05
	p.jflap = 0.05
	p.stall_main = false
	p.telemetry = {}


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	print("=== InstructorCoach & Nu jij!-Oefenmodus (WP-2.2) ===")

	# 1. Live tips (alle 9 gevallen + prioriteit + cooldown)
	print("-- 1. Live tips & cooldown --")
	var env := EnvState.new()
	var phys := _make_phys()
	var det := ManoeuvreDetector.new()
	det.koers = ManoeuvreDetector.Koers.AAN_DE_WIND
	det.bezig_met_overstag = false
	var inp := DemoAutopilot.default_input()
	var coach := InstructorCoach.new({"id": "M06"})

	# Grootzeil klappert
	_reset_tip_state(phys)
	phys.flap = 0.5
	var tip := coach.get_live_tips(phys, env, inp, det)
	_assert(tip.get("id") == "main_flap" and tip.get("kind") == "tip", "Grootzeil klappert → main_flap tip (%s)" % str(tip))

	# VLM luff front triggert ook main_flap
	_reset_tip_state(phys)
	phys.telemetry = {"vlm_main_luff_front": 0.55}
	tip = coach.get_live_tips(phys, env, inp, det)
	_assert(tip.get("id") == "main_flap", "vlm_main_luff_front > 0.4 → main_flap tip")

	# Fok klappert (normaal) vs niet (bak)
	_reset_tip_state(phys)
	phys.jflap = 0.5
	tip = coach.get_live_tips(phys, env, {"jib_mode": "normal"}, det)
	_assert(tip.get("id") == "jib_flap", "Fok klappert (normal) → jib_flap tip")
	tip = coach.get_live_tips(phys, env, {"jib_mode": "bak"}, det)
	_assert(tip.is_empty(), "Fok bak geeft geen jib_flap tip")

	# Grootzeil overtrokken (niet in de wind)
	_reset_tip_state(phys)
	phys.stall_main = true
	det.koers = ManoeuvreDetector.Koers.HALVE_WIND
	tip = coach.get_live_tips(phys, env, inp, det)
	_assert(tip.get("id") == "stall_main", "Overtrokken grootzeil → stall_main tip")
	det.koers = ManoeuvreDetector.Koers.IN_DE_WIND
	tip = coach.get_live_tips(phys, env, inp, det)
	_assert(tip.is_empty(), "In de wind geeft geen stall_main tip")
	det.koers = ManoeuvreDetector.Koers.AAN_DE_WIND

	# Backwind door fok
	_reset_tip_state(phys)
	phys.telemetry = {"vlm_main_backwind": 0.5}
	tip = coach.get_live_tips(phys, env, inp, det)
	_assert(tip.get("id") == "backwind", "Backwind → backwind tip")

	# Goede spleetwerking
	_reset_tip_state(phys)
	phys.telemetry = {"vlm_slot_upwash_jib_deg": 2.4}
	tip = coach.get_live_tips(phys, env, inp, det)
	_assert(tip.get("id") == "slot_good" and tip.get("kind") == "good", "Spleetwerking → goede feedback tip")

	# Te veel roer (buiten overstag vs tijdens overstag)
	_reset_tip_state(phys)
	phys.rudder = 0.9
	tip = coach.get_live_tips(phys, env, inp, det)
	_assert(tip.get("id") == "rudder", "Te veel roer → rudder tip")
	det.bezig_met_overstag = true
	tip = coach.get_live_tips(phys, env, inp, det)
	_assert(tip.is_empty(), "Tijdens overstag geen rudder-waarschuwing")
	det.bezig_met_overstag = false

	# Te veel helling
	_reset_tip_state(phys)
	phys.phi = deg_to_rad(28.0)
	tip = coach.get_live_tips(phys, env, inp, det)
	_assert(tip.get("id") == "heel" and tip.get("kind") == "warn", "Helling > 24° → heel warn")

	# Water in de boot
	_reset_tip_state(phys)
	phys.hydro.water_in_boat_kg = 35.0
	phys.phi = deg_to_rad(28.0) # water heeft hogere prioriteit dan heel
	tip = coach.get_live_tips(phys, env, inp, det)
	_assert(tip.get("id") == "water" and tip.get("kind") == "warn", "Water > 25 kg → hoogste prioriteit water warn")

	# Drift met zwaard omhoog
	_reset_tip_state(phys)
	phys.board = 0.1
	phys.leeway = deg_to_rad(15.0)
	det.koers = ManoeuvreDetector.Koers.AAN_DE_WIND
	tip = coach.get_live_tips(phys, env, inp, det)
	_assert(tip.get("id") == "board_up" and tip.get("kind") == "warn", "Zwaard op + drift > 12° → board_up warn")

	# Cooldown anti-flikker + urgente warn breekt direct door
	_reset_tip_state(phys)
	phys.flap = 0.5
	coach.update(phys, env, inp, det, 0.1, [])
	_assert(coach.current_tip.contains("voorlijk"), "Eerste tip direct getoond")
	phys.flap = 0.05
	phys.stall_main = true
	coach.update(phys, env, inp, det, 0.2, [])
	_assert(coach.current_tip.contains("voorlijk"), "Cooldown voorkomt flikkeren tussen normale tips")
	phys.hydro.water_in_boat_kg = 40.0
	coach.update(phys, env, inp, det, 0.2, [])
	_assert(coach.current_tip.contains("hozen"), "Urgente warn breekt direct door cooldown")

	# 2. Pogingenteller, checklist & badge (M06 overstag)
	print("-- 2. Pogingen, checklist & badge --")
	coach.reset({"id": "M06"})
	_reset_tip_state(phys)
	_assert(coach.attempts_target == 3 and coach.attempts_done == 0 and not coach.badge_earned, "M06 default: 0/3 zonder badge")
	_assert(coach.checklist.size() == 3, "M06 heeft 3 checklist-stappen")

	# Eerst vaart maken + door de wind -> tussentijdse vinkjes
	phys.u = 1.6
	det.bezig_met_overstag = true
	coach.update(phys, env, inp, det, 0.1, [])
	_assert(bool(coach.checklist[0]["done"]) and bool(coach.checklist[1]["done"]), "Checklist vinkt vaart & door_de_wind live aan")
	det.bezig_met_overstag = false

	# Mislukte overstag telt niet mee
	var evs := coach.update(phys, env, inp, det, 0.1, [{"type": "overstag_mislukt", "min_snelheid_ms": 0.1}])
	_assert(coach.attempts_done == 0 and evs.any(func(e): return e["type"] == "attempt_fail"), "overstag_mislukt geeft attempt_fail")

	# 3 geslaagde overstags → badge behaald
	coach.update(phys, env, inp, det, 0.1, [{"type": "overstag", "min_snelheid_ms": 0.8}])
	_assert(coach.attempts_done == 1 and not coach.badge_earned, "1e overstag → 1/3")
	coach.restart_attempt()
	_assert(coach.attempts_done == 1, "restart_attempt behoudt voltooide pogingen")
	coach.update(phys, env, inp, det, 0.1, [{"type": "overstag", "min_snelheid_ms": 0.9}])
	_assert(coach.attempts_done == 2 and not coach.badge_earned, "2e overstag → 2/3")
	evs = coach.update(phys, env, inp, det, 0.1, [{"type": "overstag", "min_snelheid_ms": 1.0}])
	_assert(coach.attempts_done == 3 and coach.badge_earned, "3e overstag → 3/3 en badge behaald!")
	_assert(evs.any(func(e): return e["type"] == "badge_earned"), "badge_earned event verzonden")
	_assert(coach.get_progress_text().contains("Badge behaald"), "Progress tekst meldt 'Badge behaald'")

	# M06 met min_snelheid_kn filter
	coach.reset({"id": "M06", "oefen_criteria": {"doel_pogingen": 2, "type": "manoeuvre_event", "event": "overstag", "min_snelheid_kn": 1.5}})
	evs = coach.update(phys, env, inp, det, 0.1, [{"type": "overstag", "min_snelheid_ms": 0.4}])
	_assert(coach.attempts_done == 0 and evs.any(func(e): return e["type"] == "attempt_fail"), "Te langzame overstag geweigerd door min_snelheid_kn")
	coach.update(phys, env, inp, det, 0.1, [{"type": "overstag", "min_snelheid_ms": 1.0}])
	_assert(coach.attempts_done == 1, "Snelle overstag telt wel mee")

	# M07 gijp vs klapgijp
	coach.reset({"id": "M07"})
	evs = coach.update(phys, env, inp, det, 0.1, [{"type": "klapgijp"}])
	_assert(coach.attempts_done == 0 and evs.any(func(e): return e["type"] == "attempt_fail"), "Klapgijp telt niet als goede gijp")
	coach.update(phys, env, inp, det, 0.1, [{"type": "gijp"}])
	_assert(coach.attempts_done == 1, "Netjes gegijpt telt als poging 1")

	# 3. Overige criteria types
	print("-- 3. Overige criteria types --")
	# hold_koers
	coach.reset({"id": "M02", "oefen_criteria": {"doel_pogingen": 1, "type": "hold_koers", "koers": "halve wind", "hold_s": 2.0}})
	det.koers = ManoeuvreDetector.Koers.HALVE_WIND
	coach.update(phys, env, inp, det, 1.1, [])
	coach.update(phys, env, inp, det, 1.1, [])
	_assert(coach.badge_earned, "hold_koers haalt badge na 2 s halve wind")

	# hold_all_koersen
	coach.reset({"id": "M03", "oefen_criteria": {"doel_pogingen": 1, "type": "hold_all_koersen", "hold_s": 1.0}})
	for k in [
		ManoeuvreDetector.Koers.IN_DE_WIND,
		ManoeuvreDetector.Koers.AAN_DE_WIND,
		ManoeuvreDetector.Koers.HALVE_WIND,
		ManoeuvreDetector.Koers.RUIME_WIND,
		ManoeuvreDetector.Koers.VOOR_DE_WIND,
	]:
		det.koers = k
		coach.update(phys, env, inp, det, 1.1, [])
	_assert(coach.badge_earned, "hold_all_koersen vinkt alle 5 koersen af → badge")

	# good_trim
	_reset_tip_state(phys)
	phys.u = 1.4
	coach.reset({"id": "M05", "oefen_criteria": {"doel_pogingen": 1, "type": "good_trim", "hold_s": 2.0}})
	coach.update(phys, env, inp, det, 1.1, [])
	coach.update(phys, env, inp, det, 1.1, [])
	_assert(coach.badge_earned, "good_trim haalt badge na 2 s schone trim")

	# no_capsize_bail
	_reset_tip_state(phys)
	coach.reset({"id": "M15", "oefen_criteria": {"doel_pogingen": 1, "type": "no_capsize_bail", "hold_s": 2.0}})
	phys.hydro.water_in_boat_kg = 20.0
	coach.update(phys, env, {"bailing": true}, det, 1.1, [])
	coach.update(phys, env, {"bailing": false}, det, 1.1, [])
	_assert(coach.badge_earned, "no_capsize_bail haalt badge zonder omslaan")

	# quiz_onderdelen / bpr_quiz
	coach.reset({"id": "M16"})
	coach.record_quiz_pass()
	coach.record_quiz_pass()
	evs = coach.record_quiz_pass()
	_assert(coach.attempts_done == 3 and coach.badge_earned, "bpr_quiz record_quiz_pass() x3 → badge")

	# 4. Integratie in ManoeuvreLab scène
	print("-- 4. ManoeuvreLab start_practice / stop_practice --")
	change_scene_to_file("res://scenes/academy/manoeuvre_lab.tscn")
	await _wait(4)
	var lab: ManoeuvreLab = current_scene as ManoeuvreLab
	_assert(lab != null, "ManoeuvreLab scène geladen")
	_assert(not lab.practice_mode and not lab._coach_panel.visible, "Demo-modus start zonder Coach-box")

	lab.start_practice()
	await _wait(2)
	_assert(lab.practice_mode and lab._coach_panel.visible, "start_practice() activeert oefenmodus en toont Coach-box")
	_assert(lab.coach != null and lab.coach.attempts_done == 0, "Coach gereset bij start_practice()")
	_assert(not lab.paused, "Oefenmodus start niet op pauze")

	# Check dat autopilot in oefenmodus NIET de input overschrijft
	lab.input_state["sheet"] = 0.77
	await _wait(3)
	_assert(absf(float(lab.input_state["sheet"]) - 0.77) < 0.01, "DemoAutopilot overschrijft speler-schoot niet in oefenmodus")

	# Toets-toggles in oefenmodus: F (fok), Z (zwaard), L (hozen)
	var key_f := InputEventKey.new()
	key_f.keycode = KEY_F
	key_f.pressed = true
	var kant_voor := str(lab.input_state["jib_mode"])
	lab._unhandled_input(key_f)
	var kant_na := str(lab.input_state["jib_mode"])
	_assert(kant_na != kant_voor and kant_voor in ["sb", "bb"] and kant_na in ["sb", "bb"], "F pakt de andere fokkenschoot in oefenmodus")

	var key_z := InputEventKey.new()
	key_z.keycode = KEY_Z
	key_z.pressed = true
	lab._unhandled_input(key_z)
	_assert(float(lab.input_state["board"]) == 0.0, "Z zet midzwaard omhoog in oefenmodus")

	var key_l := InputEventKey.new()
	key_l.keycode = KEY_L
	key_l.pressed = true
	lab._unhandled_input(key_l)
	_assert(bool(lab.input_state["bailing"]), "L zet hozen aan in oefenmodus")

	# R herstart poging binnen oefenmodus zonder de oefenmodus te verlaten
	lab.coach.attempts_done = 1
	var key_r := InputEventKey.new()
	key_r.keycode = KEY_R
	key_r.pressed = true
	lab._unhandled_input(key_r)
	_assert(lab.practice_mode and lab.coach.attempts_done == 1 and lab.practice_t == 0.0, "R herstart alleen de huidige poging")

	# Terug naar demo-modus
	lab.stop_practice()
	await _wait(2)
	_assert(not lab.practice_mode and not lab._coach_panel.visible, "stop_practice() verlaat oefenmodus en verbergt Coach-box")
	_assert(lab.current_step == 0 and lab.demo_t < 1.0, "stop_practice() herstelt demo-modus netjes")

	var dt_s := (Time.get_ticks_msec() - t0) / 1000.0
	print("=== DONE: %d failure(s) (%.1f s) ===" % [_failures, dt_s])
	quit(1 if _failures > 0 else 0)
