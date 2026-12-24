class_name NetClient
extends Node
## De kant van de speler (WP-8.1): verbinden met een server, bediening opsturen, en de eigen boot gelijk houden
## met de server. Hangt onder /root, zodat de verbinding blijft bij het wisselen van menu naar spel.
##
## Je eigen boot reageert meteen: hij vaart hier met dezelfde fysica. Onze klok loopt een paar stappen voor op
## die van de server, zodat onze bediening daar op tijd is. Komt er een stand terug, dan vergelijken we die met
## waar wij op diezelfde stap waren en werken we het verschil in ongeveer 0,3 s weg.

signal binnen                       # welkom ontvangen, het spel kan beginnen
signal mislukt(reden: String)       # verbinden lukte niet, of de verbinding is weg
signal spelers_anders
signal wind_anders
signal gemeld(tekst: String)        # korte boodschap van de server
signal pas_anders(plek: int, bericht: Dictionary)      # bericht heeft "klap" en "niveau" als onze eigen vlet iets raakte
signal vloot_anders                 # een boot heeft een andere schipper of ligt ergens anders
signal ligplaats(d: Dictionary)     # daar ligt je boot nu: {boot, moor, en bij de steiger ook wal}
signal race_anders                  # nieuwe stand van de race (fase, baan, uitslag)

const VOORSPRONG := 5.0             # stappen die onze bediening bij de server op voorraad wil hebben
const KIJK_ACHTER := 6.0            # stappen; andere boten tonen we 0,1 s later, dan bewegen ze vloeiend
const ZACHT := 0.22                 # deel van het verschil dat per stand wordt weggewerkt
const INHALEN_MS := 1000    # zo lang mag inhalen na een hapering duren
const HARD_M := 5.0                 # verschil in meters waarbij we de stand van de server meteen overnemen
const HARD_HOEK := 0.8
const GEHEUGEN := 240               # stappen

enum Staat { UIT, VERBINDEN, BINNEN }

## Laatste foutmelding, voor het hoofdmenu na een verbroken spel.
static var melding := ""

var staat := Staat.UIT
var mijn_id := 0
var spelnaam := ""
var beheerder := false
var spelers := {}
var kaart := Kaart.PLAS             # het vaargebied van dit spel, gekozen door wie het opende
var soort := "vrij"                 # "vrij" of "race"
var race := {}                      # laatste NetRace.bericht() van de server
var adres := ""
## Het serverproces dat wij zelf hebben gestart (Spel openzetten); 0 = we doen mee bij een ander.
var eigen_server := 0

var tik := 0
var gestart := false                # klok staat gelijk, er mag gevaren worden
var wind := {"tik": 0, "stand": 2, "van": deg_to_rad(225.0)}
var _wind_straks := {}
var _sluizen: Variant = null        # nieuwe stand van de sluizen, voor de volgende rekenstap
var tempo := 1.0                    # onze klok iets sneller of langzamer
var marge := 0.0
var _achter_sinds := 0      # ms: sinds wanneer lopen we achter op de server (0 = niet)
var laatste_stand_tik := 0
var laatste_verschil := 0.0         # m, voor het scherm en de tests
var harde_sprongen := 0
var standen := {}                   # id -> Array van [tik, stand], oud naar nieuw
var kijk_tik := 0.0
## Sleepboot Thor: standen [tik, stand] zoals bij de boten; de laatste bevat ook de sleep ("lijnen"). Leeg = geen Thor.
var thor_standen: Array = []
var _rand_thor: ThorPhysics = null
## De golven van de andere boten, uitgerekend uit dezelfde standen als de server (GolfSporen).
var golven := GolfSporen.new()
var _golf_slag := -1
var _golf_soort := ""
var _golf_thor := ThorPhysics.new()
var _op_thor := false               # wat we nu voorspellen: de Thor (true) of onze vlet
## RIB's: id -> [[tik, stand], ...] zoals bij de boten.
var rib_standen := {}
var _op_rib := false
## Te voet en de haven (NetVoet, VlootHaven): NetVloot.bericht() van de server, de lopers, de botenkar en de Avontuur.
var vloot := {}
var loper_standen := {}
var avontuur_standen: Array = []
var motorboot_standen := {}         # soort (Bijboot.SOORTEN) -> [[tik, stand], ...]
var _golf_motorboot := {}           # soort -> BaldurPhysics
var kar := {}
var _los_tik := 0
var _golf_slag_rib := -1
## Hoe onze eigen vlet ligt. NetVoet zet dit elk beeldje klaar: vast op {x, z, hdg}, of droog op de kar of in de loods.
var moor := {}
var neuslijn := {}                 # lijn van de neus naar een paal (NeusLijn)
## De persoonlijke vletten die de server kent: plek in de vloot -> {speler, id, naam, nummer, beslag, versie, vuil, stoot, plekken, deuken}.
var passen := {}
var eigen_pas := {}                 # onze eigen, om te laten zien; leeg = SpelerProfiel (een proef vult iets anders in)
var droog := false
var laatste_ligplaats := {}         # die kan binnenkomen terwijl het spel nog laadt: NetVoet haalt hem dan zelf op
var nr := 0                         # volgnummer van onze ligplaats; de server doet niets met meldingen over een oude
var _resets := -1
var _verleden := {}                 # tik -> stand van onszelf
var _bediening := {}                # tik -> bytes
var _enet: ENetMultiplayerPeer = null
var _hallo := {}
var _naar := []                     # [adres, poort]
var _geklopt := 0                   # ms, begin van deze poging
## Alleen onthouden: de verbinding opruimen tijdens haar eigen poll() laat Godot crashen.
var _server_weg := false
var _sinds := 0
var _laatst_iets := 0
var lijn: NetLijn = null            # alleen voor proeven


static func huidig(boom: SceneTree) -> NetClient:
	return boom.root.get_node_or_null("NetClient") as NetClient


static func maak(boom: SceneTree) -> NetClient:
	var oud := huidig(boom)
	if oud != null:
		oud.stop()
		oud.name = "NetClientOud"
		oud.queue_free()
	var c := NetClient.new()
	c.name = "NetClient"
	boom.root.add_child(c)
	return c


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # ook als het spel op pauze staat blijven luisteren


func verbind(naar: String, poort: int, naam: String, look: Dictionary, sleutel := "") -> bool:
	_naar = [naar, poort]
	if not _klop_aan():
		return false
	adres = naar if poort == NetProtocol.POORT else "%s:%d" % [naar, poort]
	_hallo = {"protocol": NetProtocol.VERSIE, "versie": NetProtocol.spelversie(), "naam": naam, "look": look, "sleutel": sleutel, "boot": Vloot.gekozen(),
		"pas": BootPas.pak(eigen_pas if not eigen_pas.is_empty() else SpelerProfiel.pas())}
	staat = Staat.VERBINDEN
	_sinds = NetProtocol.nu_ms()
	return true


func _klop_aan() -> bool:
	_geklopt = NetProtocol.nu_ms()
	_enet = ENetMultiplayerPeer.new()
	if _enet.create_client(_naar[0], _naar[1], 2) != OK:
		_enet = null
		return false
	_enet.peer_connected.connect(func(_id: int) -> void:
		_enet.get_peer(1).set_timeout(32, 8000, 20000)
		_stuur(NetProtocol.pak(NetProtocol.HALLO, _hallo)))
	_server_weg = false
	_enet.peer_disconnected.connect(func(_id: int) -> void: _server_weg = true)
	return true


func stop() -> void:
	staat = Staat.UIT
	gestart = false
	if _enet != null:
		_enet.close()   # meldt ons netjes af; een wifi-server van onszelf stopt dan vanzelf
		_enet = null
	eigen_server = 0
	passen = {}


func _notification(wat: int) -> void:
	if wat == NOTIFICATION_PREDELETE or wat == NOTIFICATION_WM_CLOSE_REQUEST:
		stop()


func _verbroken(reden: String) -> void:
	if staat == Staat.UIT:
		return
	stop()
	melding = reden
	mislukt.emit(reden)


func _process(dt: float) -> void:
	lees_berichten()
	if gestart:
		# onze kijk op de andere boten loopt rustig mee met de standen die binnenkomen
		kijk_tik += dt * 60.0
		var doel := float(laatste_stand_tik) - KIJK_ACHTER
		kijk_tik = doel if absf(doel - kijk_tik) > 30.0 else kijk_tik + (doel - kijk_tik) * minf(1.0, dt * 2.0)


func lees_berichten() -> void:
	if _enet == null:
		return
	_enet.poll()
	if _server_weg:
		_verbroken("De verbinding met het spel is weg. Misschien is de host gestopt." if staat == Staat.BINNEN else "Geen verbinding gekregen met %s." % adres)
		return
	if _enet.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		_verbroken("Geen verbinding gekregen met %s." % adres)
		return
	while _enet != null and _enet.get_available_packet_count() > 0:
		var b := _enet.get_packet()
		if lijn != null:
			lijn.leg_in(1, b)
		else:
			_bericht(b)
	if lijn != null:
		for x: Array in lijn.haal_uit():
			_bericht(x[1])
	# Ons eigen spel moet nog opstarten, en ENet wacht steeds langer met opnieuw proberen: daarom kloppen we zelf opnieuw aan.
	if staat == Staat.VERBINDEN and eigen_server > 0 and NetProtocol.nu_ms() - _geklopt > 1500 and _enet.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING:
		_enet.close()
		_klop_aan()
	if staat == Staat.VERBINDEN and NetProtocol.nu_ms() - _sinds > (30000 if eigen_server > 0 else 8000):
		_verbroken("Geen antwoord van %s. Zitten jullie op dezelfde wifi? Een gastwifi laat dit vaak niet toe." % adres)


func _stuur(b: PackedByteArray, vast := true) -> void:
	if _enet == null or _enet.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_enet.set_target_peer(1)
	_enet.transfer_channel = NetProtocol.KANAAL_VAST if vast else NetProtocol.KANAAL_SNEL
	_enet.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if vast else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	_enet.put_packet(b)


func _bericht(b: PackedByteArray) -> void:
	if b.is_empty() or staat == Staat.UIT:
		return
	match b[0]:
		NetProtocol.WELKOM:
			var d := NetProtocol.lees(b)
			mijn_id = int(d["id"])
			spelnaam = str(d["naam"])
			beheerder = bool(d["beheerder"])
			spelers = d["spelers"]
			wind = d["wind"]
			_sluizen = d.get("sluizen")
			soort = str(d.get("soort", "vrij"))
			kaart = Kaart.geldig(d.get("kaart"))
			# The main thread can block while loading the lake and shaders.
			# Only an accepted client needs the longer loading grace period.
			if _enet != null:
				_enet.get_peer(1).set_timeout(32, 90000, 120000)
			GolfSporen.laad()
			staat = Staat.BINNEN
			binnen.emit()
		NetProtocol.WEIGER:
			_verbroken(str(NetProtocol.lees(b).get("reden", "De server laat je niet toe.")))
		NetProtocol.SPELERS:
			spelers = NetProtocol.lees(b).get("spelers", {})
			for id: int in standen.keys():
				if not spelers.has(id):
					standen.erase(id)
					loper_standen.erase(id)
					golven.vergeet("vlet%d" % id)
					golven.vergeet("rib%d" % id)
			spelers_anders.emit()
		NetProtocol.WIND:
			_wind_straks = NetProtocol.lees(b)
		NetProtocol.SLUIS:
			_sluizen = NetProtocol.lees(b).get("sluizen")
		NetProtocol.STAND:
			_stand(b)
		NetProtocol.LOS:
			_los(b)
		NetProtocol.VLOOT:
			var d := NetProtocol.lees(b)
			if d.has("liggers"):
				vloot = d
				vloot_anders.emit()
		NetProtocol.LIGPLAATS:
			var d := NetProtocol.lees(b)
			if d.has("moor"):
				nr = int(d["nr"])
				moor = d["moor"]
				droog = false
				_resets = -1
				laatste_ligplaats = d
				ligplaats.emit(d)
				vloot_anders.emit()
		NetProtocol.PAS:
			var d := NetProtocol.lees(b)
			if d.get("plek") is int:
				passen.erase(d["plek"])
				if d.has("schade"):
					d.merge(BootPas.lees_schade(d["schade"]))
					d.erase("schade")
					passen[d["plek"]] = d
				pas_anders.emit(d["plek"], d)
		NetProtocol.SCHADE:
			var d := NetProtocol.lees(b)
			var p: Dictionary = passen.get(d.get("plek", -1), {})
			if not p.is_empty() and int(d["versie"]) > int(p["versie"]):
				BootPas.voeg(p, BootPas.lees_schade(d["bij"]))
				p["versie"] = d["versie"]
				pas_anders.emit(d["plek"], d)
		NetProtocol.RACE:
			var d := NetProtocol.lees(b)
			if not d.is_empty():
				race = d
				race_anders.emit()
		NetProtocol.MELDING:
			gemeld.emit(str(NetProtocol.lees(b).get("tekst", "")))


func _stand(b: PackedByteArray) -> void:
	if b.size() < 7:
		return
	var eind := 6 + b.decode_u8(5) * NetProtocol.STAND_BYTES
	if b.size() <= eind:
		return
	var ts := {}
	if b.decode_u8(eind) != 0:
		ts = NetProtocol.lees_thor(b, eind + 1)
		if ts.is_empty():
			return
	elif b.size() != eind + 1:
		return
	var t := b.decode_u32(1)
	if t <= laatste_stand_tik:
		return
	laatste_stand_tik = t
	_laatst_iets = NetProtocol.nu_ms()
	if not ts.is_empty():
		if not thor_standen.is_empty() and thor_standen[-1][1]["resets"] != ts["resets"]:
			thor_standen.clear()
		thor_standen.append([t, ts])
		while thor_standen.size() > 30:
			thor_standen.pop_front()
	for i in b.decode_u8(5):
		var s := NetProtocol.lees_stand(b, 6 + i * NetProtocol.STAND_BYTES)
		_erbij(standen.get_or_add(s["id"], []), t, s)
	_golfdrukken(t)


## Het tweede bericht van dezelfde stap: de RIB's, de lopers, de botenkar en de Avontuur.
func _los(b: PackedByteArray) -> void:
	var d := NetProtocol.lees_los(b)
	if d.is_empty() or int(d["tik"]) <= _los_tik:
		return
	var t: int = d["tik"]
	_los_tik = t
	for soort_: Array in [[rib_standen, d["ribs"]], [loper_standen, d["lopers"]]]:
		for id: int in soort_[0].keys():
			if not soort_[1].has(id):
				soort_[0].erase(id)
		for id: int in soort_[1]:
			_erbij(soort_[0].get_or_add(id, []), t, soort_[1][id])
	kar = d["kar"]
	_erbij(avontuur_standen, t, d["avontuur"])
	for s: String in d["motorboten"]:
		_erbij(motorboot_standen.get_or_add(s, []), t, d["motorboten"][s])
	_ribdrukken(t)


static func _erbij(rij: Array, t: int, s: Dictionary) -> void:
	if not rij.is_empty() and rij[-1][1]["resets"] != s["resets"]:
		rij.clear()   # teruggezet naar de start: niet erheen laten glijden
	rij.append([t, s])
	while rij.size() > 30:
		rij.pop_front()


## De druk op het water van de anderen, op dezelfde klokslag als de server. Viel dat bericht weg, dan rekenen we de
## volgende stand even terug.
func _golfdrukken(t: int) -> void:
	var slag := t / GolfSporen.DRUK_ELKE
	if slag <= _golf_slag and slag > _golf_slag - 50:
		return
	_golf_slag = slag
	var tik0 := slag * GolfSporen.DRUK_ELKE
	var terug := (t - tik0) * NetProtocol.TIK
	for id: int in standen:
		var rij: Array = standen[id]
		if _zelf(id) or rij.is_empty() or rij[-1][0] != t:
			continue
		var s: Dictionary = rij[-1][1]
		if bool(s["droog"]):
			continue
		var v := Vector2(cos(s["yaw"]), -sin(s["yaw"])) * float(s["u"]) - Vector2(sin(s["yaw"]), cos(s["yaw"])) * float(s["v"])
		var xf := Transform3D(Basis(Vector3.UP, s["yaw"]) * Basis(Vector3.BACK, s["pitch"]) * Basis(Vector3.RIGHT, s["phi"]),
			Vector3(float(s["x"]) - v.x * terug, s["y"], float(s["z"]) - v.y * terug))
		golven.druk_vlet("vlet%d" % id, tik0, xf, v, s["phi"], s["massa"], soort_van(id))
	if not thor_standen.is_empty() and not stuur_ik_thor() and not bool(thor_nu().get("vast", false)):
		var th := _golf_thor
		NetProtocol.zet_thor(th, thor_nu())
		th.pos -= (th.forward() * th.u + th.starboard() * th.v) * terug
		golven.druk_thor("thor", tik0, th)
	golven.ruim(tik0)


func _ribdrukken(t: int) -> void:
	var slag := t / GolfSporen.DRUK_ELKE
	if slag <= _golf_slag_rib and slag > _golf_slag_rib - 50:
		return
	_golf_slag_rib = slag
	var tik0 := slag * GolfSporen.DRUK_ELKE
	for id: int in rib_standen:
		var s: Dictionary = rib_standen[id][-1][1]
		if id == mijn_id and _op_rib:
			continue
		var xf := Transform3D(Basis(s["q"] as Quaternion), (s["pos"] as Vector3) - (s["vel"] as Vector3) * (t - tik0) * NetProtocol.TIK)
		golven.druk_rib("rib%d" % id, tik0, s["druk"], xf.origin, s["vel"], xf.basis.x)
	for s: String in motorboot_standen:
		var bd := motorboot_nu(s)
		if int(bd.get("stuurman", 0)) != 0:
			if not _golf_motorboot.has(s):
				_golf_motorboot[s] = Bijboot.fysica(s)
			var m: BaldurPhysics = _golf_motorboot[s]
			NetProtocol.zet_baldur(m, bd)
			m.pos -= m.vel * ((t - tik0) * NetProtocol.TIK)
			golven.druk_motorboot(s, tik0, m)


## Is dit de vlet die wij nu zelf vooruitrekenen?
func _zelf(id: int) -> bool:
	return id == mijn_id and not _op_thor and not _op_rib


## Onze eigen boot: zijn druk, en wat hij over 0,2 s van alle golven voelt. Op dezelfde stappen als de server.
func _golven_eigen(phys: BoatPhysics, thor: ThorPhysics, rib: RibPhysics) -> void:
	if tik % GolfSporen.DRUK_ELKE != 0:
		return
	if _op_rib:
		golven.druk_rib("ik", tik, rib.drukken(), rib.pos, rib.vel, rib.forward())      # voor BootDeining
		golven.voel_rib("ik", tik, rib)
	elif _op_thor:
		golven.druk_thor("ik", tik, thor)
		golven.voel_thor("ik", tik, thor)
	elif not droog:
		var v := phys.get_world_velocity()
		golven.druk_vlet("ik", tik, phys.get_boat_transform(), Vector2(v.x, v.z), phys.phi, phys.hydro.total_mass, phys.soort)
		golven.voel_vlet("ik", tik, phys)


## Wat ons vaartuig voelt klaarzetten voor deze stap.
func _golven_op(phys: BoatPhysics, thor: ThorPhysics, rib: RibPhysics) -> void:
	var soort_nu := "rib" if _op_rib else "thor" if _op_thor else "vlet"
	if soort_nu != _golf_soort:
		_golf_soort = soort_nu
		golven.sporen.erase("ik")
		golven.voelers["ik"] = GolfSporen.voeler_rib() if _op_rib else GolfSporen.voeler_thor() if _op_thor else GolfSporen.voeler_vlet()
	var w: GolfSporen.Voeler = golven.voelers["ik"]
	w.op(tik)
	if _op_rib:
		rib.golf = w
	elif _op_thor:
		thor.golf = w
	else:
		phys.hydro.extra_wh = w.nu


## Hoe lang we niets van de server hoorden (s).
func stilte() -> float:
	return (NetProtocol.nu_ms() - _laatst_iets) / 1000.0 if gestart else 0.0


func vraag_reset() -> void:
	_stuur(NetProtocol.pak(NetProtocol.OPDRACHT, {"doe": "reset"}))


## Het stuurwiel van de Thor pakken of loslaten.
func vraag_thor(aan: bool) -> void:
	_stuur(NetProtocol.pak(NetProtocol.OPDRACHT, {"doe": "thor", "aan": aan}))


## De RIB: "in" (instappen; heb je er geen, dan komt hij naast je), "uit" (hij blijft liggen), "weg" (opruimen) of
## "water" (uit de loods in het haventje leggen).
func vraag_rib(wat: String) -> void:
	_stuur(NetProtocol.pak(NetProtocol.OPDRACHT, {"doe": "rib", "wat": wat}))


## Onze boot afgemeerd in een vrije box; het antwoord is een ligplaats.
func vraag_steiger() -> void:
	_stuur(NetProtocol.pak(NetProtocol.OPDRACHT, {"doe": "steiger"}))


## Overstappen in boot i van de vloot. Hier is het al gebeurd (VlootHaven.wissel); weigert de server, dan komt er een
## ligplaats terug.
func vraag_wissel(i: int) -> void:
	nr = (nr + 1) & 0xFFFF
	_verleden.clear()
	_resets = -1
	_stuur(NetProtocol.pak(NetProtocol.OPDRACHT, {"doe": "wissel", "naar": i, "nr": nr}))


## Weet de server nog niet van onze laatste wissel (of wij nog niet van onze nieuwe ligplaats)?
func wacht_op_wissel() -> bool:
	return not vloot.is_empty() and int(vloot["eigen"].get(mijn_id, [0, nr, -1])[1]) != nr


## Onze vlet kreeg een andere naam, kleur of nummer, of is gerepareerd. De server beslist wat ervan telt.
func stuur_pas() -> void:
	var pas := eigen_pas if not eigen_pas.is_empty() else SpelerProfiel.pas()
	for p: Dictionary in passen.values():
		if int(p["speler"]) == mijn_id:      # anders komt gerepareerde schade bij de volgende botsing terug
			p["plekken"] = (pas["plekken"] as Array).duplicate(true)
			p["deuken"] = (pas["deuken"] as Array).duplicate(true)
			p["versie"] = int(pas["versie"])
	_stuur(NetProtocol.pak(NetProtocol.OPDRACHT, {"doe": "pas", "pas": BootPas.pak(pas)}))


func vraag(doe: String, wat: Dictionary) -> void:
	_stuur(NetProtocol.pak(NetProtocol.OPDRACHT, {"doe": doe}.merged(wat)))


## Het stuurwiel van de Avontuur pakken of loslaten, en waar hij is zolang jij stuurt.
func vraag_avontuur(aan: bool) -> void:
	_stuur(NetProtocol.pak(NetProtocol.OPDRACHT, {"doe": "avontuur", "aan": aan}))


func stuur_avontuur(s: Dictionary) -> void:
	var b := PackedByteArray([NetProtocol.AVONTUUR])
	b.append_array(NetProtocol.pak_avontuur(s))
	_stuur(b, false)


## Hetzelfde voor een motorboot (Bijboot.SOORTEN).
func vraag_motorboot(aan: bool, welke := Bijboot.BALDUR) -> void:
	_stuur(NetProtocol.pak(NetProtocol.OPDRACHT, {"doe": "motorboot", "welke": welke, "aan": aan}))


func stuur_motorboot(s: Dictionary, welke := Bijboot.BALDUR) -> void:
	var b := PackedByteArray()
	b.resize(6)
	b.encode_u8(5, Bijboot.SOORTEN.find(welke))
	b.encode_u8(0, NetProtocol.BALDUR)
	b.encode_u32(1, tik)      # onze klok loopt voor op de server; die rekent de stand terug naar zijn eigen tijd
	b.append_array(NetProtocol.pak_baldur(s))
	_stuur(b, false)


func stuur_loper(d: Dictionary) -> void:
	d["nr"] = nr
	_stuur(NetProtocol.pak_loper(d), false)


## Boot van een speler (index in Vloot.BOTEN), -1 = nog niet bekend.
func boot_van(id: int) -> int:
	return int(vloot.get("eigen", {}).get(id, [-1])[0])


func soort_van(id: int) -> String:
	return Vloot.soort(maxi(0, boot_van(id)))


func avontuur_nu() -> Dictionary:
	return {} if avontuur_standen.is_empty() else avontuur_standen[-1][1]


func kijk_avontuur() -> Dictionary:
	return _tussen(avontuur_standen, NetProtocol.AVONTUUR_GETAL)


func motorboot_nu(welke := Bijboot.BALDUR) -> Dictionary:
	return motorboot_standen[welke][-1][1] if motorboot_standen.has(welke) else {}


func kijk_motorboot(welke := Bijboot.BALDUR) -> Dictionary:
	return _tussen(motorboot_standen.get(welke, []), NetProtocol.BALDUR_GETAL)


## De soort motorboot die deze speler stuurt, of "".
func motorboot_van(id: int) -> String:
	for s: String in motorboot_standen:
		if int(motorboot_nu(s)["stuurman"]) == id:
			return s
	return ""


func kijk_loper(id: int) -> Dictionary:
	return _tussen(loper_standen.get(id, []), ["x", "y", "z", "yaw", "speed"])


## De race instellen of starten (alleen de host): {"afstand", "aftellen", "zelf_start", "start", "opnieuw"}, elk los te sturen.
func vraag_race(wat: Dictionary) -> void:
	_stuur(NetProtocol.pak(NetProtocol.OPDRACHT, {"doe": "race"}.merged(wat)))


## Zit deze speler in zijn RIB?
func in_rib(id: int) -> bool:
	return rib_standen.has(id) and bool(rib_standen[id][-1][1]["bemand"])


## Rekenen we nu de RIB vooruit in plaats van onze vlet? (gezet door werk_bij)
func op_rib() -> bool:
	return _op_rib


## Aanhaken aan de sleep of losgooien.
func vraag_haak(aan: bool) -> void:
	_stuur(NetProtocol.pak(NetProtocol.OPDRACHT, {"doe": "haak", "aan": aan}))


func thor_nu() -> Dictionary:
	return {} if thor_standen.is_empty() else thor_standen[-1][1]


func stuur_ik_thor() -> bool:
	return mijn_id != 0 and int(thor_nu().get("stuurman", 0)) == mijn_id


## Rekenen we nu de Thor vooruit in plaats van onze vlet? (gezet door werk_bij)
func op_thor() -> bool:
	return _op_thor


## De sleeplijnen, van voor naar achter: [{id, lang, f}]
func lijnen() -> Array:
	return thor_nu().get("lijnen", [])


func in_sleep(id: int) -> int:
	return _plek_in(lijnen(), id)


## Hetzelfde voor de sleep achter een motorboot.
func lijnen_motorboot(welke := Bijboot.BALDUR) -> Array:
	return motorboot_nu(welke).get("lijnen", [])


## Achter welke motorboot deze vlet hangt, of "".
func motorboot_voor(id: int) -> String:
	for s: String in motorboot_standen:
		if _plek_in(lijnen_motorboot(s), id) >= 0:
			return s
	return ""


## Waar de vlet van een ander nu ongeveer is: [Transform3D, snelheid]. De laatste stand is al een paar stappen oud. [] = weg.
func vlet_nu(id: int) -> Array:
	var rij: Array = standen.get(id, [])
	if rij.is_empty():
		return []
	var s: Dictionary = rij[-1][1]
	var v := Vector3(cos(s["yaw"]), 0.0, -sin(s["yaw"])) * float(s["u"]) - Vector3(sin(s["yaw"]), 0.0, cos(s["yaw"])) * float(s["v"])
	var later := clampf((tik - laatste_stand_tik) * NetProtocol.TIK, 0.0, 0.5)
	return [Transform3D(Basis(Vector3.UP, s["yaw"]) * Basis(Vector3.BACK, s["pitch"]) * Basis(Vector3.RIGHT, s["phi"]), Vector3(s["x"], s["y"], s["z"]) + v * later), v]


static func _plek_in(l: Array, id: int) -> int:
	for i in l.size():
		if int(l[i]["id"]) == id:
			return i
	return -1


## De knop van de sluis waar je bij ligt.
func vraag_sluis() -> void:
	_stuur(NetProtocol.pak(NetProtocol.OPDRACHT, {"doe": "sluis"}))


func vraag_wind(stand: int, van: float) -> void:
	_stuur(NetProtocol.pak(NetProtocol.OPDRACHT, {"doe": "wind", "stand": stand, "van": van}))


# ---------------------------------------------------------------- varen

## Elk beeldje vóór de rekenstappen: verschil met de server verwerken en onze klok bijstellen.
func werk_bij(phys: BoatPhysics, thor: ThorPhysics = null, rib: RibPhysics = null) -> void:
	var op_thor := thor != null and stuur_ik_thor()
	var op_rib_nu := rib != null and not op_thor and in_rib(mijn_id)
	if op_thor != _op_thor or op_rib_nu != _op_rib:
		_op_thor = op_thor
		_op_rib = op_rib_nu
		_verleden.clear()
		_resets = -1
		golven.vergeet("vlet%d" % mijn_id)
	if (_op_thor or _op_rib) and not droog:      # onze vlet ligt er nog: daar beslist nu alleen de server over
		var v := kijk(mijn_id)
		if not v.is_empty():
			var was := _verleden
			_verleden = {}
			_neem_over(phys, v, false)
			_verleden = was
	var rij: Array = thor_standen if op_thor else (rib_standen if _op_rib else standen).get(mijn_id, [])
	if rij.is_empty():
		return
	var t: int = rij[-1][0]
	var s: Dictionary = rij[-1][1]
	if s.has("klaar"):
		return
	s["klaar"] = true
	if not gestart:
		tik = t + int(VOORSPRONG) + 6
		kijk_tik = t - KIJK_ACHTER
		gestart = true
		if _enet != null:
			_enet.get_peer(1).set_timeout(32, 8000, 20000)
	marge = float(s["marge"])
	# te weinig voorraad: klok iets sneller; te veel: iets langzamer
	var fout := VOORSPRONG - marge
	# Achter op de server wordt onze boot niet verbeterd. Een korte hapering rekenen we in (tempo 2); lukt dat niet
	# binnen een seconde, dan is deze computer daar te traag voor en slaan we de gemiste stappen over.
	var nu := NetProtocol.nu_ms()
	if tik > t and marge >= 0.0:
		_achter_sinds = 0
	elif _achter_sinds == 0:
		_achter_sinds = nu
	if absf(tik - t) > 90 or (_verleden.has(t) and marge < -60.0) or (_achter_sinds > 0 and nu - _achter_sinds > INHALEN_MS):
		_achter_sinds = 0
		tik = t + int(VOORSPRONG) + 12
		_verleden.clear()
		_bediening.clear()
		_resets = -1
		tempo = 1.0
	else:
		# achter op de server (het spel haperde even): dan wordt onze boot niet verbeterd, dus snel inhalen
		tempo = 2.0 if tik <= t else 1.25 if marge < 0.0 else clampf(1.0 + fout * 0.006, 0.94, 1.06)
	if not op_thor and not _op_rib and (droog or wacht_op_wissel() or t < int(vloot.get("tik", 0))):
		return      # op de kar zetten wij hem zelf neer; vlak na een wissel gaat deze stand nog over de vorige boot
	if int(s["resets"]) != _resets:
		_resets = int(s["resets"])
		if op_thor:
			NetProtocol.zet_thor(thor, s)
			_verleden.clear()
		elif _op_rib:
			NetProtocol.zet_rib(rib, s)
			_verleden.clear()
		else:
			_neem_over(phys, s, true)
		return
	if not _verleden.has(t):
		return
	var toen: Dictionary = _verleden[t]
	if _op_rib:
		_werk_rib_bij(rib, toen, s, t)
		return
	var dx := float(s["x"]) - float(toen["x"])
	var dz := float(s["z"]) - float(toen["z"])
	laatste_verschil = sqrt(dx * dx + dz * dz)
	if laatste_verschil > HARD_M or absf(angle_difference(toen["yaw"], s["yaw"])) > HARD_HOEK:
		harde_sprongen += 1
		if op_thor:
			NetProtocol.zet_thor(thor, s)
			_verleden.clear()
		else:
			_neem_over(phys, s, false)
		return
	var d := {}
	if op_thor:
		for n: String in NetProtocol.THOR_FLOATS + ["rudder", "rpm"]:
			d[n] = (angle_difference(toen[n], s[n]) if n == "yaw" else float(s[n]) - float(toen[n])) * ZACHT
		var nieuw := NetProtocol.thor_stand_van(thor)
		for n: String in d:
			nieuw[n] += d[n]
		NetProtocol.zet_thor(thor, nieuw)
		for k: int in _verleden:
			if k >= t:
				for n: String in d:
					_verleden[k][n] += d[n]
		return
	for n: String in NetProtocol.STAND_FLOATS + ["rudder", "board", "main_hoist", "jib_hoist", "rif", "water"]:
		d[n] = (angle_difference(toen[n], s[n]) if n == "yaw" else float(s[n]) - float(toen[n])) * ZACHT
	if bool(toen["stormfok"]) != bool(s["stormfok"]) and phys.stormfok != bool(s["stormfok"]):
		phys.zet_stormfok(s["stormfok"])
	_tel_op(phys, d)
	for k: int in _verleden:
		if k >= t:
			for n: String in d:
				_verleden[k][n] += d[n]


func _werk_rib_bij(rib: RibPhysics, toen: Dictionary, s: Dictionary, t: int) -> void:
	var dp: Vector3 = s["pos"] - toen["pos"]
	laatste_verschil = Vector2(dp.x, dp.z).length()
	if laatste_verschil > HARD_M or (toen["q"] as Quaternion).angle_to(s["q"]) > HARD_HOEK:
		harde_sprongen += 1
		NetProtocol.zet_rib(rib, s)
		_verleden.clear()
		return
	var d := {}
	for n: String in ["pos", "vel", "omega"]:
		d[n] = ((s[n] as Vector3) - (toen[n] as Vector3)) * ZACHT
	d["vent"] = (float(s["vent"]) - float(toen["vent"])) * ZACHT
	var dq := Quaternion.IDENTITY.slerp(((s["q"] as Quaternion) * (toen["q"] as Quaternion).inverse()).normalized(), ZACHT)
	var nu := NetProtocol.rib_stand_van(rib)
	for x: Dictionary in [nu] + _verleden.keys().filter(func(k: int) -> bool: return k >= t).map(func(k: int) -> Dictionary: return _verleden[k]):
		for n: String in d:
			x[n] += d[n]
		x["q"] = (dq * (x["q"] as Quaternion)).normalized()
	NetProtocol.zet_rib(rib, nu)


static func _tel_op(p: BoatPhysics, d: Dictionary) -> void:
	p.pos += Vector3(d["x"], d["y"], d["z"])
	p.yaw += d["yaw"]
	p.pitch += d["pitch"]
	p.phi += d["phi"]
	p.u += d["u"]
	p.v += d["v"]
	p.r += d["r"]
	p.p_roll += d["p"]
	p.vy += d["vy"]
	p.q_pitch += d["q"]
	p.rudder += d["rudder"]
	p._prev_roer_vs -= float(d["rudder"]) * p.rudder_max_angle_rad   # een correctie is geen roerbeweging
	p.board += d["board"]
	p.main_hoist = clampf(p.main_hoist + float(d["main_hoist"]), 0.0, 1.0)
	p.jib_hoist = clampf(p.jib_hoist + float(d["jib_hoist"]), 0.0, 1.0)
	if absf(float(d["rif"])) > 0.001:
		p.zet_rif(p.rif + float(d["rif"]))
	p.hydro.water_in_boat_kg = maxf(0.0, p.hydro.water_in_boat_kg + float(d["water"]))


func _neem_over(p: BoatPhysics, s: Dictionary, opnieuw: bool) -> void:
	if opnieuw or not p.pos.is_finite():
		p.reset_state(s["x"], s["z"], PI * 0.5 - float(s["yaw"]))
	p.pos = Vector3(s["x"], s["y"], s["z"])
	p.yaw = s["yaw"]
	p.pitch = s["pitch"]
	p.phi = s["phi"]
	p.u = s["u"]
	p.v = s["v"]
	p.r = s["r"]
	p.p_roll = s["p"]
	p.vy = s["vy"]
	p.q_pitch = s["q"]
	p.rudder = s["rudder"]
	p._prev_roer_vs = -p.rudder * p.rudder_max_angle_rad   # het roer sprong, maar bewoog niet
	p._prev_roer_rate = 0.0
	p.rudder_rate = 0.0
	p.board = s["board"]
	p.main_hoist = s["main_hoist"]
	p.jib_hoist = s["jib_hoist"]
	p.zet_rif(s["rif"])
	p.zet_stormfok(s["stormfok"])
	p.hydro.water_in_boat_kg = s["water"]
	_verleden.clear()


## Vlak voor elke rekenstap: klok en wind van deze stap, en de bediening zoals de server hem ook krijgt.
func voor_stap(bediening: Dictionary, env: EnvState, lake: LakeData, phys: BoatPhysics, thor: ThorPhysics = null, rib: RibPhysics = null) -> Dictionary:
	tik += 1
	if not _wind_straks.is_empty() and tik >= int(_wind_straks["tik"]):
		wind = _wind_straks
		_wind_straks = {}
		NetWereld.zet_wind(env, lake, wind["stand"], wind["van"])
		wind_anders.emit.call_deferred()      # voor_stap kan op een andere kern lopen (Rekendraad)
	NetWereld.zet_klok(env, tik)
	if _sluizen != null and lake.route != null:
		lake.route.zet_schutten(_sluizen)
		_sluizen = null
	if phys.havens != null:
		phys.havens.klok = env.sim_time
	_golven_op(phys, thor, rib)
	var b := NetProtocol.pak_invoer(bediening)
	_bediening[tik] = b
	_bediening.erase(tik - 16)
	if tik % 2 == 0:
		_stuur_bediening()
	var anderen := []
	for id: int in standen:
		if not _zelf(id) and not standen[id].is_empty() and not bool(standen[id][-1][1]["droog"]):
			var s: Dictionary = standen[id][-1][1]
			# waar is die boot nu ongeveer: de laatste stand is al een paar stappen oud
			var f := Vector3(cos(s["yaw"]), 0.0, -sin(s["yaw"]))
			var links := Vector3(-sin(s["yaw"]), 0.0, -cos(s["yaw"]))
			var later := clampf((tik - laatste_stand_tik) * NetProtocol.TIK, 0.0, 0.5)
			var snel := f * float(s["u"]) + links * float(s["v"])
			anderen.append([id, Vector3(s["x"], 0.0, s["z"]) + snel * later, f, snel])
	var randen := NetWereld.stootranden(anderen, 0)
	for id: int in rib_standen:
		if id != mijn_id or not _op_rib:
			var s: Dictionary = rib_standen[id][-1][1]
			var later := clampf((tik - laatste_stand_tik) * NetProtocol.TIK, 0.0, 0.5)
			randen.append(NetWereld.rib_rand((s["pos"] as Vector3) + (s["vel"] as Vector3) * later, Basis(s["q"] as Quaternion).x, s["vel"]))
	phys.trek = []
	if _op_rib:
		rib.obstacles = phys.static_obstacles + randen + phys.havens.bij(rib.pos.x, rib.pos.z) + ([] if thor_standen.is_empty() else [_thor_rand()])
	elif _op_thor:
		thor.obstacles = phys.static_obstacles + randen + phys.havens.bij(thor.pos.x, thor.pos.z)
		var l := lijnen()
		thor.trek = [] if l.is_empty() else [[Sleep.BETING, l[0]["f"]]]
	else:
		if not thor_standen.is_empty():
			randen.append(_thor_rand())
		var l := lijnen()
		if in_sleep(mijn_id) < 0:
			l = lijnen_motorboot(motorboot_voor(mijn_id))
		var i := _plek_in(l, mijn_id)
		if i >= 0:
			phys.trek = [[Sleep.BOEG, -(l[i]["f"] as Vector3)], [Sleep.HEK, l[i + 1]["f"] if i + 1 < l.size() else Vector3.ZERO]]
	if not _op_thor and not _op_rib and not droog and not moor.is_empty() and phys.trek.is_empty():
		NetWereld.houd_vast(phys, moor, NetProtocol.TIK)
	elif not _op_thor and not _op_rib and not neuslijn.is_empty() and phys.trek.is_empty():
		phys.trek = NeusLijn.trek(phys, neuslijn)
	phys.obstacles = randen
	phys.fleet = NetWereld.vloot(anderen, mijn_id)
	return NetProtocol.lees_invoer(b)


## De Thor als stootrand, waar hij nu ongeveer is.
func _thor_rand() -> Dictionary:
	var s := thor_nu()
	var t := ThorPhysics.new() if _rand_thor == null else _rand_thor
	_rand_thor = t
	NetProtocol.zet_thor(t, s)
	t.pos += (t.forward() * t.u + t.starboard() * t.v) * clampf((tik - laatste_stand_tik) * NetProtocol.TIK, 0.0, 0.5)
	return t.capsule()


func na_stap(phys: BoatPhysics, thor: ThorPhysics = null, rib: RibPhysics = null) -> void:
	_verleden[tik] = NetProtocol.rib_stand_van(rib) if _op_rib else NetProtocol.thor_stand_van(thor) if _op_thor else NetProtocol.stand_van(phys)
	_verleden.erase(tik - GEHEUGEN)
	_golven_eigen(phys, thor, rib)
	golven.reken("ik")


func _stuur_bediening() -> void:
	var eerste := tik
	while _bediening.has(eerste - 1) and tik - eerste < 7:
		eerste -= 1
	var b := PackedByteArray()
	b.resize(6)
	b.encode_u8(0, NetProtocol.INVOER)
	b.encode_u32(1, eerste)
	b.encode_u8(5, tik - eerste + 1)
	for t in range(eerste, tik + 1):
		b.append_array(_bediening[t])
	_stuur(b, false)


## Stand van een andere boot op het moment dat we nu tonen, vloeiend tussen twee standen in. {} = nog niets.
func kijk(id: int) -> Dictionary:
	return _tussen(standen.get(id, []), NetProtocol.STAND_FLOATS + NetProtocol.STAND_KLEIN + ["rif", "kracht", "flap"])


func kijk_thor() -> Dictionary:
	return _tussen(thor_standen, NetProtocol.THOR_FLOATS + NetProtocol.THOR_KLEIN + ["rpm"])


func kijk_rib(id: int) -> Dictionary:
	var rij: Array = rib_standen.get(id, [])
	for i in range(rij.size() - 1, 0, -1):
		if float(rij[i - 1][0]) <= kijk_tik and kijk_tik <= float(rij[i][0]):
			var a: Dictionary = rij[i - 1][1]
			var c: Dictionary = rij[i][1]
			var f := (kijk_tik - float(rij[i - 1][0])) / float(rij[i][0] - rij[i - 1][0])
			var uit := c.duplicate()
			uit["pos"] = (a["pos"] as Vector3).lerp(c["pos"], f)
			uit["q"] = (a["q"] as Quaternion).slerp(c["q"], f)
			return uit
	return {} if rij.is_empty() else rij[0][1] if kijk_tik < float(rij[0][0]) else rij[-1][1]


func _tussen(rij: Array, namen: Array) -> Dictionary:
	if rij.is_empty():
		return {}
	if kijk_tik <= float(rij[0][0]):
		return rij[0][1]
	for i in range(rij.size() - 1, 0, -1):
		if float(rij[i - 1][0]) <= kijk_tik and kijk_tik <= float(rij[i][0]):
			var a: Dictionary = rij[i - 1][1]
			var c: Dictionary = rij[i][1]
			var f := (kijk_tik - float(rij[i - 1][0])) / float(rij[i][0] - rij[i - 1][0])
			var uit := c.duplicate()
			for n: String in namen:
				uit[n] = lerp_angle(a[n], c[n], f) if n == "yaw" else lerpf(a[n], c[n], f)
			return uit
	return rij[-1][1]
