class_name NetServer
extends Node
## De server (WP-8.1). Rekent alle boten uit (NetWereld), luistert naar de bediening van de spelers en stuurt
## 20 keer per seconde de standen rond. Weet niets van beeld: dezelfde server draait op de achtergrond bij wie
## een wifi-spel openzet, en straks los op een eigen computer.
##
## instellingen: naam, poort, max, wind (0..4), wind_van (rad), sleutel (wie die meestuurt is beheerder en mag
## de wind veranderen; leeg = niemand), stop_zonder_beheerder (wifi-spel: weg als de beheerder weg is), vindbaar.
## soort: "vrij" of "race" (NetRace). kamers: hoeveel eigen spellen spelers hier mogen openen (de losse server: 8);
## die draaien als eigen NetServer in hetzelfde programma, op poort+1 .. poort+kamers. stop_als_leeg: een eigen
## spel stopt als er een minuut niemand meer in zit.

signal gestopt(reden: String)
signal andere_versie               # er klopte iemand aan met een andere versie van het spel

const MAX_PER_S := 240          # berichten per speler per seconde
const HALLO_BINNEN := 5000      # ms
const BEHEERDER_BINNEN := 60000 # ms
const LEEG_STOP := 60000        # ms: zo lang leeg, dan stopt een eigen spel
const EERSTE_BINNEN := 90000    # ms: zo lang na het openen mag het duren voor de eerste binnen is
const MAAK_PER_IP := 10000      # ms tussen twee nieuwe spellen van hetzelfde adres

const ZEILER := "Zeiler"          # zo heet je zolang je bijnaam niet mag

var wereld: NetWereld
var inst := {"naam": "Spel", "poort": NetProtocol.POORT, "max": NetProtocol.MAX_SPELERS, "wind": 2, "wind_van": deg_to_rad(225.0),
	"sleutel": "", "stop_zonder_beheerder": false, "vindbaar": true, "los": false, "soort": "vrij", "kamers": 0, "stop_als_leeg": false, "race": {}, "kaart": Kaart.PLAS, "vast": false}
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
var race: NetRace = null        # alleen bij soort "race"
var kamers := {}                # poort -> NetServer: eigen spellen van spelers
var _gemaakt := {}              # ip -> tijd (ms) van het laatste nieuwe spel
var _oefen_nr := 0              # volgorde bij de oefenpontons
var _eerste := true             # nog niemand binnen geweest
var _leeg_sinds := -1           # ms sinds wanneer er niemand in zit; -1 = er zit iemand in
var leeg_stop_ms := LEEG_STOP   # een proef zet dit korter
## Voor de beheerpagina (BeheerDaden). Alles hiervan staat alleen in het geheugen en is weg als de server herstart.
static var geblokkeerd := {}    # ip -> {naam, tot (ms)}
static var vaste_namen := {}    # "ip|naam die hij opgaf" -> naam die de beheerder hem gaf
static var logboek: Array = []  # [tijd "uu:mm", spel, wat er gebeurde], nieuwste achteraan
## Proef: het netwerk slechter maken (zie NetLijn). Null = gewoon.
var lijn: NetLijn = null


func start(instellingen: Dictionary = {}) -> Error:
	inst.merge(instellingen, true)
	spelers.clear()
	_bekend.clear()
	_vertrokken.clear()
	_acc = 0.0
	inst["max"] = clampi(int(inst["max"]), 1, NetProtocol.MAX_SPELERS)
	if not str(inst["soort"]) in NetProtocol.SOORTEN:
		inst["soort"] = "vrij"
	race = NetRace.new() if inst["soort"] == "race" else null
	inst["kaart"] = Kaart.PLAS if race != null else Kaart.geldig(inst["kaart"])      # wedstrijdbanen zijn er alleen op de plas
	wereld = NetWereld.new(inst["kaart"])
	wereld.windstand = clampi(int(inst["wind"]), 0, NetWereld.WINDKRACHT.size() - 1)
	if race != null:
		# Wedstrijd: overal dezelfde wind (geen vlagen, luwte of winddraaiing). Hoe hard, kiest de host.
		wereld.env.gust_enabled = false
		wereld.thor_uit()
	NetWereld.zet_wind(wereld.env, wereld.lake, wereld.windstand, float(inst["wind_van"]))
	if race != null:
		race.stel_in(inst["race"])
		race.leg_uit(wereld)
	_enet = ENetMultiplayerPeer.new()
	var fout := _enet.create_server(int(inst["poort"]), int(inst["max"]) + 2, 2)
	if fout != OK:
		_enet = null
		return fout
	poort = int(inst["poort"])
	_enet.peer_connected.connect(_verbonden)
	_enet.peer_disconnected.connect(func(id: int) -> void:
		_vertrokken.append(id)
		if _bekend.has(id):
			_bekend[id]["weg"] = true)   # al weg: niets meer naartoe sturen
	_id = "%08x" % randi()
	if bool(inst["vindbaar"]):
		for p: int in NetProtocol.ZOEK_POORTEN:
			_zoek = PacketPeerUDP.new()
			if _zoek.bind(p, "0.0.0.0") == OK:
				break
			_zoek = null
	_begin = NetProtocol.nu_ms()
	_leeg_sinds = _begin
	_eerste = true
	_vorige_us = NetProtocol.nu_us()
	return OK


func stop(reden := "gestopt") -> void:
	if _enet == null:
		return
	_enet.close()
	_enet = null
	if _zoek != null:
		_zoek.close()
		_zoek = null
	for k: NetServer in kamers.values():
		k.stop("de server stopt")
	spelers.clear()
	_bekend.clear()
	gestopt.emit(reden)


func _process(_dt: float) -> void:
	if _enet == null:
		return
	# eigen klok: de server moet op echte tijd lopen, ook als een beeldje lang duurde
	var nu := NetProtocol.nu_us()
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
	if race != null:
		race.stap(wereld, spelers)
		if race.anders:
			race.anders = false
			_allen(NetProtocol.pak(NetProtocol.RACE, race.bericht()))
	if wereld.tik % NetProtocol.STAND_ELKE == 0 and not spelers.is_empty():
		var b := wereld.pak_standen()
		var los := wereld.pak_los()
		for id: int in spelers:
			_stuur(id, b, false)
			_stuur(id, los, false)
	_bezorg()
	if wereld.haven.anders and not spelers.is_empty():
		wereld.haven.anders = false
		_allen(NetProtocol.pak(NetProtocol.VLOOT, wereld.haven.bericht(wereld.boten, wereld.tik)))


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
		var vraag := _zoek.get_packet()
		if vraag.size() > 512:
			continue
		var t := vraag.get_string_from_utf8()
		_zoek.set_dest_address(_zoek.get_packet_ip(), _zoek.get_packet_port())
		if t == NetProtocol.ZOEK_VRAAG:
			_zoek.put_packet(JSON.stringify(_wie_ben_ik()).to_utf8_buffer())
		elif t.begins_with(NetProtocol.MAAK_VRAAG):
			_zoek.put_packet(JSON.stringify(_maak_kamer(_zoek.get_packet_ip(), t.substr(NetProtocol.MAAK_VRAAG.length()))).to_utf8_buffer())


## Antwoord op "wie is er?": dit spel en de eigen spellen die erin draaien.
func _wie_ben_ik() -> Dictionary:
	var k := []
	for p: int in kamers:
		var s: NetServer = kamers[p]
		k.append({"poort": p, "naam": s.inst["naam"], "soort": s.inst["soort"], "kaart": s.inst["kaart"], "spelers": s.spelers.size(), "max": s.inst["max"], "vast": s.inst["vast"]})
	return {"lelievlet": NetProtocol.VERSIE, "id": _id, "naam": inst["naam"], "poort": poort, "soort": inst["soort"], "kaart": inst["kaart"],
		"spelers": spelers.size(), "max": inst["max"], "versie": NetProtocol.spelversie(), "kamers": k,
		"kan_maken": int(inst["kamers"]) > kamers.size(), "vast": inst["vast"]}


## Een speler opent een eigen spel. Antwoord: {"lelievlet", "gemaakt": poort} of {"lelievlet", "fout": reden}.
func _maak_kamer(ip: String, json: String) -> Dictionary:
	var uit := {"lelievlet": NetProtocol.VERSIE, "id": _id}
	var j := JSON.new()
	if int(inst["kamers"]) <= 0 or j.parse(json) != OK or not (j.data is Dictionary):
		uit["fout"] = "Op deze server kun je geen eigen spel openen."
		return uit
	var d: Dictionary = j.data
	if str(d.get("versie", "")) != NetProtocol.spelversie():
		uit["fout"] = "De server heeft een andere versie van het spel. Probeer het over een paar minuten nog eens."
		return uit
	var nu := NetProtocol.nu_ms()
	if blok_minuten(ip) > 0:
		uit["fout"] = GEBLOKKEERD % blok_minuten(ip)
		return uit
	if nu - int(_gemaakt.get(ip, -MAAK_PER_IP)) < MAAK_PER_IP:
		uit["fout"] = "Even wachten, je hebt net al een spel geopend."
		return uit
	if kamers.size() >= mini(int(inst["kamers"]), NetProtocol.KAMERS):
		uit["fout"] = "Alle %d eigen spellen op deze server zijn bezet. Doe mee met een ander spel of probeer het later." % kamers.size()
		return uit
	var soort := str(d.get("soort", "vrij"))
	if not soort in NetProtocol.SOORTEN:
		soort = "vrij"
	var naam := NetProtocol.nette_naam(d.get("naam", ""))
	if NaamFilter.ongepast(naam) or NaamFilter.onzin(naam):      # iedereen ziet deze naam in de lijst
		naam = "Race" if soort == "race" else "Vrij zeilen"
	var stand: int = int(d["wind"]) if d.get("wind") is float else (NetWereld.RACE_WINDSTAND if soort == "race" else wereld.windstand)
	var van: float = float(d["wind_van"]) if d.get("wind_van") is float and is_finite(d["wind_van"]) else wereld.env.wind_base_from
	var k := open_kamer({"naam": naam, "wind": stand, "wind_van": van, "soort": soort, "race": d["race"] if d.get("race") is Dictionary else {}, "kaart": Kaart.geldig(d.get("kaart"))})
	if k == null:
		uit["fout"] = "Het spel kon niet worden geopend."
		return uit
	_gemaakt[ip] = nu
	uit["gemaakt"] = k.poort
	uit["sleutel"] = k.inst["sleutel"]
	return uit


## Voor elk vaargebied dat het hoofdspel niet heeft een spel dat altijd open is. In het menu kies je dan tussen de Kralingse
## Plas en de Scouting Zeilschool, elk met een eigen server (LobbyUi).
func open_kaarten() -> void:
	inst["vast"] = true
	for k: String in Kaart.LIJST:
		if k != inst["kaart"]:
			open_kamer({"naam": NetProtocol.nette_naam(Kaart.LIJST[k]["server"]), "kaart": k, "wind": inst["wind"], "wind_van": inst["wind_van"], "stop_als_leeg": false, "vast": true})


## Een spel erbij, op de eerste vrije poort. Null = alles bezet of het lukt niet. Standaard stopt het als het leeg is.
func open_kamer(wat: Dictionary) -> NetServer:
	for p in range(poort + 1, poort + 1 + NetProtocol.KAMERS):
		if kamers.has(p):
			continue
		var k := NetServer.new()
		k.name = "Kamer%d" % p
		add_child(k)
		# wie het spel opent, is de host: met deze sleutel mag hij de wind en de race instellen
		if k.start({"poort": p, "max": NetProtocol.MAX_SPELERS, "sleutel": Crypto.new().generate_random_bytes(12).hex_encode(),
				"vindbaar": false, "stop_als_leeg": true, "los": inst["los"]}.merged(wat, true)) != OK:
			k.queue_free()
			return null
		kamers[p] = k
		k.gestopt.connect(func(_r: String) -> void:
			kamers.erase(p)
			k.queue_free())
		k.andere_versie.connect(func() -> void: andere_versie.emit())
		k.noteer("Spel geopend")
		return k
	return null


func _stuur(id: int, b: PackedByteArray, vast := true) -> void:
	if _enet == null or not _bekend.has(id) or _bekend[id].get("weg", false):
		return
	_enet.set_target_peer(id)
	_enet.transfer_channel = NetProtocol.KANAAL_VAST if vast else NetProtocol.KANAAL_SNEL
	_enet.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if vast else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	_enet.put_packet(b)


func _zeg(id: int, tekst: String) -> void:
	_stuur(id, NetProtocol.pak(NetProtocol.MELDING, {"tekst": tekst}))


## De berichten over persoonlijke vletten: -id = iedereen behalve die speler.
func _bezorg() -> void:
	for x: Array in wereld.vletten.post:
		var b := NetProtocol.pak(x[1], x[2])
		for id: int in ([x[0]] if x[0] > 0 else spelers.keys()):
			if id != -int(x[0]):
				_stuur(id, b)
	wereld.vletten.post.clear()


func _allen(b: PackedByteArray) -> void:
	for id: int in spelers:
		_stuur(id, b)


func _verbonden(id: int) -> void:
	_bekend[id] = {"sinds": NetProtocol.nu_ms(), "aantal": 0, "venster": 0, "beheerder": false}
	# ruim: een trage laptop staat tijdens het laden van de plas tientallen seconden stil
	_enet.get_peer(id).set_timeout(32, 30000, 60000)


func _weg(id: int) -> void:
	var was: Dictionary = _bekend.get(id, {})
	_bekend.erase(id)
	_speler_weg(id, was)
	if bool(was.get("beheerder", false)) and bool(inst["stop_zonder_beheerder"]):
		stop("de host is gestopt")


func _speler_weg(id: int, was: Dictionary) -> void:
	if spelers.has(id):
		if not was.get("weggestuurd", false):
			noteer("%s is weg" % spelers[id]["naam"])
		spelers.erase(id)
		wereld.weg(id)
		_bezorg()
		if race != null:
			race.weg(id)
			if bool(was.get("beheerder", false)):
				race.zelf_start = false      # niemand meer om op Start te drukken: dan gaat het vanzelf
		_allen(NetProtocol.pak(NetProtocol.SPELERS, {"spelers": spelers}))
		if spelers.is_empty():
			wereld.klok_terug()


# ---------------------------------------------------------------- beheer (BeheerDaden)

const GEBLOKKEERD := "De beheerder heeft je van deze server gehaald. Over %d minuten mag je weer meedoen."


## Voor de beheerpagina: wat er gebeurde. Alleen in het geheugen, nooit in een bestand.
func noteer(tekst: String) -> void:
	logboek.append([Time.get_time_string_from_system().left(5), inst["naam"], tekst])
	if logboek.size() > 100:
		logboek.pop_front()


static func blok_minuten(ip: String) -> int:
	return ceili(maxf(0.0, int(geblokkeerd.get(ip, {}).get("tot", 0)) - NetProtocol.nu_ms()) / 60000.0)


## Een speler een andere naam geven. Komt hij terug met zijn oude naam, dan krijgt hij weer deze.
func hernoem(id: int, wens: String) -> String:
	var naam := _vrije_naam(NetProtocol.nette_naam(wens), id)
	noteer("%s heet nu %s" % [spelers[id]["naam"], naam])
	vaste_namen["%s|%s" % [_bekend[id]["ip"], _bekend[id]["opgegeven"]]] = naam
	_bekend[id]["naam_vast"] = true
	spelers[id]["naam"] = naam
	if race != null:
		for u: Dictionary in race.uitslag:
			if int(u["id"]) == id:
				u["naam"] = naam
		race.anders = true
	_allen(NetProtocol.pak(NetProtocol.SPELERS, {"spelers": spelers}))
	_zeg(id, "De beheerder heeft je naam veranderd in %s." % naam)
	return naam


## Een speler van de server halen; met minuten > 0 mag dat apparaat er zo lang op geen enkel spel meer in.
func stuur_weg(id: int, minuten: int) -> void:
	var naam: String = spelers[id]["naam"]
	if minuten > 0:
		geblokkeerd[_bekend[id]["ip"]] = {"naam": naam, "tot": NetProtocol.nu_ms() + minuten * 60000}
	noteer("%s is weggestuurd%s" % [naam, " (%d minuten)" % minuten if minuten > 0 else ""])
	_bekend[id]["weggestuurd"] = true
	_speler_weg(id, _bekend[id])
	_weiger(id, GEBLOKKEERD % minuten if minuten > 0 else "De beheerder heeft je uit dit spel gehaald.")


## Twee keer dezelfde naam is verwarrend: de tweede krijgt een nummer.
func _vrije_naam(basis: String, behalve := 0) -> String:
	var bezet := spelers.keys().filter(func(i: int) -> bool: return i != behalve).map(func(i: int) -> String: return spelers[i]["naam"])
	var naam := basis
	var n := 2
	while naam in bezet:
		naam = "%s %d" % [basis, n]
		n += 1
	return naam


func _weiger(id: int, reden: String) -> void:
	_stuur(id, NetProtocol.pak(NetProtocol.WEIGER, {"reden": reden}))
	if _bekend.has(id):
		_bekend[id]["sinds"] = NetProtocol.nu_ms() - HALLO_BINNEN + 1000   # over een seconde dicht, dan is de reden aangekomen
		_bekend[id]["geweigerd"] = true


func _opruimen() -> void:
	var nu := NetProtocol.nu_ms()
	for id: int in _bekend.keys():
		if not spelers.has(id) and nu - int(_bekend[id]["sinds"]) > HALLO_BINNEN:
			_enet.disconnect_peer(id)
	if bool(inst["stop_zonder_beheerder"]) and not _beheerder_gezien and nu - _begin > BEHEERDER_BINNEN:
		stop("de host kwam niet")
		return
	if not spelers.is_empty():
		_leeg_sinds = -1
		_eerste = false
	elif _leeg_sinds < 0:
		_leeg_sinds = nu
	if bool(inst["stop_als_leeg"]) and _leeg_sinds >= 0 and nu - _leeg_sinds >= (EERSTE_BINNEN if _eerste else leeg_stop_ms):
		stop("leeg")


func _bericht(id: int, b: PackedByteArray) -> void:
	if not _bekend.has(id) or b.is_empty() or b.size() > NetProtocol.MAX_BERICHT or _bekend[id].get("geweigerd", false):
		return
	var k: Dictionary = _bekend[id]
	var sec := int(NetProtocol.nu_ms() / 1000.0)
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
		NetProtocol.LOPER:
			if spelers.has(id) and race == null:
				wereld.loper(id, NetProtocol.lees_loper(b))
		NetProtocol.AVONTUUR:
			if spelers.has(id) and b.size() == 1 + NetProtocol.AVONTUUR_BYTES:
				wereld.avontuur_van(id, NetProtocol.lees_avontuur(b, 1))
		NetProtocol.BALDUR:
			if spelers.has(id) and b.size() == 6 + NetProtocol.BALDUR_BYTES and b.decode_u8(5) < Bijboot.SOORTEN.size():
				wereld.motorboot_stand(id, Bijboot.SOORTEN[b.decode_u8(5)], NetProtocol.lees_baldur(b, 6), b.decode_u32(1))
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
	var ip := _enet.get_peer(id).get_remote_address()
	if blok_minuten(ip) > 0:
		_weiger(id, GEBLOKKEERD % blok_minuten(ip))
		return
	_ruim_oude_verbinding(d.get("pas"))
	var naam := NetProtocol.nette_naam(d.get("naam", ""))
	var vast := "%s|%s" % [ip, naam]
	_bekend[id].merge({"ip": ip, "opgegeven": naam, "naam_vast": vaste_namen.has(vast)})
	# het spel van de speler keurt zijn bijnaam ook, maar de server vertrouwt daar niet op; een naam van de beheerder gaat voor
	var naam_fout := "" if vaste_namen.has(vast) else NaamFilter.oordeel_speler(naam)
	naam = _vrije_naam(vaste_namen.get(vast, naam if naam_fout == "" else ZEILER))
	var look: Variant = d.get("look", {})
	if not (look is Dictionary) or var_to_bytes(look).size() > 1024:
		look = {}
	if str(inst["sleutel"]) != "" and str(d.get("sleutel", "")) == str(inst["sleutel"]):
		_bekend[id]["beheerder"] = true
		_beheerder_gezien = true
	# Until the first input this client may be compiling the world shaders.
	_enet.get_peer(id).set_timeout(32, 90000, 120000)
	_bekend[id]["laden"] = true
	var wens: Variant = d.get("boot", -1)
	var waarom := wereld.nieuwe_boot(id, wens if wens is int else -1, d.get("pas"))
	if race != null:
		race.erbij(wereld, id)
	else:
		wereld.leg_in_box(id)      # het laden duurt even: tot dan ligt zijn boot vast, met de zeilen omlaag
	spelers[id] = {"naam": naam, "look": look, "plek": wereld.boten[id]["plek"]}
	noteer("%s doet mee" % naam)
	_stuur(id, NetProtocol.pak(NetProtocol.WELKOM, {"id": id, "tik": wereld.tik, "naam": inst["naam"], "wind": wereld.wind(),
		"beheerder": _bekend[id]["beheerder"], "spelers": spelers, "soort": inst["soort"], "kaart": inst["kaart"],
		"sluizen": wereld.lake.route.schutten if wereld.lake.route != null else []}))
	_allen(NetProtocol.pak(NetProtocol.SPELERS, {"spelers": spelers}))
	wereld.vletten.alles_voor(id)
	if waarom != "":
		_zeg(id, waarom)
	if naam_fout != "":
		_zeg(id, "%s Je heet nu %s." % [naam_fout, naam])
	if race != null:
		_stuur(id, NetProtocol.pak(NetProtocol.RACE, race.bericht()))


## Er kwam een woord bij in het filter: kijk ook de bijnamen na. Een naam van de beheerder (naam_vast) blijft staan.
func _keur_spelers() -> void:
	var anders := false
	for id: int in spelers:
		if not _bekend[id].get("naam_vast", false) and NaamFilter.ongepast(spelers[id]["naam"]):
			spelers[id]["naam"] = _vrije_naam(ZEILER)
			_zeg(id, "%s Je heet nu %s." % [NaamFilter.AFGEKEURD_SPELER, spelers[id]["naam"]])
			anders = true
	if anders:
		_allen(NetProtocol.pak(NetProtocol.SPELERS, {"spelers": spelers}))


## Viel iemands wifi weg of liep zijn spel vast, dan staat hij hier nog een minuut in de lijst. Komt hij terug, dan gaat die oude
## speler eruit; anders is zijn eigen vlet "van een ander". Wie nog bedient of nog aan het laden is, blijft gewoon staan.
func _ruim_oude_verbinding(ruw: Variant) -> void:
	var p := BootPas.lees(ruw)
	if p.is_empty():
		return
	for oud: int in wereld.vletten.van.keys():
		var q: Dictionary = wereld.vletten.van[oud]
		if q["id"] != p["id"] or q["geheim"] != p["geheim"] or int(wereld.boten[oud]["stil"]) < NetWereld.STIL_NA or _bekend[oud].has("laden"):
			continue
		if bool(_bekend[oud].get("beheerder", false)) and bool(inst["stop_zonder_beheerder"]):
			continue      # dan zou het hele spel stoppen
		_enet.disconnect_peer(oud)
		_weg(oud)


## [soort][eerste tik u32][aantal u8][aantal x bediening]: elk bericht herhaalt de vorige paar stappen, dus
## één weggevallen bericht merk je niet.
func _invoer(id: int, b: PackedByteArray) -> void:
	if b.size() < 6:
		return
	var eerste := b.decode_u32(1)
	var n := b.decode_u8(5)
	if n > 16 or b.size() != 6 + n * NetProtocol.INVOER_BYTES:
		return
	if n > 0 and _bekend[id].erase("laden"):
		_enet.get_peer(id).set_timeout(32, 30000, 60000)
	for i in n:
		var o := 6 + i * NetProtocol.INVOER_BYTES
		wereld.invoer(id, eerste + i, b.slice(o, o + NetProtocol.INVOER_BYTES))


func _opdracht(id: int, d: Dictionary) -> void:
	match str(d.get("doe", "")):
		"reset":
			if race != null and not race.baan.is_empty():
				race.erbij(wereld, id)
			else:
				wereld.reset(id)
		"race":
			if race != null and bool(_bekend[id]["beheerder"]):
				race.opdracht(wereld, d)
		"rib":
			if race != null:
				_stuur(id, NetProtocol.pak(NetProtocol.MELDING, {"tekst": "Tijdens een wedstrijd vaart iedereen in een vlet."}))
			else:
				match str(d.get("wat", "")):
					"in":
						wereld.neem_rib(id)
					"uit", "weg":
						wereld.laat_rib(id, d["wat"] == "weg")
					"water":      # uit de loods: hij ligt daarna in het haventje
						if not wereld.ribs.has(id):
							var l := wereld.haven.site.rib_launch()
							wereld.leg_rib(id, l["p"], float(l["hdg"]))
		"steiger":
			if race == null:
				_stuur(id, NetProtocol.pak(NetProtocol.LIGPLAATS, wereld.naar_steiger(id)))
		"wissel":
			if race == null and d.get("naar") is int and d.get("nr") is int:
				var van_ander: bool = not wereld.vletten.eigenaar(d["naar"]) in [0, id]
				if not wereld.wissel(id, d["naar"], int(d["nr"]) & 0xFFFF):
					wereld.boten[id]["nr"] = (int(d["nr"]) + 1) & 0xFFFF
					wereld.haven.anders = true
					_stuur(id, NetProtocol.pak(NetProtocol.LIGPLAATS, wereld.ligplaats(id)))
					_zeg(id, Vloot.VAN_ANDER if van_ander else "Die boot is net door een ander genomen.")
		"pas":
			wereld.vletten.wijzig(id, d.get("pas"), wereld.boten[id]["droog"] and int(wereld.haven.van[id]) in [int(wereld.vletten.van.get(id, {}).get("plek", -1))])
		"oefen":
			_oefen(id, d)
		"stootwillen":
			wereld.vletten.stootwillen(id, d.get("uit") == true)
		"meld_naam":
			_meld_naam(id, d.get("wie"))
		"keur_naam_af":
			if bool(_bekend[id]["beheerder"]) and d.get("wie") is int and wereld.vletten.keur_af(d["wie"]):
				_zeg(id, "De naam is weg. De speler moet een andere kiezen.")
		"woord":
			if bool(_bekend[id]["beheerder"]) and d.get("woord") is String:
				var goed := NaamFilter.voeg_toe((d["woord"] as String).left(NaamFilter.MAX), NetVletten.pad != "")
				_zeg(id, "Dat woord mag niet meer in een naam." if goed else "Een woord heeft minstens 3 letters.")
				for s: NetServer in _alle_servers():
					s.wereld.vletten.keur_opnieuw()
					s._keur_spelers()
		"motorboot":
			var welke := str(d.get("welke", ""))
			if not bool(d.get("aan", false)):
				wereld.laat_motorboot(id)
			elif not wereld.neem_motorboot(id, welke) and welke in Bijboot.SOORTEN:
				_stuur(id, NetProtocol.pak(NetProtocol.MELDING, {"tekst": "Er vaart al iemand met de %s." % Bijboot.naam(welke)}))
		"avontuur":
			if not bool(d.get("aan", false)):
				wereld.laat_avontuur(id)
			elif not wereld.neem_avontuur(id):
				_stuur(id, NetProtocol.pak(NetProtocol.MELDING, {"tekst": "Er staat al iemand aan het stuurwiel van de Avontuur."}))
		"thor":
			if bool(d.get("aan", false)):
				if not wereld.neem_thor(id):
					_stuur(id, NetProtocol.pak(NetProtocol.MELDING, {"tekst": "Er staat al iemand aan het stuurwiel van de Thor."}))
			else:
				wereld.laat_thor(id)
		"sluis":
			var waarom := wereld.schut(id)
			if waarom != "":
				_zeg(id, waarom)
			else:
				_allen(NetProtocol.pak(NetProtocol.SLUIS, {"sluizen": wereld.lake.route.schutten}))
		"haak":
			if not bool(d.get("aan", false)):
				wereld.gooi_los(id)
			elif not wereld.haak_aan(id):
				_stuur(id, NetProtocol.pak(NetProtocol.MELDING, {"tekst": "Dat lukt niet: kom dichter bij en vaar even hard als de sleep."}))
		"wind":
			var van: Variant = d.get("van", 0.0)
			if bool(_bekend[id]["beheerder"]) and (van is float or van is int) and is_finite(float(van)) and d.get("stand") is int:
				zet_wind(int(d["stand"]), float(van))


## Een speler oefent bij een ponton, begint daar aan een nieuwe ronde (dan sluit hij achteraan) of stopt ermee. De server houdt
## alleen de volgorde bij; opdrachten, hulp en tips rekent iedere speler zelf uit (PontonOefening).
func _oefen(id: int, d: Dictionary) -> void:
	var was: Dictionary = spelers[id].get("oefen", {})
	var nu := {}
	if race == null and wereld.havens.pontons != null and d.get("p") is int and d["p"] >= 0 and d["p"] < Pontons.LIJST.size() and PontonOefening.bestaat(d.get("wat")):
		_oefen_nr += 1
		nu = {"p": d["p"], "wat": d["wat"], "nr": _oefen_nr}
	if was.is_empty() and nu.is_empty():
		return
	spelers[id]["oefen"] = nu
	_allen(NetProtocol.pak(NetProtocol.SPELERS, {"spelers": spelers}))


## Een speler vindt een bootnaam niet kunnen: de beheerder hoort het, en het komt in een lijstje op de server.
func _meld_naam(id: int, wie: Variant) -> void:
	if not wie is int:
		return
	var m := wereld.vletten.meld(id, wie)
	_zeg(id, "Bedankt voor je melding.")
	if m.is_empty():
		return
	for b: int in spelers:
		if bool(_bekend[b]["beheerder"]):
			_zeg(b, "%s meldt de bootnaam \"%s\". Afkeuren kan in het menu bij Bootnamen." % [spelers[id]["naam"], m["naam"]])
	if NetVletten.pad != "":
		var f := FileAccess.open("user://naam_meldingen.txt", FileAccess.READ_WRITE if FileAccess.file_exists("user://naam_meldingen.txt") else FileAccess.WRITE)
		if f != null and f.get_length() < 200000:
			f.seek_end()
			f.store_line("%s  %s (van %s), %d keer gemeld" % [Time.get_datetime_string_from_system(), m["naam"], spelers.get(wie, {}).get("naam", "?"), m["keer"]])


## Dit spel met alle kamers: het naamfilter is voor allemaal hetzelfde.
func _alle_servers() -> Array:
	var hoofd: Node = get_parent() if get_parent() is NetServer else self
	return [hoofd] + (hoofd as NetServer).kamers.values()


func zet_wind(stand: int, van: float) -> void:
	_allen(NetProtocol.pak(NetProtocol.WIND, wereld.plan_wind(stand, van)))
	# andere windrichting: de baan ligt dan scheef, dus opnieuw uitleggen (tijdens een race pas daarna)
	if race != null and absf(angle_difference(float(race.baan.get("wind", {}).get("from_deg", 999.0)) * PI / 180.0, van)) > 0.01 and race.fase in [NetRace.Fase.WACHT, NetRace.Fase.AFTELLEN]:
		race.leg_uit(wereld)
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
static func start_proces(naam: String, poort: int, sleutel: String, wind: int, kaart := Kaart.PLAS) -> int:
	var args := ["--headless"]
	if not OS.has_feature("template"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	args.append_array(["--", "--server", "--wifi", "--naam=" + naam.uri_encode(), "--poort=%d" % poort, "--sleutel=" + sleutel, "--wind=%d" % wind, "--kaart=" + kaart])
	return maxi(0, OS.create_process(OS.get_executable_path(), args))
