class_name ControllerKaart
extends HBoxContainer
## Laat zien wat elke knop van de controller doet: tekening in het midden, de knoppen links en rechts ernaast.
## De teksten komen uit PadLagen.UITLEG, de namen van de knoppen passen bij je eigen controller (Pad.stijl).

const LINKS := [Pad.TRIGGER_L, JOY_BUTTON_LEFT_SHOULDER, Pad.STICK_L, JOY_BUTTON_LEFT_STICK, Pad.DPAD, JOY_BUTTON_BACK]
const RECHTS := [Pad.TRIGGER_R, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_Y, JOY_BUTTON_X, JOY_BUTTON_B, JOY_BUTTON_A, Pad.STICK_R, JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_START]
const SOORTEN := [["Zeilen", "zeilen"], ["Lopen", "lopen"], ["RIB", "rib"], ["Motorboot", "schip"], ["Klussen", "klussen"]]
const LIJF := Color("#e9eef2")
const INKT := Color("#1b2d3a")


static func maak(situatie: String) -> ControllerKaart:
	var k := ControllerKaart.new()
	k.add_theme_constant_override("separation", 14)
	var doet := {JOY_BUTTON_BACK: "alle knoppen in beeld"}
	for r: Array in PadLagen.UITLEG[situatie][1]:
		doet[r[0]] = str(r[1])
	k._rij(LINKS, doet)
	var beeld := Control.new()
	beeld.custom_minimum_size = Vector2(250, 210)
	beeld.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	beeld.draw.connect(k._teken.bind(beeld))
	k.add_child(beeld)
	k._rij(RECHTS, doet)
	return k


func _rij(knoppen: Array, doet: Dictionary) -> void:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 7)
	add_child(vb)
	for knop: int in knoppen:
		if not doet.has(knop):
			continue
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 10)
		vb.add_child(r)
		var naam := InstelRegels.tekst(Pad.naam(knop), 14, INKT)
		naam.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		naam.custom_minimum_size = Vector2(88, 0)
		naam.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		naam.add_theme_stylebox_override("normal", InstelRegels.vak(InstelRegels.GEEL, 8, 4))
		r.add_child(naam)
		var wat := InstelRegels.alinea(doet[knop], 15, InstelRegels.TEKST)
		wat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(wat)


func _teken(v: Control) -> void:
	var f := MenuStijl.letter(true)
	var m := Vector2(v.size.x * 0.5, 114)
	for s: float in [-1.0, 1.0]:
		var links := s < 0.0
		v.draw_style_box(MenuStijl.vak(Color("#8fa3b0"), 9, 0), Rect2(m + Vector2(s * 72 - 24, -104), Vector2(48, 30)))      # trigger
		v.draw_style_box(MenuStijl.vak(Color("#b9c7d0"), 7, 0), Rect2(m + Vector2(s * 70 - 34, -78), Vector2(68, 20)))      # schouderknop
		_woord(v, f, Pad.naam(Pad.TRIGGER_L if links else Pad.TRIGGER_R), m + Vector2(s * 72, -92), 13, INKT)
		_woord(v, f, Pad.naam(JOY_BUTTON_LEFT_SHOULDER if links else JOY_BUTTON_RIGHT_SHOULDER), m + Vector2(s * 70, -69), 12, INKT)
	var lijf := PackedVector2Array()
	for p: Vector2 in [Vector2(0, -50), Vector2(70, -54), Vector2(98, -36), Vector2(112, 10), Vector2(120, 62), Vector2(106, 86), Vector2(86, 82), Vector2(58, 44), Vector2(0, 42)]:
		lijf.append(m + p)
	for i in range(7, 0, -1):
		lijf.append(m + (lijf[i] - m) * Vector2(-1, 1))
	v.draw_colored_polygon(lijf, LIJF)
	v.draw_polyline(lijf + PackedVector2Array([lijf[0]]), LIJF, 8.0, true)
	var ps := Pad.stijl == "ps"      # daar zit de linkerstick onder de pijltjes
	var stick := m + (Vector2(-36, 20) if ps else Vector2(-66, -20))
	var kruis := m + (Vector2(-66, -16) if ps else Vector2(-34, 20))
	for p: Vector2 in [stick, m + Vector2(36, 20)]:
		v.draw_circle(p, 19.0, Color("#8fa3b0"))
		v.draw_circle(p, 13.0, INKT)
	v.draw_style_box(MenuStijl.vak(INKT, 3, 0), Rect2(kruis - Vector2(17, 6), Vector2(34, 12)))
	v.draw_style_box(MenuStijl.vak(INKT, 3, 0), Rect2(kruis - Vector2(6, 17), Vector2(12, 34)))
	for s: float in [-1.0, 1.0]:
		v.draw_style_box(MenuStijl.vak(INKT, 4, 0), Rect2(m + Vector2(s * 14 - 8, -28), Vector2(16, 8)))
	var hart := m + Vector2(68, -18)
	for r: Array in [[JOY_BUTTON_Y, Vector2(0, -20), Color("#c98a00")], [JOY_BUTTON_X, Vector2(-20, 0), Color("#2a6cb5")],
			[JOY_BUTTON_B, Vector2(20, 0), Color("#c93d2e")], [JOY_BUTTON_A, Vector2(0, 20), Color("#26804f")]]:
		var p: Vector2 = hart + r[1]
		v.draw_circle(p, 10.5, r[2])
		if ps:
			_ps_teken(v, r[0], p)
		else:
			_woord(v, f, Pad.naam(r[0]), p, 14, Color.WHITE)


func _ps_teken(v: Control, knop: int, p: Vector2) -> void:
	match knop:
		JOY_BUTTON_Y: v.draw_polyline(PackedVector2Array([p + Vector2(0, -6), p + Vector2(5.5, 4), p + Vector2(-5.5, 4), p + Vector2(0, -6)]), Color.WHITE, 2.0, true)
		JOY_BUTTON_X: v.draw_rect(Rect2(p - Vector2(4.5, 4.5), Vector2(9, 9)), Color.WHITE, false, 2.0)
		JOY_BUTTON_B: v.draw_arc(p, 5.0, 0.0, TAU, 20, Color.WHITE, 2.0, true)
		JOY_BUTTON_A:
			v.draw_line(p - Vector2(4.5, 4.5), p + Vector2(4.5, 4.5), Color.WHITE, 2.0, true)
			v.draw_line(p + Vector2(-4.5, 4.5), p + Vector2(4.5, -4.5), Color.WHITE, 2.0, true)


func _woord(v: Control, f: Font, t: String, mid: Vector2, maat: int, kleur: Color) -> void:
	var b := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, maat)
	v.draw_string(f, mid + Vector2(-b.x * 0.5, f.get_ascent(maat) - b.y * 0.5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, maat, kleur)
