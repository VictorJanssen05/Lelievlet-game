class_name Hardware
extends RefCounted
## Welke computer is dit, en welk beeldniveau past erbij? Het hoofdmenu meet de eerste keer (en na een andere
## videokaart of processor) hoe snel deze computer de vaart in het menu tekent en de zeilfysica rekent.
## Daaruit volgt het niveau; de naam van de videokaart telt niet mee. AutoSchaal stelt daarna tijdens het varen bij.

const MEET_BEELD := Vector2i(1440, 1080)
## Hoeveel keer zo zwaar de haven op 1920x1080 is als het meetbeeld, per niveau (Zeer laag t/m Ultra).
## Laag t/m Ultra gemeten op een RTX 3080, Zeer laag is geschat.
const ZWAARTE: Array[float] = [1.6, 2.4, 3.2, 5.7, 9.5]
const MAG_MS := 11.0           # ms videokaart per beeld; 16,7 is 60 beelden per seconde, de rest is reserve
const PIXELS := 1920.0 * 1080.0
## Bij een groter scherm maakt AutoSchaal het beeld kleiner; reken dus niet met meer pixels dan dit.
const PIXELS_MAX := 1.5

static var _nu := {}


static func lees() -> Dictionary:
	if not _nu.is_empty():
		return _nu
	var scherm := DisplayServer.window_get_current_screen()
	var kop := DisplayServer.get_name() == "headless"
	_nu = {
		"processor": OS.get_processor_name().strip_edges(),
		"kernen": OS.get_processor_count(),
		"geheugen_gb": roundi(float(OS.get_memory_info().get("physical", 0)) / 1073741824.0),
		"videokaart": RenderingServer.get_video_adapter_name(),
		"los": RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU,
		"techniek": RenderingServer.get_current_rendering_driver_name(),
		"methode": RenderingServer.get_current_rendering_method(),
		"scherm": Vector2i.ZERO if kop else DisplayServer.screen_get_size(scherm),
		"hz": 0 if kop else roundi(DisplayServer.screen_get_refresh_rate(scherm)),
	}
	return _nu


## Verandert dit, dan is het een andere computer en meten we opnieuw.
static func vingerafdruk() -> String:
	var h := lees()
	return "%s|%s|%d|%d|%s" % [h["videokaart"], h["processor"], h["kernen"], h["geheugen_gb"], h["methode"]]


## Regels voor het instellingenscherm.
static func tekst() -> String:
	var h := lees()
	var uit := "Videokaart: %s (%s)" % [h["videokaart"] if h["videokaart"] != "" else "onbekend", h["techniek"]]
	uit += "\nProcessor: %s, %d kernen" % [h["processor"] if h["processor"] != "" else "onbekend", h["kernen"]]
	if h["geheugen_gb"] > 0:
		uit += "\nWerkgeheugen: %d GB" % h["geheugen_gb"]
	if h["scherm"] != Vector2i.ZERO:
		uit += "\nScherm: %d x %d" % [h["scherm"].x, h["scherm"].y]
		if h["hz"] > 0:
			uit += ", %d Hz" % h["hz"]
	return uit


## Het hoogste niveau dat deze computer naar verwachting vlot haalt.
## gpu_ms: tijd voor het meetbeeld. cpu_ms: één stap zeilfysica. Een tijd van 0 = niet gemeten.
static func kies(gpu_ms: float, cpu_ms: float, scherm: Vector2i, kernen: int, geheugen_gb: int, forward: bool) -> int:
	if not forward:
		return Grafisch.Niveau.ZEER_LAAG
	if gpu_ms <= 0.0 or not is_finite(gpu_ms):
		return Grafisch.Niveau.LAAG      # meten lukte niet: veilig beginnen
	var px := clampf(float(scherm.x * scherm.y) / PIXELS, 0.4, PIXELS_MAX) if scherm.x > 0 else 1.0
	var n := 0
	for i in ZWAARTE.size():
		if gpu_ms * ZWAARTE[i] * (0.35 + 0.65 * px) <= MAG_MS:
			n = i
	# een trage processor heeft moeite met veel losse dingen in beeld, hoe snel de videokaart ook is
	if kernen <= 2 or cpu_ms > 14.0 or (geheugen_gb > 0 and geheugen_gb < 6):
		n = mini(n, Grafisch.Niveau.LAAG)
	elif kernen <= 4 or cpu_ms > 9.0:
		n = mini(n, Grafisch.Niveau.NORMAAL)
	return n


## Verwerk een meting: kiest het niveau, onthoudt het en zet het aan.
static func verwerk(gpu_ms: float, cpu_ms: float) -> int:
	var h := lees()
	var n := kies(gpu_ms, cpu_ms, h["scherm"], h["kernen"], h["geheugen_gb"], h["methode"] == "forward_plus")
	Grafisch.zet_gemeten(n, vingerafdruk(), gpu_ms, cpu_ms)
	return n


## Middelste waarde: één haperend beeld telt dan niet mee.
static func midden(rij: Array[float]) -> float:
	if rij.is_empty():
		return 0.0
	var r := rij.duplicate()
	r.sort()
	return r[r.size() / 2]
