extends Node
## Begin van het serverprogramma: hetzelfde spel, gestart met `--headless -- --server`. De opstarter
## (scripts/launcher/launcher.gd) komt dan hier uit. Nu gebruikt "Spel openzetten" dit; straks ook de losse
## server met eigen installer (zie MULTIPLAYER.md).
##
##   --server              dit is een server
##   --config=pad.json     instellingen uit een bestand (zelfde namen als NetServer.inst)
##   --kaart=harderhaven   ander vaargebied (Kaart.LIJST)
##   --naam=  --poort=  --max=  --wind=0..4  --sleutel=   los in te stellen, gaat voor het bestand
##   --wifi                stopt vanzelf als de host weg is
##   --soort=vrij|race     race: de server telt vanzelf af en houdt de uitslag bij (NetRace)
##
## De losse server met installer (WP-8.5) gebruikt een map met instellingen en status (ServerMap):
##   --dienst              start de server en houdt hem aan de gang (ServerDienst)
##   --kind                de server zelf, gestart door de dienst
##   --map=pad             andere map dan C:\ProgramData\Lelievlet Server

var server: NetServer


static func gevraagd() -> bool:
	return "--server" in OS.get_cmdline_user_args()


static func lees_instellingen(args: PackedStringArray) -> Dictionary:
	var uit := {}
	for a in args:
		if a.begins_with("--config="):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(a.substr(9)))
			if d is Dictionary:
				for k in ["naam", "sleutel", "kaart"]:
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
			"--kaart": uit["kaart"] = Kaart.geldig(w)
			"--wifi": uit["stop_zonder_beheerder"] = true
			"--soort": uit["soort"] = w
	if uit.has("naam"):
		uit["naam"] = NetProtocol.nette_naam(uit["naam"])
	return uit


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--dienst" in args:
		add_child(ServerDienst.new())
		return
	Engine.max_fps = 120   # vaker kijken heeft geen zin, en scheelt stroom
	NetVletten.pad = "user://vletten_server.dat"
	server = NetServer.new()
	add_child(server)
	if "--kind" in args:
		_begin_los()
		return
	server.gestopt.connect(func(reden: String) -> void:
		print("Server gestopt: ", reden)
		get_tree().quit())
	var fout := server.start(lees_instellingen(args))
	if fout != OK:
		printerr("Server kan niet starten op UDP-poort %d (fout %d). Draait er al een?" % [int(server.inst["poort"]), fout])
		get_tree().quit(1)
		return
	print("Lelievlet-server '%s' (%s) draait op UDP-poort %d, plek voor %d" % [server.inst["naam"], NetProtocol.spelversie(), server.poort, int(server.inst["max"])])


# ---------------------------------------------------------------- losse server: instellingen volgen, status schrijven

var map: ServerMap
var updater: ServerUpdater
var router: ServerRouter
var web: BeheerWeb
var _inst := {}
var _draait := false
var _fout := ""
var _teller := 0
var _acc := 1.0
var _hart := ""
var _hart_stil := 0.0


func _begin_los() -> void:
	map = ServerMap.new()
	updater = ServerUpdater.new()
	add_child(updater)
	updater.setup(map)
	server.gestopt.connect(func(_r: String) -> void: _draait = false)
	server.andere_versie.connect(updater.kijk_snel)
	router = ServerRouter.new()
	add_child(router)
	web = BeheerWeb.new()
	add_child(web)
	web.setup(server, map)


func _process(dt: float) -> void:
	if map == null:
		return
	_acc += dt
	if _acc < 1.0:
		return
	var s := _acc
	_acc = 0.0
	_volg_instellingen()
	var leeg := server.spelers.is_empty() and server.kamers.values().all(func(k: NetServer) -> bool: return k.spelers.is_empty())
	Engine.max_fps = 20 if leeg else 120   # niemand: bijna geen stroom
	_teller += 1
	_schrijf_status()
	if updater.gereed and leeg:
		map.log_regel("Stoppen om bij te werken")
		server.stop()
		get_tree().quit()
		return
	# dienst weg? dan horen wij er ook niet meer te zijn, anders houden we de poort bezet
	var h := map.lees_tekst("hartslag.txt")
	_hart_stil = 0.0 if h != _hart else _hart_stil + s
	_hart = h
	if _hart_stil > 30.0:
		map.log_regel("De dienst is weg, de server stopt")
		server.stop()
		get_tree().quit()


func _volg_instellingen() -> void:
	var n := map.instellingen(_inst)
	if _draait and (not n["aan"] or n["poort"] != _inst["poort"] or n["vindbaar"] != _inst["vindbaar"]):
		server.stop()
		map.log_regel("Server uitgezet" if not n["aan"] else "Server start opnieuw met andere instellingen")
	if n["aan"] and not _draait:
		var i := n.duplicate()
		i["wind_van"] = deg_to_rad(float(n["wind_van"]))
		i["los"] = true
		i["kamers"] = NetProtocol.KAMERS if n["eigen_spellen"] else 0   # spelers mogen hier eigen spellen openen (race of vrij zeilen)
		_draait = server.start(i) == OK
		if _draait:
			server.open_kaarten()
			web.daden.open_vaste_spellen()
		var f := "" if _draait else "UDP-poort %d is bezet. Draait er al een server op deze computer?" % n["poort"]
		if f != _fout or _draait:
			map.log_regel("Server staat aan op UDP-poort %d, versie %s" % [n["poort"], NetProtocol.spelversie()] if _draait else f)
		_fout = f
	elif _draait:
		server.inst["naam"] = n["naam"]
		server.inst["max"] = n["max"]
		server.inst["kamers"] = NetProtocol.KAMERS if n["eigen_spellen"] else 0
		if n["wind"] != _inst["wind"] or n["wind_van"] != _inst["wind_van"]:
			server.zet_wind(n["wind"], deg_to_rad(float(n["wind_van"])))
	if not n["aan"]:
		_fout = ""
	_inst = n
	var p: Array[int] = [int(n["poort"])]
	for k in NetProtocol.KAMERS:
		p.append(int(n["poort"]) + 1 + k)
	p.append_array(NetProtocol.ZOEK_POORTEN)
	router.poorten = p if n["aan"] else ([] as Array[int])


func _schrijf_status() -> void:
	map.schrijf("status.json", {"teller": _teller, "aan": _draait, "fout": _fout, "naam": _inst["naam"], "poort": _inst["poort"],
		"spelers": server.spelers.values().map(func(p: Dictionary) -> String: return p["naam"]) if _draait else [], "max": _inst["max"],
		"kamers": server.kamers.values().map(func(k: NetServer) -> String: return "%s (%s, %d)" % [k.inst["naam"], k.inst["soort"], k.spelers.size()]) if _draait else [],
		"adressen": NetProtocol.eigen_adressen(), "tailscale": NetProtocol.tailscale_adres(), "versie": Launcher.version_text(), "update": updater.tekst,
		"internet": router.adres, "router": router.tekst, "beheer": web.poort})
