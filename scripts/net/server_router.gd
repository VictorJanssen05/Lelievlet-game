class_name ServerRouter
extends Node
## Zet de poorten van de server zelf open in de router (UPnP), zodat spelers van buiten meedoen zonder dat
## iemand in de router hoeft te zoeken. Leest ook het internetadres van de router uit. Draait op de achtergrond
## (het zoeken naar de router duurt een paar seconden) en herhaalt elk half uur: sommige routers vergeten het.

const ELKE := 1800.0           # s tussen twee pogingen
const DUUR := 7200             # s dat de router de poorten openhoudt (0 = altijd vergeten sommige routers)

var adres := ""                # internetadres van deze server, of "" als het niet lukt
var tekst := "Router nog niet gevraagd"
var poorten: Array[int] = []

var _draad: Thread
var _wacht := 2.0              # eerst even de server laten starten
var _uitkomst: Dictionary = {}
var _slot := Mutex.new()


func _process(dt: float) -> void:
	_slot.lock()
	if not _uitkomst.is_empty():
		adres = str(_uitkomst["adres"])
		tekst = str(_uitkomst["tekst"])
		_uitkomst = {}
	_slot.unlock()
	if _draad != null and not _draad.is_alive():
		_draad.wait_to_finish()
		_draad = null
	_wacht -= dt
	if _wacht <= 0.0 and _draad == null and not poorten.is_empty():
		_wacht = ELKE
		_draad = Thread.new()
		_draad.start(_vraag_router.bind(poorten.duplicate()))


func _exit_tree() -> void:
	if _draad != null:
		_draad.wait_to_finish()


## Draait in een eigen draad: router zoeken, poorten openzetten, internetadres opvragen.
func _vraag_router(p: Array[int]) -> void:
	var u := UPNP.new()
	var uit := {"adres": "", "tekst": ""}
	if u.discover(3000, 2) != UPNP.UPNP_RESULT_SUCCESS or u.get_gateway() == null or not u.get_gateway().is_valid_gateway():
		uit["tekst"] = "De router laat de server de poorten niet zelf openzetten (UPnP uit of niet gevonden)."
	else:
		var mis: Array[int] = []
		for q in p:
			if u.add_port_mapping(q, q, "Lelievlet Server", "UDP", DUUR) != UPNP.UPNP_RESULT_SUCCESS:
				mis.append(q)
		var ip := u.query_external_address()
		if not mis.is_empty():
			uit["tekst"] = "De router weigert UDP-poort %s. Zet die met de hand door naar deze computer." % ", ".join(mis.map(func(x: int) -> String: return str(x)))
		elif ip == "" or not ip.is_valid_ip_address():
			uit["tekst"] = "Poorten staan open, maar de router geeft geen internetadres."
		elif geen_eigen_adres(ip):
			uit["tekst"] = "Je internetprovider geeft deze aansluiting geen eigen internetadres (%s). Van buitenaf meedoen kan zo niet." % ip
		else:
			uit["adres"] = ip
			uit["tekst"] = "Poorten staan open in de router."
	_slot.lock()
	_uitkomst = uit
	_slot.unlock()


## Adressen die niet van buitenaf te bereiken zijn: eigen netwerk, of een gedeeld adres van de provider (CGNAT).
static func geen_eigen_adres(ip: String) -> bool:
	var d := ip.split(".")
	if d.size() != 4:
		return false
	var a := int(d[0]); var b := int(d[1])
	return a == 10 or a == 127 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b <= 31) or (a == 100 and b >= 64 and b <= 127) or (a == 169 and b == 254)
