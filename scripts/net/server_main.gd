extends Node
## Begin van het serverprogramma: hetzelfde spel, gestart met `--headless -- --server`. De opstarter
## (scripts/launcher/launcher.gd) komt dan hier uit. Nu gebruikt "Spel openzetten" dit; straks ook de losse
## server met eigen installer (zie MULTIPLAYER.md).
##
##   --server              dit is een server
##   --config=pad.json     instellingen uit een bestand (zelfde namen als NetServer.inst)
##   --naam=  --poort=  --max=  --wind=0..4  --sleutel=   los in te stellen, gaat voor het bestand
##   --wifi                stopt vanzelf als de host weg is

var server: NetServer


static func gevraagd() -> bool:
	return "--server" in OS.get_cmdline_user_args()


static func lees_instellingen(args: PackedStringArray) -> Dictionary:
	var uit := {}
	for a in args:
		if a.begins_with("--config="):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(a.substr(9)))
			if d is Dictionary:
				for k in ["naam", "sleutel"]:
					if d.has(k):
						uit[k] = str(d[k])
				for k in ["poort", "max", "wind"]:
					if d.has(k):
						uit[k] = int(d[k])
				if d.has("vindbaar"):
					uit["vindbaar"] = bool(d["vindbaar"])
			else:
				printerr("Server: kan het instelbestand niet lezen: ", a.substr(9))
	for a in args:
		var w := a.get_slice("=", 1) if "=" in a else ""
		match a.get_slice("=", 0):
			"--naam": uit["naam"] = w.uri_decode()
			"--sleutel": uit["sleutel"] = w
			"--poort": uit["poort"] = int(w)
			"--max": uit["max"] = int(w)
			"--wind": uit["wind"] = int(w)
			"--wifi": uit["stop_zonder_beheerder"] = true
	if uit.has("naam"):
		uit["naam"] = NetProtocol.nette_naam(uit["naam"])
	return uit


func _ready() -> void:
	Engine.max_fps = 120   # vaker kijken heeft geen zin, en scheelt stroom
	server = NetServer.new()
	add_child(server)
	server.gestopt.connect(func(reden: String) -> void:
		print("Server gestopt: ", reden)
		get_tree().quit())
	var fout := server.start(lees_instellingen(OS.get_cmdline_user_args()))
	if fout != OK:
		printerr("Server kan niet starten op UDP-poort %d (fout %d). Draait er al een?" % [int(server.inst["poort"]), fout])
		get_tree().quit(1)
		return
	print("Lelievlet-server '%s' (%s) draait op UDP-poort %d, plek voor %d" % [server.inst["naam"], NetProtocol.spelversie(), server.poort, int(server.inst["max"])])
