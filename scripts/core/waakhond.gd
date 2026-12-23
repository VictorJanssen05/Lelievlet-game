class_name Waakhond
extends Node
## Legt vast waar het spel was als het beeld blijft stilstaan. Een vastgelopen hoofddraad kan zelf niets meer opschrijven,
## daarom kijkt hier een eigen draad mee. Staat het spel MAX_STIL lang stil, dan komt er een regel in BESTAND, in dezelfde
## map als het logboek van Godot. Gaat het daarna toch verder, dan komt dat er ook bij.

const BESTAND := "user://logs/vastlopers.txt"
const MAX_BYTES := 60000

static var max_stil := 8000          # ms
static var bestand := BESTAND        # een test schrijft ergens anders
static var deel := "spelcode"        # wat de hoofddraad nu doet

var gemeld := 0
var _waar := Callable()              # geeft een regel over de situatie (boot, plek); alleen op de hoofddraad
var _stand := ""
var _kaart := ""                     # naam van de videokaart; vooraf gevraagd, want ook dat antwoord komt van de hoofddraad
var _stand_t := 0
var _klop := 0
var _stop := false
var _slot := Mutex.new()
var _draad := Thread.new()


func _init(waar := Callable()) -> void:
	_waar = waar


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000000      # na al het andere: de plek van dit beeld klopt dan
	_klop = Time.get_ticks_msec()
	_kaart = "%s, versie %s" % [RenderingServer.get_video_adapter_name(), Launcher._read("res://version.txt").strip_edges()]
	deel = "spelcode"
	get_tree().process_frame.connect(_leeft)
	RenderingServer.frame_pre_draw.connect(_tekent)
	RenderingServer.frame_post_draw.connect(_getekend)
	_draad.start(_kijk)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_tekent)
	RenderingServer.frame_post_draw.disconnect(_getekend)
	_slot.lock()
	_stop = true
	_slot.unlock()
	_draad.wait_to_finish()


func _tekent() -> void:
	deel = "tekenen (videokaart)"


func _getekend() -> void:
	deel = "tussen twee beelden"


func _leeft() -> void:
	deel = "spelcode"
	_slot.lock()
	_klop = Time.get_ticks_msec()
	_slot.unlock()


func _process(_dt: float) -> void:
	var nu := Time.get_ticks_msec()
	if nu - _stand_t < 1000 or not _waar.is_valid():
		return
	_stand_t = nu
	var s := str(_waar.call())
	_slot.lock()
	_stand = s
	_slot.unlock()


func _kijk() -> void:
	var vast := 0      # de hartslag waarbij het beeld stil bleef staan
	while true:
		OS.delay_msec(200)
		_slot.lock()
		var klop := _klop
		var stand := _stand
		var stop := _stop
		_slot.unlock()
		if vast > 0 and klop != vast:
			_schrijf("  ging na %.0f s toch weer verder" % ((klop - vast) / 1000.0))
			vast = 0
		if stop:
			return
		if vast == 0 and Time.get_ticks_msec() - klop > max_stil:
			vast = klop
			gemeld += 1
			_schrijf("%s  beeld staat stil bij: %s | %s | %s" % [Time.get_datetime_string_from_system(false, true), deel, stand, _kaart])


func _schrijf(regel: String) -> void:
	DirAccess.make_dir_recursive_absolute(bestand.get_base_dir())
	var oud := FileAccess.get_file_as_string(bestand) if FileAccess.file_exists(bestand) else ""
	var f := FileAccess.open(bestand, FileAccess.WRITE)
	if f != null:
		f.store_string(oud.right(MAX_BYTES) + regel + "\n")
		f.close()
