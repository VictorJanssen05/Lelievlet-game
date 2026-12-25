class_name BeheerDaden
extends RefCounted
## Wat de beheerder op de beheerpagina ziet (stand) en kan doen (doe). Weet niets van het web; dat doet BeheerWeb.
## Een spel wordt aangewezen met zijn poort, een speler met zijn nummer in dat spel.

const MAX_BLOK := 24 * 60       # minuten

var server: NetServer
var map: ServerMap
var gegevens := {}              # beheer.json; hier alleen "spellen": wat altijd open blijft
var bewaar := Callable()


func _init(s: NetServer, m: ServerMap) -> void:
	server = s
	map = m


func _aan() -> bool:
	return server._enet != null


func _spellen() -> Array:
	return ([server] + server.kamers.values()).filter(func(s: NetServer) -> bool: return not s.inst.has("gaat_dicht")) if _aan() else []


# ------------------------------------------------------------------ kijken
func stand() -> Dictionary:
	var blok := []
	for ip: String in NetServer.geblokkeerd.keys():
		if NetServer.blok_minuten(ip) > 0:
			blok.append({"ip": ip, "naam": NetServer.geblokkeerd[ip]["naam"], "minuten": NetServer.blok_minuten(ip)})
		else:
			NetServer.geblokkeerd.erase(ip)
	var log := NetServer.logboek.duplicate()
	log.reverse()
	return {"aan": _aan(), "versie": Launcher.version_text(), "server": map.instellingen(), "adressen": NetProtocol.eigen_adressen(),
		"spellen": _spellen().map(_spel), "vol": server.kamers.size() >= NetProtocol.KAMERS, "blok": blok, "log": log, "woorden": NaamFilter.eigen_woorden(),
		"keuzes": {"wind": MenuCatalog.WIND_BFT, "afstand": NetRace.AFSTANDEN, "aftellen": NetRace.AFTELLEN, "max": NetProtocol.MAX_SPELERS,
			"naam_max": NetProtocol.NAAM_MAX, "bootnaam_max": NaamFilter.MAX}}


func _spel(s: NetServer) -> Dictionary:
	var w := s.wereld.wind()
	var uit := {"poort": s.poort, "hoofd": s == server, "naam": s.inst["naam"], "soort": s.inst["soort"], "kaart": s.inst["kaart"], "blijft": not s.inst["stop_als_leeg"],
		"max": s.inst["max"], "wind": w["stand"], "wind_van": roundi(rad_to_deg(float(w["van"]))) % 360,
		"spelers": s.spelers.keys().map(func(id: int) -> Dictionary: return _speler(s, id))}
	if s.race != null:
		var r := s.race
		uit["race"] = {"fase": int(r.fase), "aftellen": r.aftellen, "afstand": r.afstand, "zelf_start": r.zelf_start, "baan": not r.baan.is_empty(),
			"klok": roundi((s.wereld.tik - r.start_tik) * NetProtocol.TIK) if r.start_tik > 0 else 0, "uitslag": r.uitslag}
	else:
		uit["thor_weg"] = not s.wereld.thor_vast
		uit["avontuur_weg"] = not s.wereld.avontuur_vast
		uit["motorboten_weg"] = s.wereld.motorboten.filter(func(m: NetMotorboot) -> bool: return not m.vast).map(func(m: NetMotorboot) -> String: return m.soort)
	return uit


func _speler(s: NetServer, id: int) -> Dictionary:
	var w := s.wereld
	var b: Dictionary = w.boten[id]
	var waar := "vaart"
	if id == w.stuurman:
		waar = "stuurt de Thor"
	elif id == w.avontuur_man:
		waar = "stuurt de Avontuur"
	elif w.motorboot_van(id) != null:
		waar = "vaart in de %s" % Bijboot.naam(w.motorboot_van(id).soort)
	elif w.bemant_rib(id):
		waar = "vaart in de RIB"
	elif not (b["loper"] as Dictionary).is_empty():
		waar = "loopt rond"
	elif bool(b["droog"]):
		waar = "boot op de kant"
	elif not (b["moor"] as Dictionary).is_empty():
		waar = "ligt vast"
	var uit := {"id": id, "naam": s.spelers[id]["naam"], "waar": waar, "host": bool(s._bekend[id]["beheerder"]), "rib": w.ribs.has(id),
		"minuten": int((NetProtocol.nu_ms() - int(s._bekend[id]["sinds"])) / 60000.0), "boot": Vloot.BOTEN[maxi(0, int(w.haven.van.get(id, 0)))]["naam"]}
	if w.vletten.van.has(id):
		var p: Dictionary = w.vletten.van[id]
		uit["vlet"] = {"naam": p["naam"], "nummer": p["nummer"], "verborgen": p["neutraal"], "gemeld": w.vletten.gemeld(id)}
	return uit


# ------------------------------------------------------------------ doen
## Voert één opdracht van de pagina uit. Geeft "" of waarom het niet kan.
func doe(d: Dictionary) -> String:
	var wat := str(d.get("doe", ""))
	match wat:
		"server":
			return _server(d)
		"woord_erbij":
			return _woord(str(d.get("woord", "")))
		"woord_weg":
			NaamFilter.haal_weg(str(d.get("woord", "")))
			return ""
		"toelaten":
			NetServer.geblokkeerd.erase(str(d.get("ip", "")))
			return ""
	if not _aan():
		return "De server staat uit."
	if wat == "nieuw_spel":
		return _nieuw_spel(d)
	if wat == "bericht" and not d.has("spel"):
		for s: NetServer in _spellen():
			_bericht(s, d)
		return ""
	var s: NetServer = server if _getal(d, "spel") == server.poort else server.kamers.get(_getal(d, "spel"))
	if s == null:
		return "Dat spel is er niet meer."
	if d.has("speler"):
		var id := _getal(d, "speler")
		return _met_speler(s, id, wat, d) if s.spelers.has(id) else "Die speler is al weg."
	return _met_spel(s, wat, d)


static func _getal(d: Dictionary, k: String, anders := -1) -> int:
	var v: Variant = d.get(k)
	return int(v) if (v is float or v is int) and is_finite(float(v)) and absf(float(v)) < 4e9 else anders


func _server(d: Dictionary) -> String:
	var n := map.instellingen().duplicate()
	for k: String in ["aan", "vindbaar", "eigen_spellen", "naam", "max", "wind", "wind_van"]:      # de poort niet: dan vindt niemand hem meer
		if d.has(k):
			n[k] = d[k]
	return "" if map.schrijf("server.json", ServerMap.nette_instellingen(n)) else "Opslaan lukt niet: geen toegang tot " + map.bestand("server.json")


func _woord(woord: String) -> String:
	if not NaamFilter.voeg_toe(woord.left(NaamFilter.MAX), NetVletten.pad != ""):
		return "Een woord heeft minstens 3 letters."
	for s: NetServer in _spellen():
		s.wereld.vletten.keur_opnieuw()
		s._bezorg()
		s._keur_spelers()
	return ""


func _nieuw_spel(d: Dictionary) -> String:
	var soort := "race" if d.get("soort") == "race" else "vrij"
	var naam := str(d.get("naam", "")).strip_edges()
	var k := server.open_kamer({"naam": NetProtocol.nette_naam(naam) if naam != "" else ("Race" if soort == "race" else "Vrij zeilen"), "soort": soort, "kaart": Kaart.geldig(d.get("kaart")),
		"wind": _getal(d, "wind", 2), "wind_van": deg_to_rad(_getal(d, "wind_van", 225)), "race": d["race"] if d.get("race") is Dictionary else {}, "stop_als_leeg": d.get("blijft") != true})
	if k == null:
		return "Er kan geen spel meer bij: er zijn er al %d open." % server.kamers.size()
	_bewaar_vaste()
	return ""


## Na een herstart van de server (ook na een update) staan de vaste spellen er weer.
func open_vaste_spellen() -> void:
	for x: Variant in gegevens.get("spellen", []):
		if x is Dictionary:
			var s: Dictionary = x
			server.open_kamer({"naam": NetProtocol.nette_naam(s.get("naam", "")), "soort": str(s.get("soort", "vrij")), "kaart": Kaart.geldig(s.get("kaart")), "wind": _getal(s, "wind", 2),
				"wind_van": deg_to_rad(_getal(s, "wind_van", 225)), "race": s["race"] if s.get("race") is Dictionary else {}, "stop_als_leeg": false})


func _bewaar_vaste() -> void:
	var uit := []
	for s: NetServer in server.kamers.values():
		if not s.inst["stop_als_leeg"] and not s.inst["vast"]:      # de vaste vaargebieden opent de server zelf (open_kaarten)
			var x := _spel(s)
			var r := {}
			for k: String in ["aftellen", "afstand", "zelf_start"] if s.race != null else []:
				r[k] = x["race"][k]
			uit.append({"naam": x["naam"], "soort": x["soort"], "kaart": x["kaart"], "wind": x["wind"], "wind_van": x["wind_van"], "race": r})
	gegevens["spellen"] = uit
	if bewaar.is_valid():
		bewaar.call()


func _bericht(s: NetServer, d: Dictionary) -> void:
	var tekst := str(d.get("tekst", "")).strip_edges().left(200)
	for id: int in ([_getal(d, "speler")] if d.has("speler") else s.spelers.keys()):
		s._zeg(id, "Beheerder: " + tekst)


func _met_spel(s: NetServer, wat: String, d: Dictionary) -> String:
	match wat:
		"bericht":
			_bericht(s, d)
		"spel":
			if s == server:
				return _server(d)
			if str(d.get("naam", "")).strip_edges() != "":
				s.inst["naam"] = NetProtocol.nette_naam(d["naam"])
			if d.has("max"):
				s.inst["max"] = clampi(_getal(d, "max", 8), 1, NetProtocol.MAX_SPELERS)
			if d.get("blijft") is bool:
				s.inst["stop_als_leeg"] = not d["blijft"]
			var w := s.wereld.wind()
			var stand := clampi(_getal(d, "wind", int(w["stand"])), 0, NetWereld.WINDKRACHT.size() - 1)
			var van := deg_to_rad(_getal(d, "wind_van")) if d.has("wind_van") else float(w["van"])
			if stand != int(w["stand"]) or absf(angle_difference(van, float(w["van"]))) > 0.01:
				s.zet_wind(stand, van)
		"race":
			if s.race == null:
				return "Dit spel is geen race."
			s.race.opdracht(s.wereld, d)
		"sluit":
			if s == server:
				return "Het hoofdspel sluit je door de server uit te zetten."
			s.inst.merge({"stop_als_leeg": true, "max": 0, "gaat_dicht": true}, true)
			for id: int in s.spelers.keys():
				s.stuur_weg(id, 0)
			s.get_tree().create_timer(1.5).timeout.connect(s.stop.bind("gesloten door de beheerder"))      # eerst komt de reden nog aan
		"thor":
			if s.race != null:
				return "Bij een race vaart de Thor niet."
			s.wereld.laat_thor(s.wereld.stuurman)
			s.wereld.zet_thor_thuis()
		"avontuur":
			s.wereld.laat_avontuur(s.wereld.avontuur_man)
			s.wereld.avontuur_naar_huis()
			s.wereld.zet_vast()
		"baldur", "whaly", "animal":
			var m := s.wereld.motorboot(str(d["doe"]))
			if m == null:
				return "Die boot ligt hier niet."
			m.laat()
			m.naar_huis()
			s.wereld.zet_vast()
		_:
			return "Dat kan niet."
	if s != server:
		_bewaar_vaste()
	return ""


func _met_speler(s: NetServer, id: int, wat: String, d: Dictionary) -> String:
	var vletten := s.wereld.vletten
	match wat:
		"bericht":
			_bericht(s, d)
		"hernoem":
			if str(d.get("naam", "")).strip_edges() == "":
				return "Vul een naam in."
			s.hernoem(id, str(d["naam"]))
		"weg":
			s.stuur_weg(id, clampi(_getal(d, "minuten", 0), 0, MAX_BLOK))
		"haven":
			if s.race != null:
				s.race.erbij(s.wereld, id)
			else:
				s._stuur(id, NetProtocol.pak(NetProtocol.LIGPLAATS, s.wereld.naar_steiger(id)))
		"rib_weg":
			s.wereld.laat_rib(id, true)
		"bootnaam":
			var fout := NaamFilter.oordeel(d.get("naam"))
			if not vletten.van.has(id) or fout != "":
				return fout if fout != "" else "Deze speler heeft hier geen eigen vlet."
			vletten.hernoem(id, d["naam"])
			s._bezorg()
		"bootnaam_af":
			if not vletten.keur_af(id):
				return "Deze speler heeft hier geen eigen vlet."
			s._bezorg()
		_:
			return "Dat kan niet."
	return ""
