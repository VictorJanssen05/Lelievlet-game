class_name ServerUpdater
extends Node
## Haalt voor de losse server (WP-8.5) een nieuwere versie op, van dezelfde plek als het spel zelf.
## De server neemt hem pas in gebruik als er niemand vaart (zie server_main.gd).

signal klaar                        # nieuwe versie staat in update/, de server mag opnieuw starten

const ELKE := 600.0                 # s tussen twee keer kijken
const MINSTENS := 60.0              # s, ook als spelers met een andere versie aankloppen

var map: ServerMap
var tekst := "nog niet gezocht"     # voor het beheervenster
var gereed := false
var _http: HTTPRequest
var _wacht := 5.0
var _sinds := 999.0
var _basis := Launcher.RELEASE
var _nieuw := ""


func setup(m: ServerMap) -> void:
	map = m
	if OS.get_environment("LELIEVLET_UPDATE_URL") != "":
		_basis = OS.get_environment("LELIEVLET_UPDATE_URL")
	_http = HTTPRequest.new()
	add_child(_http)


## Een speler met een andere versie klopte aan: misschien is er net een nieuwe uit.
func kijk_snel() -> void:
	_wacht = minf(_wacht, maxf(0.0, MINSTENS - _sinds))


func _process(dt: float) -> void:
	_sinds += dt
	if gereed or _nieuw != "":
		return
	_wacht -= dt
	if _wacht <= 0.0:
		_wacht = ELKE
		_sinds = 0.0
		_zoek()


func _zoek() -> void:
	var hier := Launcher._parse(Launcher._read("res://version.txt"))
	if hier.is_empty():
		tekst = "ontwikkelversie, werkt zichzelf niet bij"
		return
	_http.cancel_request()
	_http.download_file = ""
	_http.timeout = 15.0
	if _http.request(_basis + "versie.txt") != OK:
		tekst = "kon niet zoeken naar een update"
		return
	var r: Array = await _http.request_completed
	var daar := Launcher._parse((r[3] as PackedByteArray).get_string_from_utf8()) if r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200 else {}
	var nu := Time.get_time_string_from_system().left(5)
	if daar.is_empty():
		tekst = "geen verbinding met GitHub (%s)" % nu
	elif daar["time"] <= hier["time"]:
		tekst = "nieuwste versie, gekeken om %s" % nu
	elif daar["engine"] != hier["engine"]:
		tekst = "er is een nieuwe versie die je zelf moet installeren: download Lelievlet-Server-Setup.exe opnieuw"
	elif map.lees_tekst("update/kapot.txt").strip_edges() == daar["text"]:
		tekst = "versie %s startte hier niet, wacht op de volgende" % daar["naam"]
	else:
		await _haal(daar)


func _haal(daar: Dictionary) -> void:
	_nieuw = daar["text"]
	tekst = "versie %s downloaden" % daar["naam"]
	DirAccess.make_dir_recursive_absolute(map.bestand("update"))
	var doel := map.bestand("update/nieuw.pck")
	_http.timeout = 600.0
	_http.download_file = doel
	var goed := _http.request(_basis + "Lelievlet.pck") == OK
	if goed:
		var r: Array = await _http.request_completed
		goed = r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200 and is_pck(doel) and _http.get_body_size() == Launcher._size(doel)
	_http.download_file = ""
	# tijdens een nieuwe release kan versie.txt van een andere build zijn dan de pck: nog een keer vergelijken
	if goed:
		_http.timeout = 15.0
		goed = _http.request(_basis + "versie.txt") == OK
		if goed:
			var r: Array = await _http.request_completed
			goed = r[1] == 200 and (r[3] as PackedByteArray).get_string_from_utf8().strip_edges() == _nieuw
	if goed:
		goed = map.schrijf_tekst("update/nieuw.txt", _nieuw)
	if not goed:
		DirAccess.remove_absolute(doel)
		tekst = "downloaden van versie %s mislukte, straks opnieuw" % daar["naam"]
		_nieuw = ""
		return
	gereed = true
	tekst = "versie %s staat klaar en start zodra er niemand vaart" % daar["naam"]
	klaar.emit()


## Is dit een leesbare pck van Godot? Met een kapotte blijft het programma bij het starten op een melding wachten.
## Laden met "false" vervangt niets van wat nu draait.
static func is_pck(p: String) -> bool:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null or f.get_length() < 100000 or f.get_buffer(4).get_string_from_ascii() != "GDPC":
		return false
	f.close()
	return ProjectSettings.load_resource_pack(p, false)
