class_name NetServer
extends Node
## De server (WP-8.1). Rekent alle boten uit (NetWereld), luistert naar de bediening van de spelers en stuurt
## 20 keer per seconde de standen rond. Weet niets van beeld: dezelfde server draait op de achtergrond bij wie
## een wifi-spel openzet, en straks los op een eigen computer.
##
## instellingen: naam, poort, max, wind (0..4), wind_van (rad), sleutel (wie die meestuurt is beheerder en mag
## de wind veranderen; leeg = niemand), stop_zonder_beheerder (wifi-spel: weg als de beheerder weg is), vindbaar.

signal gestopt(reden: String)
signal andere_versie               # er klopte iemand aan met een andere versie van het spel

const MAX_PER_S := 240          # berichten per speler per seconde
const HALLO_BINNEN := 5000      # ms
const BEHEERDER_BINNEN := 60000 # ms

var wereld: NetWereld
var inst := {"naam": "Spel", "poort": NetProtocol.POORT, "max": NetProtocol.MAX_SPELERS, "wind": 2, "wind_van": deg_to_rad(225.0),
	"sleutel": "", "stop_zonder_beheerder": false, "vindbaar": true, "los": false}
var poort := 0
var spelers := {}               # id -> {naam, look, plek}
var _bekend := {}               # id -> {sinds, aantal, venster, beheerder}
var _enet: ENetMultiplayerPeer = null
## Wie er wegging: pas na poll() afhandelen, want de verbinding sluiten tijdens poll() laat Godot crashen.
var _vertrokken: Array[int] = []
var _zoek: PacketPeerUDP = null
var _id := ""
var _acc := 0.0
var _vorige_us := 0
var _begin := 0
var _opgeruimd := 0
var _beheerder_gezien := false
## Proef: het netwerk slechter maken (zie NetLijn). Null = gewoon.
var lijn: NetLijn = null


func start(instellingen: Dictionary = {}) -> Error:
	inst.merge(instellingen, true)
	spelers.clear()
	_bekend.clear()
	_vertrokken.clear()
	_acc = 0.0
	inst["max"] = clampi(int(inst["max"]), 1, NetProtocol.MAX_SPELERS)
	wereld = NetWereld.new()
	wereld.windstand = clampi(int(inst["wind"]), 0, NetWereld.WINDKRACHT.size() - 1)
	NetWereld.zet_wind(wereld.env, wereld.lake, wereld.windstand, float(inst["wind_van"]))
	_enet = ENetMultiplayerPeer.new()
	var fout := _enet.create_server(int(inst["poort"]), int(inst["max"]) + 2, 2)
	if fout != OK:
		_enet = null
		return fout
	poort = int(inst["poort"])
	_enet.peer_connected.connect(_verbonden)
	_enet.peer_disconnected.connect(func(id: int) -> void: _vertrokken.append(id))
	_id = "%08x" % randi()
	if bool(inst["vindbaar"]):
		for p: int in NetProtocol.ZOEK_POORTEN:
			_zoek = PacketPeerUDP.new()
			if _zoek.bind(p, "0.0.0.0") == OK:
				break
			_zoek = null
	_begin = Time.get_ticks_msec()
	_vorige_us = Time.get_ticks_usec()
	return OK


func stop(reden := "gestopt") -> void:
	if _enet == null:
		return
	_enet.close()
	_enet = null
	if _zoek != null:
		_zoek.close()
		_zoek = null
	spelers.clear()
	_bekend.clear()
	gestopt.emit(reden)


func _process(_dt: float) -> void:
	if _enet == null:
		return
	# eigen klok: de server moet op echte tijd lopen, ook als een beeldje lang duurde
	var nu := Time.get_ticks_usec()
	_acc = minf(_acc + (nu - _vorige_us) / 1e6, 0.25)
	_vorige_us = nu
	lees_berichten()
	if nu - _opgeruimd > 1000000 and _enet != null:
		_opgeruimd = nu
		_opruimen()
	if spelers.is_empty():   # niemand op het water: niets te rekenen
		_acc = 0.0
	while _acc >= NetProtocol.TIK and _enet != null:
		_acc -= NetProtocol.TIK
		reken()


## Eén rekenstap, en elke derde stap de standen versturen.
func reken() -> void:
	wereld.stap()
	if wereld.tik % NetProtocol.STAND_ELKE == 0 and not spelers.is_empty():
		var b := wereld.pak_standen()
		for id: int in spelers:
			_stuur(id, b, false)


func lees_berichten() -> void:
	_enet.poll()
	while not _vertrokken.is_empty():
		_weg(_vertrokken.pop_front())
	while _enet != null and _enet.get_available_packet_count() > 0:
		var van := _enet.get_packet_peer()
		var b := _enet.get_packet()
		if lijn != null:
			lijn.leg_in(van, b)
		else:
			_bericht(van, b)
	if lijn != null:
		for x: Array in lijn.haal_uit():
			_bericht(x[0], x[1])
	while _zoek != null and _zoek.get_available_packet_count() > 0:
		if _zoek.get_packet().get_string_from_utf8() == NetProtocol.ZOEK_VRAAG:
			_zoek.set_dest_address(_zoek.get_packet_ip(), _zoek.get_packet_port())
			_zoek.put_packet(JSON.stringify({"lelievlet": NetProtocol.VERSIE, "id": _id, "naam": inst["naam"], "poort": poort,
				"spelers": spelers.size(), "max": inst["max"], "versie": NetProtocol.spelversie()}).to_utf8_buffer())


func _stuur(id: int, b: PackedByteArray, vast := true) -> void:
	if _enet == null or not _bekend.has(id):
		return
	_enet.set_target_peer(id)
	_enet.transfer_channel = NetProtocol.KANAAL_VAST if vast else NetProtocol.KANAAL_SNEL
	_enet.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if vast else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	_enet.put_packet(b)


func _allen(b: PackedByteArray) -> void:
	for id: int in spelers:
		_stuur(id, b)


func _verbonden(id: int) -> void:
	_bekend[id] = {"sinds": Time.get_ticks_msec(), "aantal": 0, "venster": 0, "beheerder": false}
	# ruim: een trage laptop staat tijdens het laden van de plas tientallen seconden stil
	_enet.get_peer(id).set_timeout(32, 30000, 60000)


func _weg(id: int) -> void:
	var was: Dictionary = _bekend.get(id, {})
	_bekend.erase(id)
	if spelers.has(id):
		spelers.erase(id)
		wereld.weg(id)
		_allen(NetProtocol.pak(NetProtocol.SPELERS, {"spelers": spelers}))
		if spelers.is_empty():
			wereld.klok_terug()
	if bool(was.get("beheerder", false)) and bool(inst["stop_zonder_beheerder"]):
		stop("de host is gestopt")


func _weiger(id: int, reden: String) -> void:
	_stuur(id, NetProtocol.pak(NetProtocol.WEIGER, {"reden": reden}))
	if _bekend.has(id):
		_bekend[id]["sinds"] = Time.get_ticks_msec() - HALLO_BINNEN + 1000   # over een seconde dicht, dan is de reden aangekomen
		_bekend[id]["geweigerd"] = true


func _opruimen() -> void:
	var nu := Time.get_ticks_msec()
	for id: int in _bekend.keys():
		if not spelers.has(id) and nu - int(_bekend[id]["sinds"]) > HALLO_BINNEN:
			_enet.disconnect_peer(id)
	if bool(inst["stop_zonder_beheerder"]) and not _beheerder_gezien and nu - _begin > BEHEERDER_BINNEN:
		stop("de host kwam niet")


func _bericht(id: int, b: PackedByteArray) -> void:
	if not _bekend.has(id) or b.is_empty() or b.size() > NetProtocol.MAX_BERICHT or _bekend[id].get("geweigerd", false):
		return
	var k: Dictionary = _bekend[id]
	var sec := int(Time.get_ticks_msec() / 1000.0)
	if int(k["venster"]) != sec:
		k["venster"] = sec
		k["aantal"] = 0
	k["aantal"] += 1
	if int(k["aantal"]) > MAX_PER_S:
		return
	match b[0]:
		NetProtocol.HALLO:
			if not spelers.has(id):
				_hallo(id, NetProtocol.lees(b))
		NetProtocol.INVOER:
			if spelers.has(id):
				_invoer(id, b)
		NetProtocol.OPDRACHT:
			if spelers.has(id):
				_opdracht(id, NetProtocol.lees(b))


func _hallo(id: int, d: Dictionary) -> void:
	if int(d.get("protocol", -1)) != NetProtocol.VERSIE or str(d.get("versie", "")) != NetProtocol.spelversie():
		andere_versie.emit()
		_weiger(id, "De server heeft een andere versie van het spel. Start je spel opnieuw met internet aan en probeer het over een paar minuten nog eens; de server werkt zichzelf ook bij." if bool(inst["los"])
			else "Jullie hebben niet dezelfde versie van het spel. Start het spel bij allebei opnieuw met internet aan, dan werkt het zichzelf bij.")
		return
	if spelers.size() >= int(inst["max"]):
		_weiger(id, "Dit spel is vol (%d zeilers)." % int(inst["max"]))
		return
	var naam := NetProtocol.nette_naam(d.get("naam", ""))
	var bezet := spelers.values().map(func(s: Dictionary) -> String: return s["naam"])
	var basis := naam
	var n := 2
	while naam in bezet:
		naam = "%s %d" % [basis, n]
		n += 1
	var look: Variant = d.get("look", {})
	if not (look is Dictionary) or var_to_bytes(look).size() > 1024:
		look = {}
	if str(inst["sleutel"]) != "" and str(d.get("sleutel", "")) == str(inst["sleutel"]):
		_bekend[id]["beheerder"] = true
		_beheerder_gezien = true
	wereld.nieuwe_boot(id)
	spelers[id] = {"naam": naam, "look": look, "plek": wereld.boten[id]["plek"]}
	_stuur(id, NetProtocol.pak(NetProtocol.WELKOM, {"id": id, "tik": wereld.tik, "naam": inst["naam"], "wind": wereld.wind(),
		"beheerder": _bekend[id]["beheerder"], "spelers": spelers}))
	_allen(NetProtocol.pak(NetProtocol.SPELERS, {"spelers": spelers}))


## [soort][eerste tik u32][aantal u8][aantal x bediening]: elk bericht herhaalt de vorige paar stappen, dus
## één weggevallen bericht merk je niet.
func _invoer(id: int, b: PackedByteArray) -> void:
	if b.size() < 6:
		return
	var eerste := b.decode_u32(1)
	var n := b.decode_u8(5)
	if n > 16 or b.size() != 6 + n * NetProtocol.INVOER_BYTES:
		return
	for i in n:
		var o := 6 + i * NetProtocol.INVOER_BYTES
		wereld.invoer(id, eerste + i, b.slice(o, o + NetProtocol.INVOER_BYTES))


func _opdracht(id: int, d: Dictionary) -> void:
	match str(d.get("doe", "")):
		"reset":
			wereld.reset(id)
		"wind":
			var van: Variant = d.get("van", 0.0)
			if bool(_bekend[id]["beheerder"]) and (van is float or van is int) and is_finite(float(van)) and d.get("stand") is int:
				zet_wind(int(d["stand"]), float(van))


func zet_wind(stand: int, van: float) -> void:
	_allen(NetProtocol.pak(NetProtocol.WIND, wereld.plan_wind(stand, van)))
	if spelers.is_empty():
		wereld.klok_terug()   # de klok staat stil, dus meteen instellen


# ---------------------------------------------------------------- op de achtergrond starten (Spel openzetten)

## Eerste vrije spelpoort, voor als er op deze computer al een server draait.
static func vrije_poort() -> int:
	for p in range(NetProtocol.POORT, NetProtocol.POORT + 10):
		var u := PacketPeerUDP.new()
		var ok := u.bind(p) == OK
		u.close()
		if ok:
			return p
	return NetProtocol.POORT


## De server is hetzelfde programma, nog een keer gestart zonder beeld. Geeft het procesnummer (0 = mislukt).
static func start_proces(naam: String, poort: int, sleutel: String, wind: int) -> int:
	var args := ["--headless"]
	if not OS.has_feature("template"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	args.append_array(["--", "--server", "--wifi", "--naam=" + naam.uri_encode(), "--poort=%d" % poort, "--sleutel=" + sleutel, "--wind=%d" % wind])
	return maxi(0, OS.create_process(OS.get_executable_path(), args))
