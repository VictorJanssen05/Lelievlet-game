class_name MenuKnop
extends Button
## Grote menuknop met een plaatje links en een paar woorden. De gekozen knop (muis, toetsen of controller) kleurt helemaal
## in en krijgt een gele rand. extra = kleine tekst rechts, sterren = 1 t/m 5, klaar = groen vinkje.

var icoon := ""
var kleur := MenuStijl.KNOP
var extra := ""
var sterren := 0
var klaar := false
var smal := false            # plaatje boven, woord eronder (onderste rij van het startscherm)
var _aan := false


static func maak(t: String, plaatje: String, tint: Color, doe := Callable(), hoogte := 64.0, maat := 21) -> MenuKnop:
	var b := MenuKnop.new()
	b.text = t
	b.icoon = plaatje
	b.kleur = tint
	b._stel_in(hoogte, maat)
	if doe.is_valid():
		b.pressed.connect(doe)
	return b


static func klein(t: String, plaatje: String, doe: Callable) -> MenuKnop:
	var b := MenuKnop.new()
	b.text = t
	b.icoon = plaatje
	b.kleur = MenuStijl.RUSTIG
	b.smal = true
	b._stel_in(78.0, 13)
	b.pressed.connect(doe)
	return b


func _stel_in(hoogte: float, maat: int) -> void:
	custom_minimum_size = Vector2(0, hoogte)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_meta("eigen_rand", true)      # PadLagen hoeft er geen rand omheen te zetten
	add_theme_font_override("font", MenuStijl.letter(true))
	add_theme_font_size_override("font_size", maat)
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(k, MenuStijl.WIT)
	add_theme_color_override("font_disabled_color", Color(MenuStijl.DIM, 0.6))
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	alignment = HORIZONTAL_ALIGNMENT_CENTER if smal else HORIZONTAL_ALIGNMENT_LEFT
	if not smal:
		autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mouse_entered.connect(_muis_erop)
	focus_entered.connect(_kijk)
	focus_exited.connect(_kijk)
	_kijk()


## De muis kiest net als de pijltjes, zodat er altijd maar één knop oplicht. De lijst schuift daar niet van mee: anders
## loopt hij onder de muis door.
func _muis_erop() -> void:
	if disabled or focus_mode == Control.FOCUS_NONE:
		return
	var p := get_parent()
	while p != null and not p is ScrollContainer:
		p = p.get_parent()
	if p != null:
		p.follow_focus = false
	grab_focus()
	if p != null:
		p.follow_focus = true


func _kijk() -> void:
	_aan = has_focus()
	for st: String in ["normal", "hover", "pressed", "disabled"]:
		var v := MenuStijl.vak(kleur if _aan else MenuStijl.KNOP, 14, 6)
		if st == "hover" and not _aan:
			v.bg_color = MenuStijl.KNOP_LICHT
		elif st == "pressed":
			v.bg_color = v.bg_color.darkened(0.18)
		elif st == "disabled":
			v.bg_color = Color(MenuStijl.KNOP, 0.4)
		if _aan:
			v.set_border_width_all(3)
			v.border_color = MenuStijl.GEEL
		if smal:
			v.content_margin_top = custom_minimum_size.y - 28.0
			v.content_margin_left = 2.0
			v.content_margin_right = 2.0
		else:
			v.content_margin_left = custom_minimum_size.y + 8.0
			v.content_margin_right = 14.0 + _rechts()
		add_theme_stylebox_override(st, v)
	queue_redraw()


## Ruimte rechts voor de sterren, het vinkje of de kleine tekst.
func _rechts() -> float:
	var b := 0.0
	if sterren > 0:
		b += sterren * 20.0
	if klaar:
		b += 34.0
	if extra != "":
		b += MenuStijl.letter().get_string_size(extra, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 8.0
	return b


func zet_rechts(tekst := "", aantal := 0, gehaald := false) -> MenuKnop:
	extra = tekst
	sterren = aantal
	klaar = gehaald
	_kijk()
	return self


func _draw() -> void:
	if smal:
		_plaatje(Vector2(size.x * 0.5, 28.0), 17.0)
		return
	var h := custom_minimum_size.y
	var blok := Rect2(6, (size.y - h) * 0.5 + 6.0, h - 12, h - 12)
	draw_style_box(MenuStijl.vak(kleur.darkened(0.22) if _aan else (Color(kleur, 0.4) if disabled else kleur), 10, 0), blok)
	_plaatje(blok.get_center(), blok.size.y * 0.33)
	var x := size.x - 14.0
	var m := size.y * 0.5
	if klaar:
		x -= 24.0
		MenuIconen.teken(self, "vink", Vector2(x + 11.0, m), 11.0)
		x -= 8.0
	for i in sterren:
		x -= 20.0
		MenuIconen.teken(self, "ster", Vector2(x + 10.0, m), 9.0)
	if extra != "":
		var f := MenuStijl.letter()
		x -= f.get_string_size(extra, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(f, Vector2(x, m + 5.0), extra, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, MenuStijl.WIT if _aan else MenuStijl.DIM)


func _plaatje(mid: Vector2, straal: float) -> void:
	if icoon != "":
		MenuIconen.teken(self, icoon, mid, straal)
