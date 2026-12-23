class_name Rekendraad
extends Node
## Laat rekenwerk op andere processorkernen lopen terwijl de hoofddraad het beeld tekent.
##
## Zo werkt één beeld: _process verwerkt de uitkomst van het vorige rekenwerk en zet nieuw werk klaar (geef).
## Vlak voor het tekenen (frame_pre_draw) begint het, en aan het begin van het volgende beeld wachten we tot
## het af is. Daartussen draait er geen andere spelcode, dus niemand leest een half uitgerekende stand.
## Het werk mag daarom nooit zelf op de hoofddraad wachten, en dat doet het zodra het iets terugvraagt aan de videokaart
## (get_image, surface_get_arrays): dan staat het spel voorgoed stil. test_rekendraad_vast bewaakt dat.
## De uitkomst is precies dezelfde als zonder deze klasse: dezelfde stappen, in dezelfde volgorde.
##
## Zonder beeld (tests, server) of als er niet getekend wordt (venster klein) loopt het werk gewoon op de hoofddraad.

static var gebruik := DisplayServer.get_name() != "headless"      # een test zet dit aan om de draad te proberen

var wacht_ms := 0.0                  # hoe lang de hoofddraad op het rekenwerk moest wachten (ms), het vorige beeld
var _klaar_te_zetten: Array[Callable] = []
var _taken: Array[int] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.frame_pre_draw.connect(_begin)
	get_tree().process_frame.connect(wacht)
	get_window().window_input.connect(func(_e: InputEvent) -> void: wacht())      # toetsen komen vóór process_frame


func _exit_tree() -> void:
	wacht()


## Werk voor na dit beeld. Elk stuk mag tegelijk met de andere lopen.
func geef(werk: Callable) -> void:
	_klaar_te_zetten.append(werk)


func _begin() -> void:
	if not gebruik:
		return
	for w in _klaar_te_zetten:
		_taken.append(WorkerThreadPool.add_task(w, true, "fysica"))
	_klaar_te_zetten.clear()


## Pas verder als al het werk af is.
func wacht() -> void:
	if _taken.is_empty() and _klaar_te_zetten.is_empty():
		return
	var begin := Time.get_ticks_usec()
	var deel := Waakhond.deel
	Waakhond.deel = "wachten op de rekendraad"
	for id in _taken:
		WorkerThreadPool.wait_for_task_completion(id)
	_taken.clear()
	for w in _klaar_te_zetten:
		w.call()
	_klaar_te_zetten.clear()
	Waakhond.deel = deel
	wacht_ms = (Time.get_ticks_usec() - begin) / 1000.0
