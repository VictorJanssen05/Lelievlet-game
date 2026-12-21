class_name FpsTeller
extends CanvasLayer
## Klein FPS-tellertje linksonder. Alleen te zien als de ontwikkelmodus én "FPS-teller" aanstaan
## (Esc > Instellingen > Scherm en hulp). Toont beelden per seconde, gemiddelde en traagste beeldtijd.

const VERVERS := 0.25   # s tussen twee updates van de tekst

var _label: Label
var _t := 0.0
var _n := 0
var _traagst := 0.0


func _ready() -> void:
	layer = 50
	_label = Label.new()
	_label.anchor_top = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_left = 6.0
	_label.offset_top = -22.0
	_label.add_theme_font_size_override("font_size", 12)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_label.add_theme_constant_override("outline_size", 4)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func _process(dt: float) -> void:
	visible = bool(Voorkeuren.wil("ontwikkel")) and bool(Voorkeuren.wil("fps"))
	if not visible:
		return
	_t += dt
	_n += 1
	_traagst = maxf(_traagst, dt)
	if _t < VERVERS:
		return
	var fps := float(_n) / _t
	_label.text = "%d fps  %.1f ms  (traagst %.1f)" % [roundi(fps), 1000.0 * _t / _n, 1000.0 * _traagst]
	_label.modulate = Color(0.6, 1.0, 0.6) if fps >= 55.0 else (Color(1.0, 0.85, 0.3) if fps >= 30.0 else Color(1.0, 0.45, 0.4))
	_t = 0.0
	_n = 0
	_traagst = 0.0
