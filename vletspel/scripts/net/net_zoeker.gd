class_name NetZoeker
extends Node
## Zoekt spellen op dezelfde wifi: roept elke seconde "wie is er?" en verzamelt de antwoorden.
## Alleen wie een spel openzet hoeft dus iets in de firewall toe te staan, meedoen kan zo.
## Daarnaast de servers op internet uit internet-servers.json in de repo (op GitHub aan te passen zonder
## nieuwe spelversie): die krijgen dezelfde vraag rechtstreeks en staan dan gewoon in de lijst.

signal gevonden_anders
signal kamer_gemaakt(adres: String, poort: int, sleutel: String)      # met de sleutel ben je de host
signal kamer_fout(reden: String)

const WEG_NA := 3500   # ms zonder antwoord

const INTERNET_LIJST := "https://raw.githubusercontent.com/VictorJanssen05/Lelievlet-game/main/internet-servers.json"
const LIJST_BEWAARD := "user://internet-servers.json"   # laatste lijst, voor als GitHub even niet bereikbaar is

var spellen := {}      # id -> {naam, adres, poort, spelers, max, versie, gezien, soort, kaart, kamer, kan_maken, vast}
                       # vast = het spel van een vaargebied dat op de server altijd open is
                       # een eigen spel binnen een server heeft als id "server-id:poort"
var internet: Array[String] = []   # adressen (naam of IP) van servers op internet
var _ip := {}          # adres -> IP ("" = nog niet opgezocht)
var _zoek_id := {}     # adres -> nummer van de lopende DNS-opzoeking
var haal_lijst := true              # uit in de tests: dan blijft de lijst zoals hij gezet is
var _udp := PacketPeerUDP.new()
var _volgende := 0


func _ready() -> void:
	_udp.set_broadcast_enabled(true)
	_udp.bind(0)
	if FileAccess.file_exists(LIJST_BEWAARD):
		zet_internet_lijst(FileAccess.get_file_as_string(LIJST_BEWAARD))
	if not haal_lijst:
		return
	var http := HTTPRequest.new()
	http.timeout = 8.0
	add_child(http)
	http.request_completed.connect(_lijst_binnen)
	http.request(INTERNET_LIJST)


func _lijst_binnen(res: int, code: int, _kop: PackedStringArray, body: PackedByteArray) -> void:
	if res != HTTPRequest.RESULT_SUCCESS or code != 200 or body.size() > 8192:
		return
	var t := body.get_string_from_utf8()
	if zet_internet_lijst(t):
		var f := FileAccess.open(LIJST_BEWAARD, FileAccess.WRITE)
		if f != null:
			f.store_string(t)


## {"servers": [{"adres": "naam.nl"}, {"adres": "1.2.3.4"}]} -> internet. Geeft false bij een kapotte lijst.
func zet_internet_lijst(t: String) -> bool:
	var j := JSON.new()
	if j.parse(t) != OK:
		return false
	var d: Variant = j.data
	if not (d is Dictionary) or not (d.get("servers") is Array):
		return false
	internet.clear()
	for s: Variant in d["servers"]:
		if s is Dictionary and internet.size() < 8:
			var a: Array = NetProtocol.lees_adres(str(s.get("adres", "")))
			if a[0] != "" and not internet.has(a[0]):
				internet.append(a[0])
	return true


func _exit_tree() -> void:
	_udp.close()


func _process(_dt: float) -> void:
	var nu := Time.get_ticks_msec()
	if nu >= _volgende:
		_volgende = nu + 1000
		_roep()
	var anders := false
	while _udp.get_available_packet_count() > 0:
		var b := _udp.get_packet()
		var ip := _udp.get_packet_ip()
		if b.size() > 4096:
			continue
		var j := JSON.new()
		if j.parse(b.get_string_from_utf8()) != OK or not (j.data is Dictionary) or not j.data.has("lelievlet"):
			continue
		var d: Dictionary = j.data
		if d.has("gemaakt") or d.has("fout"):
			if d.has("gemaakt") and int(d["gemaakt"]) > 0:
				kamer_gemaakt.emit(ip, int(d["gemaakt"]), str(d.get("sleutel", "")).left(64))
			else:
				kamer_fout.emit(str(d.get("fout", "Dat lukte niet.")).left(200))
			continue
		var id := str(d.get("id", ip))
		var oud: Dictionary = spellen.get(id, {})
		# dezelfde server kan via twee wegen antwoorden: het eerste adres houden
		var adres: String = oud.get("adres", ip)
		var versie := str(d.get("versie", "")).left(20)
		var s := {"naam": NetProtocol.nette_naam(d.get("naam", "")), "adres": adres, "poort": int(d.get("poort", NetProtocol.POORT)),
			"spelers": int(d.get("spelers", 0)), "max": int(d.get("max", 0)), "versie": versie, "gezien": nu,
			"soort": _soort(d.get("soort")), "kaart": Kaart.geldig(d.get("kaart")), "kamer": false, "kan_maken": bool(d.get("kan_maken", false)), "vast": bool(d.get("vast", false))}
		anders = anders or _anders(oud, s)
		spellen[id] = s
		var kamers: Variant = d.get("kamers", [])
		if kamers is Array:
			for k: Variant in (kamers as Array).slice(0, NetProtocol.KAMERS):
				if not (k is Dictionary):
					continue
				var kid := "%s:%d" % [id, int(k.get("poort", 0))]
				var ko: Dictionary = spellen.get(kid, {})
				var ks := {"naam": NetProtocol.nette_naam(k.get("naam", "")), "adres": adres, "poort": int(k.get("poort", 0)),
					"spelers": int(k.get("spelers", 0)), "max": int(k.get("max", 0)), "versie": versie, "gezien": nu,
					"soort": _soort(k.get("soort")), "kaart": Kaart.geldig(k.get("kaart")), "kamer": true, "kan_maken": false, "vast": bool(k.get("vast", false))}
				anders = anders or _anders(ko, ks)
				spellen[kid] = ks
	for id: String in spellen.keys():
		if nu - int(spellen[id]["gezien"]) > WEG_NA:
			spellen.erase(id)
			anders = true
	if anders:
		gevonden_anders.emit()


static func _soort(v: Variant) -> String:
	return str(v) if str(v) in NetProtocol.SOORTEN else "vrij"


static func _anders(oud: Dictionary, s: Dictionary) -> bool:
	return oud.is_empty() or oud["spelers"] != s["spelers"] or oud["naam"] != s["naam"] or oud["kan_maken"] != s["kan_maken"]


## Een eigen spel openen op de server op dit adres. Het antwoord komt als kamer_gemaakt of kamer_fout.
## wens: {"kaart": Kaart-id, "wind": 0..4, "wind_van": rad, "race": {afstand, aftellen, zelf_start}}, elk mag ontbreken.
func maak_kamer(adres: String, naam: String, soort: String, wens := {}) -> void:
	var vraag := NetProtocol.MAAK_VRAAG + JSON.stringify({"naam": NetProtocol.nette_naam(naam), "soort": _soort(soort),
		"versie": NetProtocol.spelversie()}.merged(wens))
	for p: int in NetProtocol.ZOEK_POORTEN:
		if _udp.set_dest_address(adres, p) == OK:
			_udp.put_packet(vraag.to_utf8_buffer())


func _roep() -> void:
	var naar := ["127.0.0.1", "255.255.255.255"]
	for a in NetProtocol.eigen_adressen():   # op Windows gaat 255.255.255.255 maar over één netwerkkaart
		naar.append(a.substr(0, a.rfind(".")) + ".255")
	naar.append_array(_internet_ips())
	for ip: String in naar:
		for p: int in NetProtocol.ZOEK_POORTEN:
			if _udp.set_dest_address(ip, p) == OK:
				_udp.put_packet(NetProtocol.ZOEK_VRAAG.to_utf8_buffer())


## IP-adressen van de internetservers; een naam wordt op de achtergrond opgezocht (DNS), zonder te haperen.
func _internet_ips() -> Array[String]:
	var uit: Array[String] = []
	for a: String in internet:
		if a.is_valid_ip_address():
			uit.append(a)
			continue
		if _zoek_id.has(a):
			var id: int = _zoek_id[a]
			var st := IP.get_resolve_item_status(id)
			if st == IP.RESOLVER_STATUS_DONE:
				_ip[a] = IP.get_resolve_item_address(id)
			if st != IP.RESOLVER_STATUS_WAITING:
				IP.erase_resolve_item(id)
				_zoek_id.erase(a)
		elif str(_ip.get(a, "")) == "":
			_zoek_id[a] = IP.resolve_hostname_queue_item(a, IP.TYPE_IPV4)
		if str(_ip.get(a, "")) != "":
			uit.append(str(_ip[a]))
	return uit
