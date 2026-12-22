class_name AutoSchaal
extends Node
## Houdt het spel vlot op een langzame videokaart: meet hoe lang de videokaart over een beeld doet en verlaagt
## in kleine stappen de rendergrootte (FSR maakt het beeld weer scherp). Komt er ruimte, dan gaat het terug omhoog.
## Alleen als de VIDEOKAART te traag is; is de processor de rem, dan helpt een kleiner beeld niet.

const STAPPEN: Array[float] = [1.0, 0.85, 0.72, 0.61, 0.52]
const TE_TRAAG := 15.5       # ms videokaart per beeld: 60 beelden per seconde lukt net niet meer
const RUIMTE := 12.0         # ms die de scherpere stap hooguit mag kosten
const WACHT_OMLAAG := 1.0    # s
const WACHT_OMHOOG := 8.0    # s, zodat het beeld niet heen en weer springt

var stap := 0
var gpu_ms := 0.0
var _t := 0.0
var _start := 4.0            # s, eerst alles laten laden


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _exit_tree() -> void:
	Grafisch.auto_schaal = 1.0


func _process(dt: float) -> void:
	if _start > 0.0:
		_start -= dt
		return
	if not Grafisch.wil("auto_schaal"):
		if stap != 0:
			_zet(0)
		return
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if ms <= 0.0:
		return      # deze videokaart meet niet mee
	gpu_ms = ms if gpu_ms <= 0.0 else lerpf(gpu_ms, ms, 0.08)
	if stap == STAPPEN.size() - 1 and gpu_ms > TE_TRAAG and _t > 5.0 and Grafisch.lager():
		_zet(0)      # lichter niveau, dan weer op volle scherpte proberen
		return
	var nieuw := kies(stap, gpu_ms, _t)
	_t += dt
	if nieuw != stap:
		_zet(nieuw)


## Welke stap hoort hierbij? Los van de rest, zodat een test het kan narekenen.
static func kies(nu: int, ms: float, wacht: float) -> int:
	if ms > TE_TRAAG and wacht >= WACHT_OMLAAG and nu < STAPPEN.size() - 1:
		return nu + 1
	if nu > 0 and wacht >= WACHT_OMHOOG:
		var meer := STAPPEN[nu - 1] / STAPPEN[nu]
		if ms * meer * meer < RUIMTE:
			return nu - 1
	return nu


func _zet(n: int) -> void:
	stap = n
	_t = 0.0
	gpu_ms = 0.0
	Grafisch.auto_schaal = STAPPEN[n]
	var vp := get_viewport()
	var schaal := maxf(float(Grafisch.wil("schaal")) * STAPPEN[n], 0.4)
	vp.scaling_3d_scale = schaal
	if schaal < 1.0 and int(Grafisch.wil("schaalmethode")) == 1:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	elif schaal >= 1.0 and vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
