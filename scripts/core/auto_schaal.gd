class_name AutoSchaal
extends Node
## Houdt het spel vlot op een langzame videokaart: meet hoe lang de videokaart over een beeld doet en verlaagt
## in kleine stappen de rendergrootte (FSR maakt het beeld weer scherp). Komt er ruimte, dan gaat het terug omhoog.
## Is de processor de rem, dan helpt een kleiner beeld niet; dan gaat (alleen bij Automatisch) het niveau omlaag.
## Bij Automatisch gaat het niveau ook weer omhoog als er lang ruim tijd over is. Een niveau dat deze keer te zwaar
## bleek, proberen we niet nog eens: zo springt het beeld niet heen en weer.

const STAPPEN: Array[float] = [1.0, 0.85, 0.72, 0.61, 0.52]
const TE_TRAAG := 15.5       # ms videokaart per beeld: 60 beelden per seconde lukt net niet meer
const RUIMTE := 12.0         # ms die de scherpere stap hooguit mag kosten
const WACHT_OMLAAG := 1.0    # s
const PROCESSOR_MS := 9.0     # ms die de processor hooguit mag tekenen
const WACHT_PROCESSOR := 8.0 # s
const WACHT_NIVEAU := 45.0   # s ruimte voordat het niveau omhoog gaat
const WACHT_OMHOOG := 8.0    # s, zodat het beeld niet heen en weer springt

var stap := 0
var gpu_ms := 0.0
var cpu_ms := 0.0
var beeld_ms := 0.0
var te_zwaar := 99           # laagste niveau dat deze keer te zwaar bleek
var _t_cpu := 0.0
var _t_ruim := 0.0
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
	beeld_ms = lerpf(beeld_ms, dt * 1000.0, 0.05)
	cpu_ms = lerpf(cpu_ms, RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu(), 0.05)
	_t_cpu = _t_cpu + dt if beeld_ms > 18.0 and cpu_ms > PROCESSOR_MS and gpu_ms < RUIMTE else 0.0
	_t_ruim = _t_ruim + dt if stap == 0 and beeld_ms < 17.5 and cpu_ms < PROCESSOR_MS * 0.6 and mag_hoger(Grafisch.niveau(), gpu_ms, te_zwaar) else 0.0
	if (stap == STAPPEN.size() - 1 and gpu_ms > TE_TRAAG and _t > 5.0) or _t_cpu > WACHT_PROCESSOR:
		_t_cpu = 0.0
		var was := Grafisch.niveau()
		if Grafisch.lager():
			te_zwaar = mini(te_zwaar, was)
			_zet(0)      # lichter niveau, dan weer op volle scherpte proberen
			return
	elif _t_ruim > WACHT_NIVEAU and Grafisch.hoger():
		_t_ruim = 0.0
		_zet(0)
		return
	var nieuw := kies(stap, gpu_ms, _t)
	_t += dt
	if nieuw != stap:
		_zet(nieuw)


## Past het volgende niveau er naar verwachting ruim in?
static func mag_hoger(n: int, ms: float, zwaar: int) -> bool:
	return n + 1 < zwaar and n + 1 < Hardware.ZWAARTE.size() and ms > 0.0 and ms * Hardware.ZWAARTE[n + 1] / Hardware.ZWAARTE[n] < Hardware.MAG_MS * 0.8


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
