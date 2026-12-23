class_name CourseSelectUi
extends CanvasLayer
## WP-3.1 — Parkoerskeuze: lijst van data/courses/*.json per tier met beste tijd en sterren.
## Klik een parkoers voor de uitleg, dan "Varen!". Ongeldige parkoersen staan grijs met de foutmelding erbij.

signal course_chosen(course: Dictionary)
signal closed
## Parkoers-editor openen: leeg = nieuw / laatste concept, anders dit parkoers bewerken.
signal editor_requested(course: Dictionary)

var _bg: ColorRect
var _list: VBoxContainer
var _detail_title: Label
var _detail_body: Label
var _go: Button
var _edit: Button
var _shown: Dictionary = {}
var _selected: Dictionary = {}


func _ready() -> void:
	layer = 20
	var m := CourseUiStyle.modal(620.0)
	_bg = m[0]
	var vb: VBoxContainer = m[1]
	add_child(_bg)
	PadController.meld_menu(_bg, close_ui)

	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := CourseUiStyle.label("Parkoertjes", 22, Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := CourseUiStyle.button("✕", 14)
	close.pressed.connect(close_ui)
	close.set_meta("pad_niet", true)      # met de controller is B = terug
	head.add_child(close)
	vb.add_child(CourseUiStyle.label("Vaar door de poortjes (rood links, groen rechts) en rond de boeien zo snel mogelijk. Boei geraakt = strafseconden.", 12, CourseUiStyle.TEXT_DIM))
	(vb.get_child(vb.get_child_count() - 1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 230)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)

	vb.add_child(HSeparator.new())
	_detail_title = CourseUiStyle.label("Kies een parkoers", 16, Color.WHITE)
	vb.add_child(_detail_title)
	_detail_body = CourseUiStyle.label("", 13)
	_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	_detail_body.custom_minimum_size = Vector2(0, 60)
	vb.add_child(_detail_body)
	_go = CourseUiStyle.button("Varen!", 16, true)
	_go.disabled = true
	_go.pressed.connect(func():
		if not _selected.is_empty():
			visible = false
			course_chosen.emit(_selected)
	)
	vb.add_child(_go)
	var erow := HBoxContainer.new()
	erow.add_theme_constant_override("separation", 6)
	vb.add_child(erow)
	_edit = CourseUiStyle.button("Dit parkoers bewerken", 12)
	_edit.disabled = true
	_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit.pressed.connect(func():
		visible = false
		editor_requested.emit(_shown)
	)
	erow.add_child(_edit)
	var newb := CourseUiStyle.button(Toetsen.tekst("Zelf een parkoers maken (F4)"), 12)
	newb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	newb.pressed.connect(func():
		visible = false
		editor_requested.emit({})
	)
	erow.add_child(newb)
	visible = false


func open(courses: Array, records: CourseRecords, preselect_id: String = "") -> void:
	for ch in _list.get_children():
		ch.queue_free()
	_selected = {}
	_shown = {}
	_go.disabled = true
	_edit.disabled = true
	_detail_title.text = "Kies een parkoers"
	_detail_body.text = ""
	var last_tier := -1
	for c: Dictionary in courses:
		if int(c["tier"]) != last_tier:
			last_tier = int(c["tier"])
			_list.add_child(CourseUiStyle.label(_tier_name(last_tier), 13, CourseUiStyle.GOLD))
		var rec := records.get_record(str(c["id"])) if records != null else {}
		var right := ""
		if not bool(c["valid"]):
			right = "⚠ fout in bestand"
		elif not rec.is_empty() and float(rec.get("best_net", -1.0)) >= 0.0:
			right = "%s  %s" % [Scoring.star_string(int(rec.get("stars", 0))), Scoring.format_time(float(rec["best_net"]))]
		else:
			right = Scoring.star_string(0)
		var mine := " ✎" if bool(c.get("user_made", false)) else ""
		var b := CourseUiStyle.button("%s  %s%s      %s" % [c["id"], c["name"], mine, right], 14)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_select.bind(c, rec))
		_list.add_child(b)
		if str(c["id"]) == preselect_id:
			_select(c, rec)
	visible = true


func close_ui() -> void:
	if visible:
		visible = false
		closed.emit()


func _select(c: Dictionary, rec: Dictionary) -> void:
	_selected = c if bool(c["valid"]) else {}
	_shown = _selected
	_go.disabled = _selected.is_empty()
	_edit.disabled = _selected.is_empty()
	_detail_title.text = "%s · %s" % [c["id"], c["name"]]
	if Pad.actief and visible and not _go.disabled:
		_go.focus_mode = Control.FOCUS_ALL
		_go.grab_focus()      # gekozen: meteen door naar "Varen!"
	if not bool(c["valid"]):
		_detail_body.text = "Dit parkoers kan niet geladen worden:\n• " + "\n• ".join(c["errors"])
		return
	var w: Dictionary = c["wind"]
	var stars: Dictionary = c["stars"]
	var lines: Array[String] = [str(c["description"])]
	lines.append("Wind: %.1f m/s uit %s · lengte ± %d m · %d doelen" % [w["speed"], _compass_name(rad_to_deg(float(w["from"]))), int(CourseLoader.route_length(c)), (c["gates"] as Array).size()])
	lines.append("★★★ ≤ %s   ★★ ≤ %s   ★ ≤ %s" % [Scoring.format_time(stars["3"]), Scoring.format_time(stars["2"]), Scoring.format_time(stars["1"])])
	if not rec.is_empty() and float(rec.get("best_net", -1.0)) >= 0.0:
		lines.append("Jouw beste tijd: %s (%s)" % [Scoring.format_time(float(rec["best_net"])), Scoring.star_string(int(rec.get("stars", 0)))])
	_detail_body.text = "\n".join(lines)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_ui()
		get_viewport().set_input_as_handled()


static func _tier_name(t: int) -> String:
	match t:
		0: return "Test & uitproberen"
		1: return "Tier 1 · Basis (CWO 1)"
		2: return "Tier 2 · Aanleggen & precisie"
		3: return "Tier 3 · Nauw vaarwater"
		4: return "Tier 4 · Stromend water"
		5: return "Tier 5 · BPR & druk vaarwater"
		9: return "Eigen parkoersen (editor)"
	return "Overig"


static func _compass_name(deg: float) -> String:
	var names := ["N", "NO", "O", "ZO", "Z", "ZW", "W", "NW"]
	return names[int(round(fposmod(deg, 360.0) / 45.0)) % 8]
