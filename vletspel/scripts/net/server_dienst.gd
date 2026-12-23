class_name ServerDienst
extends Node
## De dienst van de losse server (WP-8.5): start de server en houdt hem aan de gang. Crasht of hangt hij, dan
## start hij opnieuw. Staat er een nieuwere versie klaar, dan start hij die, en bij pech weer de oude.
## Windows start dit bij het aanzetten van de computer (taak "Lelievlet Server", zie server/).

const KORT := 20.0             # s; heeft de server niet minstens zo lang gewerkt, dan telt het als mislukt
const HANGT := 45.0            # s zonder verandering in status.json

var map: ServerMap
var pid := 0
var _uit_update := false
var _draait := 0.0
var _mislukt := 0
var _wacht := 0.0
var _hart := 0
var _acc := 0.0
var _teller := -1
var _stil := 0.0


func _ready() -> void:
	Engine.max_fps = 10
	map = ServerMap.new()
	map.log_regel("Dienst gestart, versie " + NetProtocol.spelversie())


func _process(dt: float) -> void:
	_acc += dt
	if _acc < 1.0:
		return
	var s := _acc
	_acc = 0.0
	_hart += 1
	map.schrijf_tekst("hartslag.txt", str(_hart))
	if pid == 0:
		_wacht -= s
		if _wacht <= 0.0:
			_start()
		return
	if not OS.is_process_running(pid):
		_gestopt()
		return
	var t := int(map.lees("status.json").get("teller", -1))
	if t != _teller:   # alleen tellen als hij echt werkt, niet als hij hangt
		_draait += s
		_stil = 0.0
	else:
		_stil += s
	_teller = t
	if _stil > HANGT:
		map.log_regel("De server reageert niet meer en wordt opnieuw gestart")
		OS.kill(pid)
		_stil = 0.0


func _start() -> void:
	_zet_update_klaar()
	var exe := OS.get_executable_path()
	_uit_update = false
	if _update_is_nieuwer():
		var kopie := _update_exe()
		if kopie != "":
			exe = kopie
			_uit_update = true
	var args := ["--headless"]
	if not OS.has_feature("template"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	args.append_array(["--", "--server", "--kind", "--map=" + map.pad])
	pid = maxi(0, OS.create_process(exe, args))
	_draait = 0.0
	_stil = 0.0
	_teller = int(map.lees("status.json").get("teller", -1))
	if pid == 0:
		_gestopt()


func _gestopt() -> void:
	pid = 0
	if _draait >= KORT:
		_mislukt = 0
		_wacht = 0.0
		return
	if not _nieuw().is_empty():   # gestopt om bij te werken
		_wacht = 0.0
		return
	_mislukt += 1
	_wacht = minf(60.0, 3.0 * _mislukt)
	map.log_regel("De server kwam niet goed op gang (%d keer)" % _mislukt)
	if _uit_update and _mislukt >= 2:
		map.log_regel("De bijgewerkte versie werkt hier niet; terug naar de geïnstalleerde versie")
		map.schrijf_tekst("update/kapot.txt", map.lees_tekst("update/versie.txt"))
		DirAccess.remove_absolute(map.bestand("update/versie.txt"))
		DirAccess.remove_absolute(_update_pck())
		_mislukt = 0


func _nieuw() -> Dictionary:
	return Launcher._parse(map.lees_tekst("update/nieuw.txt"))


## nieuw.pck -> de pck die naast de kopie van het programma hoort. Kan pas als de oude server gestopt is.
func _zet_update_klaar() -> void:
	var n := _nieuw()
	if n.is_empty():
		return
	DirAccess.remove_absolute(map.bestand("update/versie.txt"))
	DirAccess.remove_absolute(_update_pck())
	if DirAccess.rename_absolute(map.bestand("update/nieuw.pck"), _update_pck()) == OK:
		map.schrijf_tekst("update/versie.txt", n["text"])
		map.log_regel("Bijgewerkt naar versie " + str(n["naam"]))
	DirAccess.remove_absolute(map.bestand("update/nieuw.txt"))


func _update_pck() -> String:
	return map.bestand("update/" + OS.get_executable_path().get_file().get_basename() + ".pck")


func _update_is_nieuwer() -> bool:
	var u := Launcher._parse(map.lees_tekst("update/versie.txt"))
	var hier := Launcher._parse(Launcher._read("res://version.txt"))
	return not u.is_empty() and not hier.is_empty() and u["time"] > hier["time"] and u["engine"] == hier["engine"] and FileAccess.file_exists(_update_pck())


func _update_exe() -> String:
	var van := OS.get_executable_path()
	var naar := map.bestand("update/" + van.get_file())
	if Launcher._size(naar) != Launcher._size(van) and DirAccess.copy_absolute(van, naar) != OK:
		map.log_regel("Kon het programma niet naast de update zetten")
		return ""
	if OS.get_name() != "Windows":
		FileAccess.set_unix_permissions(naar, 493)   # 0755
	return naar
