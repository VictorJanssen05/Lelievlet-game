class_name NetZoeker
extends Node
## Zoekt spellen op dezelfde wifi: roept elke seconde "wie is er?" en verzamelt de antwoorden.
## Alleen wie een spel openzet hoeft dus iets in de firewall toe te staan, meedoen kan zo.

signal gevonden_anders

const WEG_NA := 3500   # ms zonder antwoord

var spellen := {}      # server-id -> {naam, adres, poort, spelers, max, versie, gezien}
var _udp := PacketPeerUDP.new()
var _volgende := 0


func _ready() -> void:
	_udp.set_broadcast_enabled(true)
	_udp.bind(0)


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
		if b.size() > 1024:
			continue
		var d: Variant = JSON.parse_string(b.get_string_from_utf8())
		if not (d is Dictionary) or not d.has("lelievlet"):
			continue
		var id := str(d.get("id", ip))
		var oud: Dictionary = spellen.get(id, {})
		# dezelfde server kan via twee wegen antwoorden: het eerste adres houden
		var s := {"naam": NetProtocol.nette_naam(d.get("naam", "")), "adres": oud.get("adres", ip), "poort": int(d.get("poort", NetProtocol.POORT)),
			"spelers": int(d.get("spelers", 0)), "max": int(d.get("max", 0)), "versie": str(d.get("versie", "")).left(20), "gezien": nu}
		anders = anders or oud.is_empty() or oud["spelers"] != s["spelers"] or oud["naam"] != s["naam"]
		spellen[id] = s
	for id: String in spellen.keys():
		if nu - int(spellen[id]["gezien"]) > WEG_NA:
			spellen.erase(id)
			anders = true
	if anders:
		gevonden_anders.emit()


func _roep() -> void:
	var naar := ["127.0.0.1", "255.255.255.255"]
	for a in NetProtocol.eigen_adressen():   # op Windows gaat 255.255.255.255 maar over één netwerkkaart
		naar.append(a.substr(0, a.rfind(".")) + ".255")
	for ip: String in naar:
		for p: int in NetProtocol.ZOEK_POORTEN:
			if _udp.set_dest_address(ip, p) == OK:
				_udp.put_packet(NetProtocol.ZOEK_VRAAG.to_utf8_buffer())
