class_name DebriefWedstrijd
extends CanvasLayer
## Uitslag van een wedstrijd tegen computerboten. Wie nog vaart, staat er ook bij; de lijst loopt door.

signal opnieuw
signal verder

var _titel: Label
var _tekst: Label


func _ready() -> void:
	layer = 20
	var m := CourseUiStyle.modal(440.0)
	add_child(m[0])
	PadController.meld_menu(m[0], func() -> void: verder.emit())
	var vb: VBoxContainer = m[1]
	_titel = CourseUiStyle.label("", 24, CourseUiStyle.GOLD)
	_titel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_titel)
	_tekst = CourseUiStyle.label("", 17)
	_tekst.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_tekst)
	var rij := HBoxContainer.new()
	rij.add_theme_constant_override("separation", 8)
	vb.add_child(rij)
	for k: Array in [["Nog een keer", opnieuw, true], ["Vrij verder zeilen", verder, false]]:
		var b := CourseUiStyle.button(k[0], 15, k[2])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sig: Signal = k[1]
		b.pressed.connect(func() -> void: sig.emit())
		rij.add_child(b)
	visible = false


func toon(stand: Array, r: CourseRunner, straf_regels: int) -> void:
	var plek := 1
	var t := ""
	for i in stand.size():
		var s: Dictionary = stand[i]
		if s["jij"]:
			plek = i + 1
		t += "%d. %s   %s\n" % [i + 1, s["naam"], Scoring.format_time(s["tijd"]) if s["tijd"] >= 0.0 else ("niet gefinisht" if s["jij"] else "vaart nog")]
	if r.state != CourseRunner.State.FINISHED:
		_titel.text = "Niet gefinisht"
	else:
		_titel.text = "Je bent %de van de %d" % [plek, stand.size()] if stand.size() > 1 else "Finish!"
	if straf_regels > 0:
		t += "\nStraf voor voorrang of een aanvaring: +%d s" % straf_regels
	if r.buoy_hits > 0:
		t += "\nBoei geraakt: %d keer" % r.buoy_hits
	_tekst.text = t.strip_edges()
	visible = true
