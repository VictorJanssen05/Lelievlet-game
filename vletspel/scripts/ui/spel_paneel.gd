class_name SpelPaneel
extends CanvasLayer
## Een venster over het spel heen, met een lijst en knoppen. Het spel luistert dan niet naar toetsen, zodat je kunt typen.
## Dicht met Esc, B op de controller of de knop Sluiten.

signal dicht

var doos: VBoxContainer
var _bg: ColorRect


func _init(titel: String, breed := 430.0, donker := 0.5) -> void:
	layer = 45
	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.color = Color(0.03, 0.05, 0.09, donker)
	_bg.theme = MenuStijl.thema()
	add_child(_bg)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", InstelRegels.vak(InstelRegels.VLAK, 14, 22))
	p.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	p.offset_left = 24
	p.offset_top = 24
	p.offset_bottom = -24
	p.offset_right = 24 + breed
	_bg.add_child(p)
	var rol := ScrollContainer.new()
	rol.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rol.follow_focus = true
	p.add_child(rol)
	doos = VBoxContainer.new()
	doos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	doos.add_theme_constant_override("separation", 9)
	rol.add_child(doos)
	doos.add_child(InstelRegels.tekst(titel, 25, Color("#fff4e0")))
	PadController.meld_menu(_bg, sluit)


func _ready() -> void:
	Toetsen.blok = true


func knop(t: String, doe: Callable, hoofd := false) -> Button:
	var b := InstelRegels.knop(t, hoofd, 16)
	b.pressed.connect(doe)
	doos.add_child(b)
	return b


func sluit() -> void:
	if is_queued_for_deletion():
		return
	Toetsen.blok = false
	dicht.emit()
	queue_free()


func _exit_tree() -> void:
	Toetsen.blok = false


func _input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		sluit()
