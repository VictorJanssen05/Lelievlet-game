class_name DebriefUi
extends CanvasLayer
## WP-3.1 — Eindscherm na een parkoers: sterren, tijd, strafseconden, nettotijd, tussentijden en tips.

signal retry_pressed
signal choose_pressed
signal free_sail_pressed

var _bg: ColorRect
var _title: Label
var _stars: Label
var _body: Label
var _record: Label


func _ready() -> void:
	layer = 20
	var m := CourseUiStyle.modal(460.0)
	_bg = m[0]
	var vb: VBoxContainer = m[1]
	add_child(_bg)
	PadController.meld_menu(_bg, func(): visible = false; free_sail_pressed.emit())
	_title = CourseUiStyle.label("", 22, Color.WHITE)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_title)
	_stars = CourseUiStyle.label("", 44, CourseUiStyle.GOLD)
	_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_stars)
	_record = CourseUiStyle.label("", 15, Color.html("#7dffb0"))
	_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_record)
	_body = CourseUiStyle.label("", 14)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	vb.add_child(_body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	var b_retry := CourseUiStyle.button("Opnieuw (R)", 14, true)
	var b_choose := CourseUiStyle.button("Ander parkoers (Y)", 14)
	var b_free := CourseUiStyle.button("Vrij zeilen (Esc)", 14)
	for b in [b_retry, b_choose, b_free]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	b_retry.pressed.connect(func(): visible = false; retry_pressed.emit())
	b_choose.pressed.connect(func(): visible = false; choose_pressed.emit())
	b_free.pressed.connect(func(): visible = false; free_sail_pressed.emit())
	visible = false


func show_score(course: Dictionary, score: Dictionary, new_record: bool) -> void:
	var finished := bool(score["finished"])
	_title.text = ("Finish! · %s" if finished else "Niet gehaald · %s") % course["name"]
	_stars.text = Scoring.star_string(int(score["stars"]))
	_record.text = "Nieuw persoonlijk record!" if new_record else ""
	var lines: Array[String] = []
	if finished:
		lines.append("Tijd: %s" % Scoring.format_time(float(score["elapsed"])))
		if float(score["penalty"]) > 0.0:
			lines.append("Strafseconden: +%d s (%d× boei geraakt)" % [int(score["penalty"]), int(score["buoy_hits"])])
		lines.append("Nettotijd: %s" % Scoring.format_time(float(score["net"])))
		var splits: Array = score["splits"]
		var gates: Array = course["gates"]
		var first := 1 if gates[0]["type"] == "start" else 0
		var parts: Array[String] = []
		for i in range(splits.size()):
			parts.append("%s %s" % [gates[i + first]["label"], Scoring.format_time(float(splits[i]))])
		if not parts.is_empty():
			lines.append("Tussentijden: " + " · ".join(parts))
		for d: Dictionary in score.get("docks", []):
			var what := "Drenkeling" if d["type"] == "mob" else ("Aanleggen (%s wal)" % d["wal"] if d["wal"] in ["hoger", "lager"] else "Aanleggen")
			lines.append("%s: %s m/s · %s" % [what, ("%.2f" % float(d["arrival_speed"])).replace(".", ","), Scoring.star_string(int(d["stars"]))])
	lines.append("")
	for tip in score["tips"]:
		lines.append("• " + str(tip))
	_body.text = "\n".join(lines)
	visible = true
