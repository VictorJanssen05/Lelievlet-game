extends SceneTree
## Headless test voor de interactieve 3D Bootonderdelen-module (WSA 1-4).
## Run: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_boat_parts_lab.gd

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
	print("=== 3D Bootonderdelen-Lab (WSA 1-4) ===")
	change_scene_to_file("res://scenes/academy/boat_parts_lab.tscn")
	await _wait(4)

	var lab: BoatPartsLab = current_scene as BoatPartsLab
	_assert(lab != null, "scenes/academy/boat_parts_lab.tscn laadt als BoatPartsLab")
	_assert(lab.boat["parts"]["main"]["node"].get_parent() == lab.boat_grp, "Grootzeil hangt direct aan boat_grp (fsi=true, niet dubbel omhoog op giek)")
	_assert(lab.boat["parts"]["jib"]["node"].get_parent() == lab.boat_grp, "Fok hangt direct aan boat_grp (fsi=true)")
	_assert(lab.hull_in != null and lab.hull_in.width_tex != null, "HullInterior watermasker is actief (geen water in de kuip)")
	_assert(bool(lab.water_sys.mat_inner.get_shader_parameter("u_hull_on")), "Water-shader u_hull_on staat aan")
	_assert(lab.levels.size() == 4, "4 WSA-niveaus geladen (%d)" % lab.levels.size())
	_assert(lab.all_parts.size() >= 36, "minstens 36 bootonderdelen geladen (%d)" % lab.all_parts.size())

	# Niveau-filters WSA 1..4 en Alle (0)
	for lvl in [1, 2, 3, 4]:
		lab.set_level_filter(lvl)
		_assert(lab.filtered_parts.size() > 0, "WSA %d bevat onderdelen (%d)" % [lvl, lab.filtered_parts.size()])
		var all_match := true
		for p in lab.filtered_parts:
			if int(p.get("wsa", 0)) != lvl:
				all_match = false
		_assert(all_match, "WSA %d filtert uitsluitend niveau %d" % [lvl, lvl])
	lab.set_level_filter(0)
	_assert(lab.filtered_parts.size() == lab.all_parts.size(), "Filter 'Alle' toont alle %d onderdelen" % lab.all_parts.size())

	# Ontdekken-modus
	lab.set_level_filter(1)
	lab.set_mode("ontdekken")
	lab.select_part("helmstok", true)
	_assert(lab.selected_id == "helmstok", "Ontdekken selecteert 'helmstok'")
	_assert(lab._highlight_ring.visible, "3D highlight-bol is zichtbaar bij geselecteerd onderdeel")
	lab.set_camera_preset("roer")
	_assert(lab._lerping_cam, "Camera-preset 'roer' start soepele overgang")
	# Klikken op een nummerpinnetje op de boot mag de camera niet verplaatsen
	lab._lerping_cam = false
	var pin_btn: Button = lab._pin_buttons["giek"]
	pin_btn.pressed.emit()
	_assert(lab.selected_id == "giek" and not lab._lerping_cam, "Klikken op getal-pinnetje selecteert 'giek' zonder camera te bewegen")

	# Quiz-modus op WSA 4 (kleine set van 4 vragen)
	lab.set_level_filter(4)
	lab.set_mode("quiz")
	_assert(lab.mode == "quiz" and not lab.quiz_current.is_empty(), "Quiz start met een vraag uit WSA 4")
	var first_target := str(lab.quiz_current["id"])
	var ok_first := lab.answer_quiz(first_target)
	_assert(ok_first and lab.quiz_correct == 1 and lab.quiz_streak == 1, "Goed antwoord verhoogt score & reeks")
	var wrong_id := "casco" if str(lab.quiz_current["id"]) != "casco" else "boeg"
	var ok_wrong := lab.answer_quiz(wrong_id)
	_assert(not ok_wrong and lab.quiz_streak == 0 and lab.quiz_wrong_ids.size() == 1, "Fout antwoord reset reeks en logt oefenpunt")
	# Maak quiz af
	var safety := 0
	while not lab.quiz_finished and safety < 20:
		lab.answer_quiz(str(lab.quiz_current["id"]))
		safety += 1
	_assert(lab.quiz_finished, "Quiz wordt netjes afgerond na alle vragen van WSA 4")

	print("=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)
