class_name ModeBanner
extends CanvasLayer
## Klein kaartje bovenin het spel met de gekozen modus en (bij CWO-oefenen) de opdracht (WP-1.1).
## Klik erop of druk Tab om het in/uit te klappen.

var _text: Label
var _full := ""
var _short := ""
var _open := true


func setup(mode_name: String, info: Dictionary) -> void:
	layer = 5
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.10, 0.18, 0.82)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	sb.border_color = Color(1.0, 0.68, 0.36, 0.8)
	sb.border_width_left = 3
	panel.add_theme_stylebox_override("panel", sb)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_left = -260
	panel.offset_right = 260
	panel.offset_top = 64
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 14)
	panel.add_child(_text)
	_short = mode_name
	if info.has("naam"):
		_short = "%s: %s" % [mode_name, info["naam"]]
	_full = _short
	if info.has("uitleg"):
		_full += "\n" + str(info["uitleg"])
	if info.has("opdracht"):
		_full += "\nOpdracht: " + str(info["opdracht"])
	_full += "\n(Tab = in/uitklappen · Esc = menu)"
	panel.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			toggle()
	)
	_refresh()


func toggle() -> void:
	_open = not _open
	_refresh()


func _refresh() -> void:
	_text.text = _full if _open else _short + "  (Tab)"
