class_name OntwikkelPaneel
extends CanvasLayer
## Ontwikkelmodus (Esc > Instellingen > Scherm en hulp): alle trimschuiven en knoppen vast in beeld tijdens het
## zeilen, zoals vroeger. De schuiven voor roer en schoten staan in HudController en gaan mee aan.
## Verdwijnt zolang het boordpaneel open is of je niet in de boot zit.

const GEEL := Color(1.0, 0.82, 0.24)

var main: Node
var _trim: PanelContainer
var _knoppen: VBoxContainer
var _trim_aan := true
var _bij: Array[Callable] = []      # werkt tekst en stand van elk onderdeel bij
var _zelf := false                  # wij zetten de schuif, niet de speler


static func staat_aan() -> bool:
	return bool(Voorkeuren.wil("ontwikkel"))


func setup(m: Node) -> void:
	main = m


func _ready() -> void:
	layer = 7
	_bouw_trim()
	_bouw_knoppen()
	_process(0.0)


func wissel_trim() -> void:
	_trim_aan = not _trim_aan


func _process(_dt: float) -> void:
	visible = staat_aan() and main.in_vlet() and not main.paneel.is_open()
	if not visible:
		return
	_trim.visible = _trim_aan
	# laag scherm (grote tekst): onder de knoppen is geen plek, dan links boven de roerschuif
	var links := get_viewport().get_visible_rect().size.y < 680.0
	_trim.set_anchors_preset(Control.PRESET_BOTTOM_LEFT if links else Control.PRESET_BOTTOM_RIGHT)
	_trim.offset_left = 14.0 if links else -396.0
	_trim.offset_right = 264.0 if links else -146.0
	_trim.offset_bottom = -96.0 if links else -14.0
	_trim.offset_top = _trim.offset_bottom - _trim.get_combined_minimum_size().y
	_zelf = true
	for f in _bij:
		f.call()
	_zelf = false


# ---------------------------------------------------------------- trim en bemanning

func _bouw_trim() -> void:
	_trim = PanelContainer.new()
	_trim.add_theme_stylebox_override("panel", _vak(Color(0.035, 0.055, 0.10, 0.78), 12, 10))
	add_child(_trim)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	_trim.add_child(vb)
	vb.add_child(InstelRegels.tekst("Trim en bemanning (%s)" % Toetsen.naam("trimpaneel"), 12, GEEL))
	var st: Dictionary = main.input_state
	_schuif(vb, "crew_count", 2.0, 4.0, 1.0, func(w: float) -> String: return "Bemanning: %d scouts (%.0f kg)" % [int(w), main.phys.mass])
	_schuif(vb, "crew_trim_x", -1.0, 1.0, 0.01, func(w: float) -> String: return "Voor/achter: %s" % Boordpaneel._kant(w, "achterin", "voorin"))
	var auto := CheckBox.new()
	auto.text = "Vanzelf uitzitten"
	auto.focus_mode = Control.FOCUS_NONE
	auto.add_theme_font_size_override("font_size", 11)
	auto.toggled.connect(func(aan: bool) -> void: st["auto_hike"] = aan)
	vb.add_child(auto)
	_bij.append(func() -> void: auto.set_pressed_no_signal(bool(st["auto_hike"])))
	_schuif(vb, "crew_hike_z", -1.0, 1.0, 0.01, func(w: float) -> String: return "Uitzitten: %s" % ("vanzelf" if bool(st["auto_hike"]) else Boordpaneel._kant(w, "bakboord", "stuurboord")))
	_schuif(vb, "piekeval", 0.0, 1.0, 0.01, func(w: float) -> String: return "Piekeval (twist): %.0f%%" % (w * 100.0))
	_schuif(vb, "outhaul", 0.0, 1.0, 0.01, func(w: float) -> String: return "Onderlijk (bolling): %.0f%%" % (w * 100.0))
	_schuif(vb, "jib_lead", 0.0, 1.0, 0.01, func(w: float) -> String: return "Fok-leioog (spleet): %.0f%% (%s)" % [w * 100.0, "voor" if w < 0.35 else ("achter" if w > 0.65 else "midden")])


func _schuif(vb: Node, sleutel: String, mn: float, mx: float, stap: float, tekst: Callable) -> void:
	var st: Dictionary = main.input_state
	var l := InstelRegels.tekst("", 11)
	vb.add_child(l)
	var s := HSlider.new()
	s.name = sleutel
	s.min_value = mn
	s.max_value = mx
	s.step = stap
	s.focus_mode = Control.FOCUS_NONE
	s.scrollable = false
	s.value_changed.connect(func(w: float) -> void:
		if _zelf:
			return
		if sleutel == "crew_hike_z":
			st["auto_hike"] = false
		st[sleutel] = int(w) if sleutel == "crew_count" else w)
	vb.add_child(s)
	_bij.append(func() -> void:
		s.value = float(st[sleutel])
		l.text = tekst.call(float(st[sleutel])))


# ---------------------------------------------------------------- knoppen onder het kaartje

func _bouw_knoppen() -> void:
	_knoppen = VBoxContainer.new()
	_knoppen.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_knoppen.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_knoppen.offset_left = -12
	_knoppen.offset_right = -12
	_knoppen.offset_top = 168
	_knoppen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_knoppen.add_theme_constant_override("separation", 4)
	add_child(_knoppen)
	var st: Dictionary = main.input_state
	var aan := func(naam: String, w: bool) -> String: return naam + (": aan" if w else "")
	_rij([["Wind −", func() -> void: main._set_wind(main.wind_level - 1)], ["Wind +", func() -> void: main._set_wind(main.wind_level + 1)]])
	_rij([[func() -> String: return "Wind: " + Boordpaneel.RICHTINGEN[Boordpaneel.richting_van(main.env.wind_base_from)], main._rotate_wind]])
	_rij([[func() -> String: return "Camera: " + main.CAM_MODES[main.cam_mode], main._cycle_cam]])
	_rij([[func() -> String: return "Zwaard: " + ("neer" if float(st["board"]) > 0.5 else "op"), main._toggle_board],
		[func() -> String: return "Fok: " + {"normal": "normaal", "sb": "stuurboord", "bb": "bakboord"}.get(st["jib_mode"], str(st["jib_mode"])), main._cycle_jib]])
	_rij([[func() -> String: return aan.call("Druk", main.heatmap_on), main._toggle_heatmap], [func() -> String: return aan.call("Stroom", main.streamlines_on), main._toggle_streamlines],
		[func() -> String: return aan.call("Pijlen", main.explain != null and main.explain.active), func() -> void: main.explain.toggle()]])
	_rij([["Trim", wissel_trim], [func() -> String: return aan.call("Hozen", bool(st["bailing"])), main._toggle_bailing],
		["Grafiek", main.hud.wissel_meetpaneel.bind(2)], ["Cijfers", main.hud.wissel_meetpaneel.bind(1)]])


func _rij(wat: Array) -> void:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_END
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("separation", 4)
	_knoppen.add_child(r)
	for k: Array in wat:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_stylebox_override("normal", _vak(Color(0.04, 0.065, 0.12, 0.76), 8, 5))
		b.add_theme_stylebox_override("hover", _vak(Color(0.10, 0.15, 0.24, 0.88), 8, 5))
		b.add_theme_stylebox_override("pressed", _vak(Color(0.18, 0.10, 0.12, 0.92), 8, 5))
		b.pressed.connect(k[1])
		r.add_child(b)
		if k[0] is Callable:
			_bij.append(func() -> void: b.text = k[0].call())
		else:
			b.text = k[0]


static func _vak(kleur: Color, rond: int, rand: int) -> StyleBoxFlat:
	var sb := InstelRegels.vak(kleur, rond, rand)
	sb.set_border_width_all(1)
	sb.border_color = Color(1.0, 0.84, 0.62, 0.26)
	return sb
