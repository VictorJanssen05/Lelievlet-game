class_name ModeBanner
extends CanvasLayer
## Klein kaartje bovenin het spel met de gekozen modus en (bij CWO-oefenen) de opdracht (WP-1.1).
## Klik erop of druk Tab om het in/uit te klappen.

var _text: Label
var _full := ""
var _short := ""
var _open := true
## Alleen bij wedstrijdzeilen: aftellen + racetijd (RaceClock), groot in beeld.
var clock: RaceClock = null
var _clock_label: Label
var _flash_label: Label
var _flash_left := 0.0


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
	var vb := VBoxContainer.new()
	panel.add_child(vb)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 14)
	vb.add_child(_text)
	if info.has("aftellen"):
		clock = RaceClock.new(float(info["aftellen"]))
		_clock_label = Label.new()
		_clock_label.add_theme_font_size_override("font_size", 26)
		_clock_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55))
		_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(_clock_label)
		_flash_label = Label.new()
		_flash_label.add_theme_font_size_override("font_size", 64)
		_flash_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55))
		_flash_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		_flash_label.add_theme_constant_override("outline_size", 8)
		_flash_label.set_anchors_preset(Control.PRESET_CENTER)
		_flash_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_flash_label.grow_vertical = Control.GROW_DIRECTION_BOTH
		_flash_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_flash_label)
	_short = mode_name
	if info.has("naam"):
		_short = "%s: %s" % [mode_name, info["naam"]]
	_full = _short
	if info.has("uitleg"):
		_full += "\n" + str(info["uitleg"])
	if info.has("opdracht"):
		_full += "\nOpdracht: " + str(info["opdracht"])
	_full += "\n(Tab = in/uitklappen · Esc = menu" + (" · R = opnieuw starten)" if clock != null else ")")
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


## R in het spel: boot terug én opnieuw aftellen.
func restart_clock() -> void:
	if clock != null:
		clock.restart()


func _process(dt: float) -> void:
	if clock == null:
		return
	clock.tick(dt)
	_clock_label.text = clock.text()
	for sig in clock.pop_signals():
		_flash_label.text = "TOETER! Start!" if sig == "TOETER" else sig
		_flash_left = 1.5 if sig == "TOETER" else 0.8
	_flash_left -= dt
	_flash_label.visible = _flash_left > 0.0
