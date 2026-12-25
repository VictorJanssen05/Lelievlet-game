class_name LesBalk
extends CanvasLayer
## Wat je tijdens een WSA-les in beeld ziet: bovenin de opdracht met een balk hoe ver je bent, daaronder wat de instructeur
## zegt, en linksonder wie wat doet. Bij een doel staat er een pijl met de afstand.

signal zelf          # klaar met kijken: nu ik

var top := 12.0      # px van boven; samen zeilen: onder de lijst met namen
var _opdracht: Label
var _stap: Label
var _vul: ProgressBar
var _coach: PanelContainer
var _zin: Label
var _taak: Label
var _pijl: Control
var _hoek := 0.0
var _ver := 0.0
var _zelf: MenuKnop
var _groen: Label
var _groen_t := 0.0


func _ready() -> void:
	layer = 6
	var w := Control.new()
	w.set_anchors_preset(Control.PRESET_FULL_RECT)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.theme = MenuStijl.thema()
	add_child(w)
	var kolom := VBoxContainer.new()
	kolom.set_anchors_preset(Control.PRESET_CENTER_TOP)
	kolom.offset_left = -310
	kolom.offset_right = 310
	kolom.offset_top = top
	kolom.add_theme_constant_override("separation", 8)
	kolom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.add_child(kolom)
	var vak := _vak(Color(MenuStijl.ACHTER, 0.9))
	kolom.add_child(vak)
	var rij := HBoxContainer.new()
	rij.add_theme_constant_override("separation", 14)
	vak.add_child(rij)
	_pijl = Control.new()
	_pijl.custom_minimum_size = Vector2(66, 66)
	_pijl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pijl.draw.connect(_teken_pijl)
	rij.add_child(_pijl)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 5)
	rij.add_child(vb)
	_stap = MenuStijl.tekst("", 14, MenuStijl.GEEL, true)
	vb.add_child(_stap)
	_opdracht = MenuStijl.tekst("", 22, MenuStijl.WIT, true)
	vb.add_child(_opdracht)
	_vul = ProgressBar.new()
	_vul.show_percentage = false
	_vul.max_value = 1.0
	_vul.custom_minimum_size = Vector2(0, 12)
	_vul.add_theme_stylebox_override("background", MenuStijl.vak(MenuStijl.KNOP, 6, 0))
	_vul.add_theme_stylebox_override("fill", MenuStijl.vak(Color("#3fbf6e"), 6, 0))
	vb.add_child(_vul)
	_coach = _vak(Color(MenuStijl.LEREN, 0.94))
	kolom.add_child(_coach)
	_zin = MenuStijl.tekst("", 20, MenuStijl.WIT, true)
	_zin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coach.add_child(_zin)
	_groen = MenuStijl.tekst("", 34, Color("#8dffb4"), true)
	_groen.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_groen.add_theme_constant_override("outline_size", 10)
	_groen.add_theme_color_override("font_outline_color", MenuStijl.ACHTER)
	kolom.add_child(_groen)
	var links := _vak(Color(MenuStijl.ACHTER, 0.86))
	links.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	links.grow_vertical = Control.GROW_DIRECTION_BEGIN
	links.offset_left = 14
	links.offset_bottom = -14
	links.offset_top = -14
	links.custom_minimum_size = Vector2(300, 0)
	w.add_child(links)
	_taak = MenuStijl.tekst("", 17)
	links.add_child(_taak)
	_zelf = MenuKnop.maak("Nu zelf varen", "zeilboot", MenuStijl.LEREN, func() -> void: zelf.emit(), 62.0, 21)
	_zelf.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_zelf.offset_left = -140
	_zelf.offset_right = 140
	_zelf.offset_top = -176
	_zelf.offset_bottom = -114
	w.add_child(_zelf)


static func _vak(kleur: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", MenuStijl.vak(kleur, 16, 12))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Een nieuwe opdracht. doet = regels voor linksonder.
func opdracht(kop: String, tekst: String, doet: String, voordoen: bool) -> void:
	_stap.text = kop
	_opdracht.text = LesToets.tekst(tekst)
	_taak.text = LesToets.tekst(doet)
	_zelf.visible = voordoen
	if voordoen:
		_zelf.grab_focus.call_deferred()
	else:
		_zelf.release_focus()


func ververs(deel: float, zin: String, hoek: float, ver: float) -> void:
	_vul.value = deel
	_coach.visible = zin != ""
	if zin != "":
		_zin.text = LesToets.tekst(zin)
	_pijl.visible = ver >= 0.0
	_hoek = hoek
	_ver = ver
	_pijl.queue_redraw()


## Alleen de kleine regel boven de opdracht (oefenen bij een ponton: wie er aan de beurt is).
func kop(tekst: String) -> void:
	_stap.text = tekst


func roep(tekst: String) -> void:
	_groen.text = tekst
	_groen_t = 2.4


func _process(dt: float) -> void:
	_groen_t = maxf(0.0, _groen_t - dt)
	_groen.modulate.a = minf(1.0, _groen_t * 2.0)


## Pijl naar het doel, gezien vanaf de camera: omhoog = rechtdoor in beeld.
func _teken_pijl() -> void:
	var m := Vector2(33, 26)
	_pijl.draw_circle(m, 25.0, MenuStijl.KNOP)
	_pijl.draw_set_transform(m, _hoek, Vector2.ONE)
	_pijl.draw_colored_polygon(PackedVector2Array([Vector2(0, -20), Vector2(13, 11), Vector2(0, 4), Vector2(-13, 11)]), MenuStijl.GEEL)
	_pijl.draw_set_transform(Vector2.ZERO)
	_pijl.draw_string(MenuStijl.letter(true), Vector2(0, 66), "%d m" % roundi(_ver), HORIZONTAL_ALIGNMENT_CENTER, 66, 15, MenuStijl.WIT)
