extends SceneTree
## Parkoers-editor (admin-modus): CourseDraft-logica + de editor in de echte spelscène.
## Draaien: godot --headless --path . --script res://tests/test_course_editor.gd

var _failures: int = 0
var _count: int = 0


func _assert(cond: bool, msg: String) -> void:
	_count += 1
	if cond:
		print("  [PASS] ", msg)
	else:
		print("  [FAIL] ", msg)
		_failures += 1


func _wait(frames: int) -> void:
	for i in range(frames):
		await process_frame


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	print("=== Parkoers-editor (admin) ===")
	var lake := LakeData.new()
	lake.load_from_file("res://data/plas.json")
	var a := Vector2(float(lake.start_point["x"]), float(lake.start_point["z"]))
	var at := func(brg: float, dist: float) -> Vector2: return a + CourseLoader.compass_to_dir(deg_to_rad(brg)) * dist

	# ---- 1. CourseDraft ----
	print("\n1. CourseDraft:")
	var d := CourseDraft.new(a)
	d.id = "TEST-ED"
	d.name = "Editor-test"
	d.start_heading_deg = 125.0
	d.add_point("gate", at.call(118.0, 150.0))
	d.add_point("finish", at.call(125.0, 390.0))
	d.add_point("start", at.call(125.0, 35.0))
	var mi := d.add_point("mark", at.call(128.0, 270.0))
	_assert(d.points.size() == 4 and d.points[0]["type"] == "start" and d.points[3]["type"] == "finish" and mi == 2,
		"Startlijn komt vooraan, finish achteraan, nieuwe boei vóór de finish")
	d.add_point("start", at.call(125.0, 40.0))
	_assert(d.points.size() == 4 and d.points[0]["pos"].distance_to(at.call(125.0, 40.0)) < 0.01, "Tweede startlijn verplaatst de bestaande")
	var c := d.to_course(lake)
	_assert(bool(c["valid"]) and (c["warnings"] as Array).is_empty(), "Concept is een geldig parkoers %s" % str(c["errors"]))
	var st := d.estimate_stars()
	_assert(float(st["3"]) > 150.0 and float(st["3"]) < 300.0 and float(st["3"]) < float(st["2"]) and float(st["2"]) < float(st["1"]),
		"Automatische sterrentijden oplopend: %s" % str(st))
	_assert(d.pick(at.call(118.0, 150.0) + Vector2(3, 0)) == 1, "Aanklikken vlak naast een poortje selecteert het")
	_assert(d.pick(at.call(10.0, 300.0)) == -1, "Klik ver weg selecteert niets")
	var auto_dir: Vector2 = c["gates"][1]["dir"]
	d.rotate_point(1, 30.0)
	var c2 := d.to_course(lake)
	var turned := rad_to_deg(CourseLoader.dir_to_compass(c2["gates"][1]["dir"])) - rad_to_deg(CourseLoader.dir_to_compass(auto_dir))
	_assert(absf(wrapf(turned, -180.0, 180.0) - 30.0) < 1.0, "Poortje 30° draaien (%.1f°)" % turned)
	d.clear_heading(1)
	_assert(d.to_course(lake)["gates"][1]["dir"].distance_to(auto_dir) < 1e-4, "Auto-richting terug")
	d.toggle_rounding(2)
	_assert(d.to_course(lake)["gates"][2]["rounding"] == "starboard", "Rondingsboei andersom: stuurboord")
	d.set_width(1, 200.0)
	_assert(is_equal_approx(float(d.points[1]["width"]), 60.0), "Breedte begrensd tot 60 m")
	d.set_width(1, 18.0)
	d.move_point(1, at.call(115.0, 160.0))
	_assert(d.to_course(lake)["gates"][1]["center"].distance_to(at.call(115.0, 160.0)) < 0.1, "Poortje verslepen")
	d.add_point("gate", at.call(270.0, 300.0))
	_assert(not bool(d.to_course(lake)["valid"]), "Poortje op het land → ongeldig (%s)" % str(d.to_course(lake)["errors"]))
	d.remove_point(d.points.size() - 2)
	_assert(bool(d.to_course(lake)["valid"]), "Verwijderd → weer geldig")

	# ---- 2. Opslaan, laden en opnieuw bewerken ----
	print("\n2. Opslaan & opnieuw bewerken:")
	var dir := "user://test_editor_courses"
	var path := d.save(dir)
	_assert(path.ends_with("test_ed.json") and FileAccess.file_exists(path), "Opgeslagen als %s" % path)
	var loaded := CourseLoader.load_file(path, lake)
	_assert(bool(loaded["valid"]) and loaded["id"] == "TEST-ED" and (loaded["gates"] as Array).size() == 4, "Opgeslagen bestand laadt als geldig parkoers")
	var same := true
	for i in range(4):
		same = same and (loaded["gates"][i]["center"] as Vector2).distance_to(c2["gates"][i]["center"] if i != 1 else at.call(115.0, 160.0)) < 0.2
	_assert(same, "Posities blijven gelijk (± 0,2 m)")
	var all := CourseLoader.load_all(lake, CourseLoader.COURSE_DIR, dir)
	var found := all.filter(func(x: Dictionary) -> bool: return x["id"] == "TEST-ED")
	_assert(found.size() == 1 and bool(found[0]["user_made"]), "Keuzelijst bevat het eigen parkoers (✎)")
	var d2 := CourseDraft.new()
	d2.load_course(loaded)
	var re := d2.to_course(lake)
	var same2 := bool(re["valid"])
	for i in range(4):
		same2 = same2 and (re["gates"][i]["center"] as Vector2).distance_to(loaded["gates"][i]["center"]) < 0.2 and (re["gates"][i]["dir"] as Vector2).dot(loaded["gates"][i]["dir"]) > 0.999
	_assert(same2 and d2.points[2]["rounding"] == "starboard" and not d2.auto_stars, "Bestaand parkoers terug in de editor: zelfde punten, richting en ronding")
	var t01 := CourseLoader.load_file("res://data/courses/t0_01_drie_poortjes.json", lake)
	var d3 := CourseDraft.new()
	d3.load_course(t01)
	var re3 := d3.to_course(lake)
	var ok3 := bool(re3["valid"]) and (re3["gates"] as Array).size() == 4
	for i in range(4):
		ok3 = ok3 and (re3["gates"][i]["center"] as Vector2).distance_to(t01["gates"][i]["center"]) < 0.2
	_assert(ok3 and d3.points[1].get("label", "") == "" and is_equal_approx(float(re3["stars"]["3"]), 225.0), "T0-01 bewerken: zelfde parkoers terug")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))

	# ---- 3. Editor in de spelscène ----
	print("\n3. Editor in het spel:")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(3)
	var ed: CourseEditor = main.course_mode.editor
	var f8 := InputEventKey.new()
	f8.keycode = KEY_F4
	f8.pressed = true
	main.course_mode._unhandled_input(f8)
	ed._unhandled_input(f8)   # toets Parkoers maken
	await _wait(2)
	_assert(ed.active and ed.ui.visible and ed.map.is_visible_in_tree() and not main.hud.visible, "Toets 'Parkoers maken' opent de editor met kaart (spel-HUD weg)")
	_assert(ed.draft.id.begins_with("EIGEN-") and ed.tool == "start", "Nieuw concept met vrije code %s, begint met de startlijn" % ed.draft.id)
	ed._on_left_click(at.call(125.0, 35.0))
	_assert(ed.tool == "gate", "Na de startlijn gaat het gereedschap naar Poortje")
	ed._on_left_click(at.call(118.0, 150.0))
	ed._on_left_click(at.call(130.0, 270.0))
	ed.tool = "finish"
	ed._on_left_click(at.call(125.0, 390.0))
	ed._dragging = -1
	_assert(ed.draft.points.size() == 4 and bool(ed.course["valid"]), "4 klikken op het water = geldig parkoers")
	await _wait(2)
	ed._focus_camera()
	var mp: Vector2 = ed.map.world_to_px(a)
	_assert(Rect2(Vector2.ZERO, ed.map.size).has_point(mp) and ed.map.px_to_world(mp).distance_to(a) < 0.01, "Kaart %s: startpunt in beeld op %s, pixel ↔ wereld klopt" % [str(ed.map.size), str(mp)])
	ed.tool = "select"
	ed._on_left_click(at.call(118.0, 150.0) + Vector2(1, 1))
	_assert(ed.selected == 1, "Selecteren door op een poortje te klikken")
	ed._dragging = -1
	ed._on_action("delete")
	_assert(ed.draft.points.size() == 3 and ed.draft.points[1]["type"] == "gate", "Verwijderen met Del")
	ed._on_action("test")
	await _wait(3)
	_assert(not ed.active and main.course_mode.is_active() and main.course_mode.current["id"] == ed.draft.id, "Testvaren start het parkoers")
	var bp := Vector2(main.phys.pos.x, main.phys.pos.z)
	_assert(bp.distance_to(ed.draft.start_pos) < 1.0, "Boot staat op de startplek van het parkoers")
	ed._unhandled_input(f8)
	await _wait(2)
	_assert(ed.active and not main.course_mode.is_active() and ed.draft.points.size() == 3, "F4 terug naar de editor met hetzelfde concept")
	ed._on_action("close")
	_assert(not ed.active and main.hud.visible, "Sluiten: spel-HUD terug")
	main.queue_free()
	await _wait(2)

	print("\n=== DONE: %d failure(s) out of %d assertions ===" % [_failures, _count])
	quit(1 if _failures > 0 else 0)
