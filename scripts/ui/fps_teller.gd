class_name FpsTeller
extends CanvasLayer
## Klein FPS-tellertje linksonder. Alleen te zien als "FPS-teller" aanstaat
## (Esc > Instellingen > Beeld). Toont beelden per seconde, gemiddelde en traagste beeldtijd.
## De tweede regel zegt waar de tijd blijft: de videokaart, tekenopdrachten klaarzetten (processor) en wachten op de
## bootfysica (processor). Is de videokaart veel sneller klaar dan een beeld duurt, dan helpt een lager beeldniveau niet.

const VERVERS := 0.25   # s tussen twee updates van de tekst

var _label: Label
var _t := 0.0
var _n := 0
var _traagst := 0.0
var _gpu := 0.0
var _teken := 0.0
var _wacht := 0.0


func _ready() -> void:
	layer = 50
	_label = Label.new()
	_label.anchor_top = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_left = 6.0
	_label.offset_top = -39.0
	_label.add_theme_font_size_override("font_size", 12)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_label.add_theme_constant_override("outline_size", 4)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _process(dt: float) -> void:
	visible = bool(Voorkeuren.wil("fps"))
	if not visible:
		return
	_t += dt
	_n += 1
	_traagst = maxf(_traagst, dt)
	var beeld := get_viewport().get_viewport_rid()
	_gpu += RenderingServer.viewport_get_measured_render_time_gpu(beeld)
	_teken += RenderingServer.viewport_get_measured_render_time_cpu(beeld) + RenderingServer.get_frame_setup_time_cpu()
	var scene := get_tree().current_scene
	var draad: Rekendraad = scene.get("rekendraad") as Rekendraad if scene != null else null
	if draad != null:
		_wacht += draad.wacht_ms
	if _t < VERVERS:
		return
	var fps := float(_n) / _t
	_label.text = "%d fps  %.1f ms  (traagst %.1f)" % [roundi(fps), 1000.0 * _t / _n, 1000.0 * _traagst] \
			+ "\nvideokaart %.1f  tekenen %.1f  wachten op fysica %.1f" % [_gpu / _n, _teken / _n, _wacht / _n]
	_label.modulate = Color(0.6, 1.0, 0.6) if fps >= 55.0 else (Color(1.0, 0.85, 0.3) if fps >= 30.0 else Color(1.0, 0.45, 0.4))
	_t = 0.0
	_n = 0
	_traagst = 0.0
	_gpu = 0.0
	_teken = 0.0
	_wacht = 0.0
