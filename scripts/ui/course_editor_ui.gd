class_name CourseEditorUi
extends CanvasLayer
## Parkoers-editor (admin-modus) — paneel links: gereedschap, geselecteerd punt, naam/wind/sterren, controle en opslaan.
## Doet zelf niets met het parkoers: alle knoppen gaan als signaal naar CourseEditor.

signal tool_changed(tool: String)
signal action(name: String)
signal field_changed(key: String, value: Variant)

const TOOLS := [
	["select", "Selecteren / slepen"],
	["start", "Startlijn"],
	["gate", "Poortje"],
	["mark", "Rondingsboei"],
	["finish", "Finish"],
	["boat", "Startplek boot"],
]

var _tool_buttons: Dictionary = {}
var _sel_label: Label
var _sel_row: HBoxContainer
var _mark_row: HBoxContainer
var _boat_row: HBoxContainer
var _id: LineEdit
var _name: LineEdit
var _desc: LineEdit
var _wind: SpinBox
var _bft: SpinBox
var _auto: CheckBox
var _s3: SpinBox
var _s2: SpinBox
var _s1: SpinBox
var _status: Label
var _msg: Label
var _syncing: bool = false


func _ready() -> void:
	layer = 15
	var panel := CourseUiStyle.glass_panel()
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 12
	panel.offset_top = 12
	panel.offset_bottom = -12
	panel.custom_minimum_size = Vector2(330, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	panel.add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(320, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	scroll.add_child(vb)

	vb.add_child(CourseUiStyle.label("Parkoers-editor (admin)", 18, Color.WHITE))
	var hint := CourseUiStyle.label("Klik op het water om te plaatsen · sleep een boei om te verplaatsen · rechtermuis = kaart schuiven · wiel = zoomen · Del = verwijderen", 11, CourseUiStyle.TEXT_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	vb.add_child(hint)

	var grid := GridContainer.new()
	grid.columns = 2
	vb.add_child(grid)
	for t in TOOLS:
		var b := CourseUiStyle.button(t[1], 12)
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): set_tool(t[0]); tool_changed.emit(t[0]))
		grid.add_child(b)
		_tool_buttons[t[0]] = b

	vb.add_child(HSeparator.new())
	_sel_label = CourseUiStyle.label("Niets geselecteerd", 13, CourseUiStyle.GOLD)
	_sel_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	vb.add_child(_sel_label)
	_sel_row = _row(vb, [["Smaller", "narrow"], ["Breder", "widen"], ["⟲ 15°", "rot_l"], ["⟳ 15°", "rot_r"], ["Auto", "auto_dir"]])
	_mark_row = _row(vb, [["Andersom ronden", "flip_round"]])
	_boat_row = _row(vb, [["Boot ⟲ 15°", "boat_l"], ["Boot ⟳ 15°", "boat_r"]])
	_row(vb, [["Verwijder punt", "delete"], ["Wis alles", "clear"]])

	vb.add_child(HSeparator.new())
	_id = _line(vb, "Code (bv. EIGEN-01)", "id")
	_name = _line(vb, "Naam", "name")
	_desc = _line(vb, "Uitleg voor de speler", "description")
	var wrow := HBoxContainer.new()
	vb.add_child(wrow)
	wrow.add_child(CourseUiStyle.label("Wind uit °", 12))
	_wind = _spin(wrow, 0, 345, 15, "wind_from_deg")
	wrow.add_child(CourseUiStyle.label("Bft", 12))
	_bft = _spin(wrow, 1, 6, 1, "bft")
	_auto = CheckBox.new()
	_auto.text = "Sterrentijden automatisch"
	_auto.focus_mode = Control.FOCUS_NONE
	_auto.toggled.connect(func(on: bool):
		if not _syncing:
			field_changed.emit("auto_stars", on)
	)
	vb.add_child(_auto)
	var srow := HBoxContainer.new()
	vb.add_child(srow)
	srow.add_child(CourseUiStyle.label("★★★", 12, CourseUiStyle.GOLD))
	_s3 = _spin(srow, 10, 3600, 5, "star3")
	srow.add_child(CourseUiStyle.label("★★", 12, CourseUiStyle.GOLD))
	_s2 = _spin(srow, 10, 3600, 5, "star2")
	srow.add_child(CourseUiStyle.label("★", 12, CourseUiStyle.GOLD))
	_s1 = _spin(srow, 10, 3600, 5, "star1")

	# Vast onderin (niet mee-scrollen): controle, melding en de hoofdknoppen.
	outer.add_child(HSeparator.new())
	_status = CourseUiStyle.label("", 12)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	_status.custom_minimum_size = Vector2(320, 0)
	outer.add_child(_status)
	_msg = CourseUiStyle.label("", 12, Color.html("#7dffb0"))
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD
	_msg.custom_minimum_size = Vector2(320, 0)
	outer.add_child(_msg)
	var go := CourseUiStyle.button("Testvaren", 15, true)
	go.pressed.connect(func(): action.emit("test"))
	outer.add_child(go)
	_row(outer, [["Opslaan", "save"], ["Nieuw", "new"], ["Sluiten (Esc)", "close"]])
	visible = false


func set_tool(tool: String) -> void:
	for k in _tool_buttons:
		(_tool_buttons[k] as Button).button_pressed = k == tool


func show_message(text: String, ok: bool = true) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", Color.html("#7dffb0") if ok else Color.html("#ff8a7a"))


## Zet alle velden en de status gelijk aan het concept.
func sync(draft: CourseDraft, course: Dictionary, selected: int) -> void:
	_syncing = true
	if not _id.has_focus():
		_id.text = draft.id
	if not _name.has_focus():
		_name.text = draft.name
	if not _desc.has_focus():
		_desc.text = draft.description
	_wind.set_value_no_signal(draft.wind_from_deg)
	_bft.set_value_no_signal(draft.bft)
	_auto.set_pressed_no_signal(draft.auto_stars)
	var st := draft.auto_star_values()
	_s3.set_value_no_signal(float(st["3"]))
	_s2.set_value_no_signal(float(st["2"]))
	_s1.set_value_no_signal(float(st["1"]))
	for s in [_s3, _s2, _s1]:
		(s as SpinBox).editable = not draft.auto_stars
	_syncing = false

	var kind := ""
	if selected >= 0 and selected < draft.points.size():
		var p: Dictionary = draft.points[selected]
		var g: Dictionary = course["gates"][selected] if selected < (course["gates"] as Array).size() else {}
		kind = str(p["type"])
		var txt := "Punt %d: %s" % [selected + 1, g.get("label", kind)]
		if kind == "mark":
			txt += " · ronden over %s" % ("bakboord (links) ⟲" if p.get("rounding", "port") == "port" else "stuurboord (rechts) ⟳")
		elif not g.is_empty():
			txt += " · %d m breed · doorvaren richting %d°%s" % [int(p["width"]), int(round(rad_to_deg(CourseLoader.dir_to_compass(g["dir"])))), "" if p.has("heading_deg") else " (auto)"]
		_sel_label.text = txt
	else:
		_sel_label.text = "Niets geselecteerd (klik een boei aan)"
	_sel_row.visible = kind in ["start", "gate", "finish"]
	_mark_row.visible = kind == "mark"
	_boat_row.visible = true

	var lines: Array[String] = []
	lines.append("%d punten · ideale lijn ± %d m · boot start op %d°" % [draft.points.size(), int(CourseLoader.route_length(course)), int(draft.start_heading_deg)])
	if bool(course["valid"]) and (course["warnings"] as Array).is_empty():
		lines.append("✓ Klaar om te testvaren en op te slaan.")
	for e in course["errors"]:
		lines.append("✗ " + str(e))
	for w in course["warnings"]:
		lines.append("⚠ " + str(w))
	_status.text = "\n".join(lines)
	_status.add_theme_color_override("font_color", CourseUiStyle.TEXT if bool(course["valid"]) else Color.html("#ffb3a8"))


func _row(parent: Control, items: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	for it in items:
		var b := CourseUiStyle.button(it[0], 12)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var act: String = it[1]
		b.pressed.connect(func(): action.emit(act))
		row.add_child(b)
	return row


func _line(parent: Control, placeholder: String, key: String) -> LineEdit:
	var l := LineEdit.new()
	l.placeholder_text = placeholder
	l.add_theme_font_size_override("font_size", 13)
	l.text_changed.connect(func(t: String):
		if not _syncing:
			field_changed.emit(key, t)
	)
	l.text_submitted.connect(func(_t: String): l.release_focus())
	parent.add_child(l)
	return l


func _spin(parent: Control, mn: float, mx: float, step: float, key: String) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = mn
	s.max_value = mx
	s.step = step
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(func(v: float):
		if not _syncing:
			field_changed.emit(key, v)
	)
	parent.add_child(s)
	return s
