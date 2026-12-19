class_name CourseHud
extends CanvasLayer
## WP-3.1 — Klein parkoerspaneel bovenin het midden: naam, klok, volgend doel + afstand, strafseconden
## en korte meldingen ("Poortje 1 gehaald!", "Boei geraakt! +5 s").

var _panel: PanelContainer
var _lbl_name: Label
var _lbl_time: Label
var _lbl_next: Label
var _lbl_pen: Label
var _lbl_msg: Label
var _msg_t: float = 0.0


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.offset_top = 12
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)

	_panel = CourseUiStyle.glass_panel()
	_panel.custom_minimum_size = Vector2(250, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	_panel.add_child(vb)
	_lbl_name = CourseUiStyle.label("", 12, CourseUiStyle.TEXT_DIM)
	_lbl_time = CourseUiStyle.label("0:00,0", 28, Color.WHITE)
	_lbl_next = CourseUiStyle.label("", 14)
	_lbl_pen = CourseUiStyle.label("", 12, Color.html("#ffb3a8"))
	for l in [_lbl_name, _lbl_time, _lbl_next, _lbl_pen]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(l)

	var msg_row := HBoxContainer.new()
	msg_row.set_anchors_preset(Control.PRESET_CENTER_TOP)
	msg_row.offset_top = 150
	msg_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	msg_row.alignment = BoxContainer.ALIGNMENT_CENTER
	msg_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(msg_row)
	_lbl_msg = CourseUiStyle.label("", 18, Color.WHITE)
	_lbl_msg.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_lbl_msg.add_theme_constant_override("outline_size", 6)
	_lbl_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_row.add_child(_lbl_msg)
	visible = false


func show_course(course: Dictionary) -> void:
	_lbl_name.text = "%s · %s" % [course["id"], course["name"]]
	visible = true


func refresh(runner: CourseRunner, boat_xz: Vector2) -> void:
	if runner == null:
		return
	_lbl_time.text = Scoring.format_time(runner.elapsed())
	var g := runner.next_gate()
	var prog := runner.progress()
	if runner.state == CourseRunner.State.READY:
		_lbl_next.text = "Vaar over de startlijn (%d m) · Esc = stoppen" % int(boat_xz.distance_to(g["center"]))
	elif g.is_empty():
		_lbl_next.text = "Klaar!"
	else:
		var extra := ""
		if g["type"] == "mark":
			extra = " · boei aan %s" % ("bakboord (links)" if g["rounding"] == "port" else "stuurboord (rechts)")
		var chk := runner.current_checker()
		if chk != null:
			# WP-3.3: live snelheid in de kleur van het aanlegvak (groen/geel/rood) en de stilligtimer.
			extra = " · %s m/s" % ("%.1f" % chk.speed).replace(".", ",")
			if chk.kind == "dock" and chk.inside and chk.hold_t > 0.0:
				extra += " · stil %d/%d s" % [int(chk.hold_t), int(float(g["hold_s"]))]
			_lbl_next.add_theme_color_override("font_color", DockChecker.level_color(chk.level()))
		else:
			_lbl_next.add_theme_color_override("font_color", CourseUiStyle.TEXT)
		_lbl_next.text = "%s  %d/%d · %d m%s" % [g["label"], prog.x + 1, prog.y, int(boat_xz.distance_to(g["center"])), extra]
	if runner.penalty_s > 0.0:
		_lbl_pen.text = "Straf +%d s · netto %s" % [int(runner.penalty_s), Scoring.format_time(runner.net_time())]
	else:
		_lbl_pen.text = ""


func flash(text: String, col: Color = Color.WHITE, secs: float = 3.0) -> void:
	_lbl_msg.text = text
	_lbl_msg.add_theme_color_override("font_color", col)
	_lbl_msg.modulate.a = 1.0
	_msg_t = secs


func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		_lbl_msg.modulate.a = clampf(_msg_t / 0.6, 0.0, 1.0)
