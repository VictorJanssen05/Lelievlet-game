extends Control
class_name Launcher
## Opstarter met automatische update. Dit is de eerste scène van het geëxporteerde spel (.exe):
##  1. haalt versie.txt van de nieuwste GitHub-release op ("<buildtijd> <commit> <godot-versie> <sha256> <nummer>")
##  2. is die nieuwer dan wat we hebben: download Lelievlet.pck (alleen het spel, een paar MB) naar user://
##  3. zet een kopie van de exe naast die pck in user://spel/ en start die (Godot laadt dan "<exe-naam>.pck"
##     ernaast: alles klopt, ook nieuwe scripts en klassen). Daarom staat de pck NIET in de exe (embed_pck=false).
## Geen internet of iets mis? Dan start de nieuwste versie die er al is (gedownload of ingebouwd).
## In de editor en met "-- --gestart" gaat hij meteen door naar het spel.

const RELEASE := "https://github.com/VictorJanssen05/Lelievlet-game/releases/latest/download/"
const GAME_SCENE := "res://scenes/menus/main_menu.tscn"   # hoofdmenu (WP-1.1), van daaruit naar scenes/main.tscn
const SERVER_SCENE := "res://scenes/server/server.tscn"
const BEHEER_SCENE := "res://scenes/server/beheer.tscn"
const SPEL_DIR := "user://spel/"
const CACHE_VER := "user://spel/versie.txt"
const PENDING := "user://start_bezig.txt"   # bestaat nog bij de volgende start = de gedownloade versie startte niet
const STATUS := "user://update_status.txt"  # wat de laatste update-check deed (staat onder in het hoofdmenu)

const STIL_S := 30.0       # zo lang mag een download niets binnenkrijgen; hoe lang hij in totaal duurt, maakt niet uit

var _scherm: Laadscherm      # zelfde scherm als bij het laden: de dronevlucht met een balk
var _haalt := ""             # wat er nu gedownload wordt, "" = niets
var _binnen := 0
var _stil := 0.0
static var _nagekeken := ""  # sha256 van de gedownloade versie die al nagerekend is
var _http: HTTPRequest
var _remote := ""
var _base := RELEASE


const Laadscherm := preload("res://scripts/ui/laadscherm.gd")


func _ready() -> void:
	print("Lelievlet versie: ", _read("res://version.txt").strip_edges())
	var args := OS.get_cmdline_user_args()
	if "--server" in args:   # geen spel maar de server (scripts/net/server_main.gd); die zoekt niet naar updates
		get_tree().change_scene_to_file.call_deferred(SERVER_SCENE)
		return
	if "--serverbeheer" in args:   # venster van de losse server (scripts/net/server_beheer.gd)
		get_tree().change_scene_to_file.call_deferred(BEHEER_SCENE)
		return
	for a in args:
		if a.begins_with("--film="):      # de film loopt door waar het vorige venster was
			Laadscherm._film_t = maxf(0.0, a.trim_prefix("--film=").to_float())
	if "--gestart" in args or not OS.has_feature("template"):
		_start_game.call_deferred()
		return
	_base = OS.get_environment("LELIEVLET_UPDATE_URL") if OS.get_environment("LELIEVLET_UPDATE_URL") != "" else RELEASE
	await get_tree().process_frame      # vanuit _ready kan het scherm nog niet aan root
	_build_ui()
	_bad_version = str(_parse(_read(PENDING)).get("sha", ""))
	_http = HTTPRequest.new()
	_http.use_threads = true      # anders hapert de film, en gaat het ophalen niet sneller dan het beeld
	add_child(_http)
	_check()


const MAIN_URL := "https://api.github.com/repos/VictorJanssen05/Lelievlet-game/commits/main"
var _head := ""
var _local: Button
var _retry: Timer
var _bad_version := ""


func _check() -> void:
	_local.hide()
	_haalt = ""
	_http.download_file = ""
	_http.timeout = 12.0
	_say("Nieuwste versie controleren...")
	if _base != RELEASE:
		_request_version()
		return
	_http.request_completed.connect(_on_head, CONNECT_ONE_SHOT)
	if _http.request(MAIN_URL + "?check=%d" % int(Time.get_unix_time_from_system()), ["User-Agent: Lelievlet", "Cache-Control: no-cache"]) != OK:
		_http.request_completed.disconnect(_on_head)
		_wait("GitHub is niet bereikbaar.")


func _on_head(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var data: Variant = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
	_head = str(data.get("sha", "")).left(7) if data is Dictionary else ""
	if _head.length() != 7:
		_wait("Nieuwste versie niet te controleren.")
		return
	var best := await _beste()
	if best.get("sha", "") == _head and _bad_version != _head:
		_status("Versie %s gecontroleerd" % best.naam)
		_start_best()
		return
	_request_version()


func _asset(name: String) -> String:
	return _base + name + ("?check=%d" % int(Time.get_unix_time_from_system()) if _base == RELEASE else "")


func _request_version() -> void:
	_http.request_completed.connect(_on_version, CONNECT_ONE_SHOT)
	if _http.request(_asset("versie.txt")) != OK:
		_http.request_completed.disconnect(_on_version)
		_wait("Versiecontrole mislukt.")


func _wait(reason: String) -> void:
	_status(reason)
	_haalt = ""
	_say(reason + "\nAutomatische controle over 90 seconden.")
	var local := await _beste()
	_local.text = "Toch lokaal spelen (%s)" % local.get("naam", "ingebouwd")
	_local.show()
	_retry.start()


func _build_ui() -> void:
	_scherm = Laadscherm.open(get_tree().root)
	_local = Button.new()
	_local.hide()
	_local.pressed.connect(func():
		_retry.stop()
		_local.hide()
		_start_best())
	_scherm.kolom.add_child(_local)
	_retry = Timer.new()
	_retry.one_shot = true
	_retry.wait_time = 90
	_retry.timeout.connect(_check)
	add_child(_retry)


func _say(t: String) -> void:
	_scherm.meld(t)


static func _status(t: String) -> void:
	var f := FileAccess.open(STATUS, FileAccess.WRITE)
	if f != null:
		f.store_string(Time.get_datetime_string_from_system(false, true) + " " + t)
		f.close()


static func _status_append(t: String) -> void:
	var old := _read(STATUS)
	var f := FileAccess.open(STATUS, FileAccess.WRITE)
	if f != null:
		f.store_string(old + t)
		f.close()


## "10.1 (dad8bec), 19-12 22:40" from res://version.txt, for the menu.
static func version_text() -> String:
	var v := _parse(_read("res://version.txt"))
	if v.is_empty():
		return "ontwikkelversie"
	var d := Time.get_datetime_dict_from_unix_time(int(v.time) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
	var naam := "%s (%s)" % [v.nummer, v.sha] if v.nummer != "" else str(v.sha)
	return "%s, %02d-%02d %02d:%02d" % [naam, d.day, d.month, d.hour, d.minute]


## version.txt: "<buildtijd> <commit> <godot> <nummer>". versie.txt van de download heeft de sha256 vóór het nummer.
## Het nummer (10.1) is voor mensen en ontbreekt bij oudere versies en proefbouwen; vergelijken gaat op commit en tijd.
static func _parse(v: String) -> Dictionary:
	var p := v.strip_edges().split(" ", false)
	if p.size() < 3 or not p[0].is_valid_int():
		return {}
	var nummer := p[p.size() - 1] if p.size() > 3 and p[p.size() - 1].length() < 12 else ""
	return {"time": int(p[0]), "sha": p[1], "engine": p[2], "text": v.strip_edges(), "nummer": nummer, "naam": nummer if nummer != "" else p[1]}


static func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _engine() -> String:
	var e := Engine.get_version_info()
	return "%d.%d" % [e.major, e.minor]


func _on_version(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	var remote := _parse(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else {}
	if remote.is_empty():
		_wait("Download tijdelijk niet beschikbaar.")
		return
	if _head != "" and remote.sha != _head:
		_wait("Er wordt net een nieuwere versie gebouwd (%s)." % _head)
		return
	if remote.engine != _engine():
		_wait("Nieuwe speler nodig. Download de nieuwste Windows-zip op GitHub.")
		return
	var best := await _beste()
	if remote.sha == best.get("sha", "") and _bad_version != remote.sha:
		_start_best()
		return
	if remote.time <= best.time and _bad_version != remote.sha:
		_wait("De download is ouder dan je lokale versie.")
		return
	_remote = remote.text
	_haalt = "Versie %s downloaden" % remote.naam
	_binnen = 0
	_stil = 0.0
	_http.timeout = 0.0      # _process breekt af als er niets meer binnenkomt
	DirAccess.make_dir_recursive_absolute(SPEL_DIR)
	_http.download_file = _cache_pck() + ".tmp"
	_http.request_completed.connect(_on_pck, CONNECT_ONE_SHOT)
	if _http.request(_asset("Lelievlet.pck")) != OK:
		_http.request_completed.disconnect(_on_pck)
		_wait("Download kon niet starten.")


func _process(dt: float) -> void:
	if _haalt == "":
		return
	var binnen := _http.get_downloaded_bytes()
	_stil = 0.0 if binnen != _binnen else _stil + dt
	_binnen = binnen
	_scherm.meld(_haalt, clampf(float(binnen) / maxi(1, _http.get_body_size()), 0.0, 1.0))
	if _stil > STIL_S:
		_http.cancel_request()
		_http.request_completed.disconnect(_on_pck)
		DirAccess.remove_absolute(_cache_pck() + ".tmp")
		_wait("De download bleef stilstaan.")


func _on_pck(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	_haalt = ""
	_say("Download nakijken...")
	var tmp := _cache_pck() + ".tmp"
	var ok := result == HTTPRequest.RESULT_SUCCESS and code == 200 and FileAccess.file_exists(tmp) \
		and _http.get_downloaded_bytes() > 100000 and _http.get_downloaded_bytes() == _http.get_body_size()
	var fields := _remote.split(" ", false)
	if ok and fields.size() >= 4:
		var som := [""]
		await _apart(func() -> void: som[0] = FileAccess.get_sha256(tmp))
		ok = som[0] == fields[3]
		if ok:
			_nagekeken = fields[3]
	if not ok:
		DirAccess.remove_absolute(tmp)
		_wait("Download mislukt of onvolledig.")
		return
	var file := FileAccess.open(CACHE_VER + ".tmp", FileAccess.WRITE)
	if file == null:
		_wait("Versie opslaan mislukt.")
		return
	file.store_string(_remote)
	file.close()
	if DirAccess.rename_absolute(tmp, _cache_pck()) != OK:
		_wait("Sluit andere spelvensters om bij te werken.")
		return
	if DirAccess.rename_absolute(CACHE_VER + ".tmp", CACHE_VER) != OK:
		_wait("Versienummer bijwerken mislukt.")
		return
	_bad_version = ""
	_status("Bijgewerkt naar %s" % _parse(_remote).naam)
	_start_best()


## Zwaar werk op een eigen draad, zodat de film doorloopt.
func _apart(werk: Callable) -> void:
	var draad := Thread.new()
	draad.start(werk)
	while draad.is_alive():
		await get_tree().process_frame
	draad.wait_to_finish()


func _beste() -> Dictionary:
	var uit := [{}]
	await _apart(func() -> void: uit[0] = _best_local())
	return uit[0]


## Newest version we have: the one built into this exe, or the downloaded one.
func _best_local() -> Dictionary:
	var built := _parse(_read("res://version.txt"))
	if built.is_empty():
		built = {"time": 0}
	var cached := _parse(_read(CACHE_VER))
	if not cached.is_empty() and FileAccess.file_exists(_cache_pck()) and cached.engine == _engine() and cached.time > built.time:
		var fields := str(cached.text).split(" ", false)
		if fields.size() >= 4 and _nagekeken != fields[3]:
			if FileAccess.get_sha256(_cache_pck()) != fields[3]:
				return built
			_nagekeken = fields[3]
		cached.cached = true
		return cached
	return built


func _start_best() -> void:
	var best := await _beste()
	if best.get("cached", false):
		_say("Starten...")
		var f := FileAccess.open(PENDING, FileAccess.WRITE)
		if f == null:
			_wait("Startbestand niet schrijfbaar.")
			return
		f.store_string(best.text)
		f.close()
		var gevonden := [""]
		await _apart(func() -> void: gevonden[0] = _spel_exe())
		var exe: String = gevonden[0]
		if exe != "":
			var args := ["--", "--gestart", "--film=%.2f" % Laadscherm.film_plek()]
			if exe != OS.get_executable_path():
				args.append("--thuis=" + OS.get_executable_path())
			args.append_array(OS.get_cmdline_user_args())
			if OS.create_process(exe, args) > 0:
				_status_append(" - gestart vanuit %s" % exe)
				get_tree().quit()
				return
		DirAccess.remove_absolute(PENDING)
		_bad_version = best.sha
		_wait("Nieuwe versie kon niet starten.")
		return
	_start_game()


## user://spel/<exe-naam>.pck
func _cache_pck() -> String:
	return SPEL_DIR + OS.get_executable_path().get_file().get_basename() + ".pck"


## Copy of this exe next to the downloaded pck (copied again when the exe itself changed). "" = failed.
func _spel_exe() -> String:
	var src := OS.get_executable_path()
	var dst := ProjectSettings.globalize_path(SPEL_DIR + src.get_file())
	if src == dst:
		return dst
	if not FileAccess.file_exists(dst) or _size(dst) != _size(src):
		_say.call_deferred("Eenmalig klaarzetten...")
		if DirAccess.copy_absolute(src, dst) != OK:
			return ""
		if OS.get_name() != "Windows":
			FileAccess.set_unix_permissions(dst, 493)  # 0755
	return dst


static func _size(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f != null else -1


func _start_game() -> void:
	if _local != null:
		_local.queue_free()
	var tree := get_tree()
	var own_scene := scene_file_path   # de opstarter zelf; elke andere scène (menu of spel) = gestart
	Laadscherm.naar(tree, GAME_SCENE, "Hoofdmenu laden", 10)
	_keur_goed(tree, own_scene)


## Draait het spel na een paar seconden echt? Dan is deze versie goed en mag de vlag weg.
static func _keur_goed(tree: SceneTree, own_scene: String) -> void:
	while tree.current_scene == null or tree.current_scene.scene_file_path == own_scene:
		await tree.process_frame
	await tree.create_timer(5.0).timeout
	if FileAccess.file_exists(PENDING):
		DirAccess.remove_absolute(PENDING)
		_werk_thuis_bij()


## Deze versie werkt: zet hem ook in de map waar het spel ooit is uitgepakt. Anders toont de opstarter daar voor altijd het
## scherm van de versie waarmee je begon. Mag dat niet (map op slot, spel nog open), dan blijft alles zoals het was.
static func _werk_thuis_bij() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--thuis="):
			var doel := a.trim_prefix("--thuis=").get_basename() + ".pck"
			var bron := OS.get_executable_path().get_basename() + ".pck"
			if doel != bron and FileAccess.file_exists(doel) and FileAccess.file_exists(bron):
				WorkerThreadPool.add_task(_kopieer.bind(bron, doel))


static func _kopieer(bron: String, doel: String) -> void:
	var tmp := doel + ".tmp"
	if DirAccess.copy_absolute(bron, tmp) != OK or FileAccess.get_sha256(tmp) != FileAccess.get_sha256(bron) \
			or DirAccess.rename_absolute(tmp, doel) != OK:
		DirAccess.remove_absolute(tmp)
