extends SceneTree
## Zet in de parkoers-editor van Godot dezelfde punten neer als test_bouwen.cpp; de uitkomst hoort in zeilkern/spel/test_bouwen_godot.inc.
## godot --headless --path . --script res://unreal/gereedschap/meet_ontwerp.gd | grep '^"'


func _initialize() -> void:
	var a := Vector2(-511.6, 16.6)
	var op := func(graden: float, ver: float) -> Vector2: return a + CourseLoader.compass_to_dir(deg_to_rad(graden)) * ver
	var o := CourseDraft.new(a)
	o.add_point("gate", op.call(118.0, 150.0))
	o.add_point("finish", op.call(125.0, 390.0))
	o.add_point("start", op.call(125.0, 35.0))
	o.add_point("mark", op.call(128.0, 270.0))
	o.add_point("start", op.call(125.0, 40.0))
	o.add_point("finish", op.call(126.0, 395.0))
	o.add_point("gate", op.call(100.0, 60.0), 0)
	_schrijf(o, a)
	o.rotate_point(2, 30.0)
	o.rotate_point(4, -45.0)
	o.toggle_rounding(3)
	o.set_width(1, 218.0)
	_schrijf(o, a)
	o.clear_heading(2)
	o.remove_point(1)
	_schrijf(o, a)
	quit()


func _schrijf(o: CourseDraft, a: Vector2) -> void:
	var c := o.to_course()
	var s := o.estimate_stars()
	var regel := ""
	for g: Dictionary in c["gates"]:
		regel += "%.1f,%.1f,%.1f " % [g["center"].x - a.x, g["center"].y - a.y, rad_to_deg(CourseLoader.dir_to_compass(g["dir"]))]
	print("\"%s| %.0f %.0f %.0f | %.1f\\n\"" % [regel, s["3"], s["2"], s["1"], CourseLoader.route_length(c)])
