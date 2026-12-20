extends Control
class_name Launcher
## Opstarter met automatische update. Dit is de eerste scène van het geëxporteerde spel (.exe):
##  1. haalt versie.txt van de nieuwste GitHub-release op ("<buildtijd> <commit> <godot-versie>")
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

var _label: Label
var _bar: ProgressBar
var _http: HTTPRequest
var _remote := ""
var _base := RELEASE


func _ready() -> void:
	print("Lelievlet versie: ", _read("res://version.txt").strip_edges())
	var args := OS.get_cmdline_user_args()
	if "--server" in args:   # geen spel maar de server (scripts/net/server_main.gd); die zoekt niet naar updates
		get_tree().change_scene_to_file.call_deferred(SERVER_SCENE)
		return
	if "--serverbeheer" in args:   # venster van de losse server (scripts/net/server_beheer.gd)
		get_tree().change_scene_to_file.call_deferred(BEHEER_SCENE)
		return
	if "--gestart" in args or not OS.has_feature("template"):
		_start_game.call_deferred()
		return
	_base = OS.get_environment("LELIEVLET_UPDATE_URL") if OS.get_environment("LELIEVLET_UPDATE_URL") != "" else RELEASE
	_build_ui()
	if FileAccess.file_exists(PENDING):
		_status("vorige keer startte de nieuwe versie niet, nu de ingebouwde")
		# vorige keer startte de gedownloade versie niet: die weggooien en de ingebouwde gebruiken
		DirAccess.remove_absolute(PENDING)
		DirAccess.remove_absolute(_cache_pck())
		DirAccess.remove_absolute(CACHE_VER)
	_http = HTTPRequest.new()
	_http.timeout = 6.0
	add_child(_http)
	_http.request_completed.connect(_on_version)
	_say("Zoeken naar een nieuwe versie...")
	if _http.request(_base + "versie.txt") != OK:
		_status("kon niet zoeken naar een update")
		_start_best()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.10, 0.18)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(520, 0)
	box.position = Vector2(-260, -60)
	add_child(box)
	var title := Label.new()
	title.text = "Lelievlet op de Kralingse Plas"
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_label)
	_bar = ProgressBar.new()
	_bar.visible = false
	box.add_child(_bar)


func _say(t: String) -> void:
	_label.text = t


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


## "dad8bec, 19-12 22:40" from res://version.txt, for the menu.
static func version_text() -> String:
	var v := _parse(_read("res://version.txt"))
	if v.is_empty():
		return "ontwikkelversie"
	var d := Time.get_datetime_dict_from_unix_time(int(v.time) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
	return "%s, %02d-%02d %02d:%02d" % [v.sha, d.day, d.month, d.hour, d.minute]


static func _parse(v: String) -> Dictionary:
	var p := v.strip_edges().split(" ", false)
	if p.size() < 3 or not p[0].is_valid_int():
		return {}
	return {"time": int(p[0]), "sha": p[1], "engine": p[2], "text": v.strip_edges()}


static func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _engine() -> String:
	var e := Engine.get_version_info()
	return "%d.%d" % [e.major, e.minor]


func _on_version(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_http.request_completed.disconnect(_on_version)
	var remote := _parse(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else {}
	if remote.is_empty():
		_status("geen verbinding met GitHub (fout %d, http %d)" % [result, code])
		_start_best()
		return
	if remote.engine != _engine():
		_status("nieuwe versie %s vraagt een nieuwe download" % remote.sha)
		_say("Er is een nieuwe versie die een nieuwe download nodig heeft:\ngithub.com/VictorJanssen05/Lelievlet-game/releases/latest\nNu start de versie die je hebt.")
		await get_tree().create_timer(4.0).timeout
		_start_best()
		return
	var best := _best_local()
	if remote.time <= best.time:
		_status("al de nieuwste versie (%s)" % remote.sha)
		_start_best()
		return
	_remote = remote.text
	_say("Nieuwe versie (%s) downloaden..." % remote.sha)
	_bar.visible = true
	_http.timeout = 120.0
	DirAccess.make_dir_recursive_absolute(SPEL_DIR)
	_http.download_file = _cache_pck() + ".tmp"
	_http.request_completed.connect(_on_pck)
	if _http.request(_base + "Lelievlet.pck") != OK:
		_start_best()


func _process(_dt: float) -> void:
	if _http != null and _bar != null and _bar.visible and _http.get_body_size() > 0:
		_bar.value = 100.0 * _http.get_downloaded_bytes() / _http.get_body_size()


func _on_pck(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	var tmp := _cache_pck() + ".tmp"
	var ok := result == HTTPRequest.RESULT_SUCCESS and code == 200 and FileAccess.file_exists(tmp) \
		and _http.get_downloaded_bytes() > 100000 and _http.get_downloaded_bytes() == _http.get_body_size()
	if ok:
		DirAccess.remove_absolute(_cache_pck())
		ok = DirAccess.rename_absolute(tmp, _cache_pck()) == OK
	if ok:
		var f := FileAccess.open(CACHE_VER, FileAccess.WRITE)
		f.store_string(_remote)
		f.close()
		_status("bijgewerkt naar %s" % _parse(_remote).get("sha", "?"))
	else:
		DirAccess.remove_absolute(tmp)
		_status("download mislukt (fout %d, http %d)" % [result, code])
	_start_best()


## Newest version we have: the one built into this exe, or the downloaded one.
func _best_local() -> Dictionary:
	var built := _parse(_read("res://version.txt"))
	if built.is_empty():
		built = {"time": 0}
	var cached := _parse(_read(CACHE_VER))
	if not cached.is_empty() and FileAccess.file_exists(_cache_pck()) and cached.engine == _engine() and cached.time > built.time:
		cached.cached = true
		return cached
	return built


func _start_best() -> void:
	var best := _best_local()
	if best.get("cached", false):
		_say("Starten...")
		var f := FileAccess.open(PENDING, FileAccess.WRITE)
		f.store_string(best.text)
		f.close()
		var exe := _spel_exe()
		if exe != "":
			var args := ["--", "--gestart"]
			args.append_array(OS.get_cmdline_user_args())
			if OS.create_process(exe, args) > 0:
				_status_append(" - gestart vanuit %s" % exe)
				get_tree().quit()
				return
		DirAccess.remove_absolute(PENDING)
		_status_append(" - kon de bijgewerkte versie niet starten")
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
		_say("Eenmalig klaarzetten...")
		if DirAccess.copy_absolute(src, dst) != OK:
			return ""
		if OS.get_name() != "Windows":
			FileAccess.set_unix_permissions(dst, 493)  # 0755
	return dst


static func _size(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f != null else -1


func _start_game() -> void:
	var tree := get_tree()
	var own_scene := scene_file_path   # de opstarter zelf; elke andere scène (menu of spel) = gestart
	tree.change_scene_to_file(GAME_SCENE)
	# draait het spel na een paar seconden echt? Dan is deze versie goed en mag de vlag weg
	tree.create_timer(5.0).timeout.connect(func() -> void:
		if tree.current_scene != null and tree.current_scene.scene_file_path != own_scene and FileAccess.file_exists(PENDING):
			DirAccess.remove_absolute(PENDING))
