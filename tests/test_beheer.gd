extends SceneTree
## De beheerpagina van de losse server: inloggen, wie er niet bij mag, en alles wat de beheerder kan doen, met een echte
## server en spelers over het netwerk van deze computer.
## Run: godot --headless --path . --script res://tests/test_beheer.gd

const PP := 49140
const WEB := 49159
var _fouten := 0
var server := NetServer.new()
var web := BeheerWeb.new()
var map: ServerMap
var koek := ""


func _assert(goed: bool, t: String) -> void:
	print("  [PASS] " if goed else "  [FAIL] ", t)
	if not goed:
		_fouten += 1


func _initialize() -> void:
	_run.call_deferred()


func _wacht(sec: float, tot := Callable()) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		await process_frame
		if tot.is_valid() and tot.call():
			return


func _speler(naam: String, poort := PP, pas := {}) -> NetClient:
	var c := NetClient.new()
	c.set_meta("tekst", [])
	c.gemeld.connect(func(t: String) -> void: (c.get_meta("tekst") as Array).append(t))
	c.eigen_pas = pas
	root.add_child(c)
	c.verbind("127.0.0.1", poort, naam, {}, "")
	c._hallo["pas"] = BootPas.pak(pas) if not pas.is_empty() else {}
	await _wacht(6.0, func() -> bool: return c.staat == NetClient.Staat.BINNEN or c.melding != "")
	await _wacht(0.3)
	return c


## Eén vraag aan de pagina: [code, inhoud, koppen].
func _http(doe: String, pad: String, lijf: Variant = null, kop: Array = ["X-Lelievlet: beheer"]) -> Array:
	var h := HTTPRequest.new()
	root.add_child(h)
	h.timeout = 8.0
	var k := PackedStringArray(kop + (["Cookie: beheer=" + koek] if koek != "" else []))
	h.request("http://127.0.0.1:%d%s" % [WEB, pad], k, HTTPClient.METHOD_POST if doe == "POST" else HTTPClient.METHOD_GET, JSON.stringify(lijf) if lijf != null else "")
	var r: Array = await h.request_completed
	h.queue_free()
	var j := JSON.new()
	var tekst := (r[3] as PackedByteArray).get_string_from_utf8()
	return [r[1], j.data if j.parse(tekst) == OK else tekst, r[2]]


func _doe(d: Dictionary) -> String:
	var r := await _http("POST", "/api/doe", d)
	await _wacht(0.3)
	return str(r[1]["fout"])


func _run() -> void:
	print("=== Beheerpagina ===")
	var pad := ProjectSettings.globalize_path("user://test_beheer")
	map = ServerMap.new(PackedStringArray(["--map=" + pad]))
	for f: String in ["beheer.json", "server.json"]:
		DirAccess.remove_absolute(map.bestand(f))
	root.add_child(server)
	root.add_child(web)
	_assert(server.start({"poort": PP, "vindbaar": false, "naam": "Clubhuis", "kamers": NetProtocol.KAMERS}) == OK, "server start")
	web.setup(server, map, WEB)
	_assert(web.poort == WEB, "de pagina luistert")
	await _binnenkomen()
	await _spelers()
	await _woorden()
	await _spellen()
	await _instellingen()
	server.stop()
	print("DONE OK" if _fouten == 0 else "FAILED: %d" % _fouten)
	quit(1 if _fouten > 0 else 0)


func _binnenkomen() -> void:
	print("-- inloggen")
	for p: String in BeheerWeb.PAGINA:
		var r := await _http("GET", p)
		_assert(r[0] == 200 and str(r[1]).length() > 500, "pagina %s" % p)
	_assert((await _http("GET", "/api/stand"))[0] == 401 and (await _http("POST", "/api/doe", {"doe": "server", "aan": false}))[0] == 401, "zonder code zie je niets en kun je niets")
	_assert((await _http("GET", "/../project.godot"))[0] == 401 and (await _http("GET", "/beheer.json", null, []))[0] == 404, "andere bestanden geeft hij niet")
	var code: String = map.lees("beheer.json")["code"]
	_assert(code.length() == 12, "er is een code van 12 tekens")
	_assert((await _http("POST", "/api/in", {"code": code}, []))[0] == 404, "een andere website kan niets sturen")
	for i in 4:
		await _http("POST", "/api/in", {"code": "fout%d" % i})
	var goed := await _http("POST", "/api/in", {"code": code.to_upper().insert(4, " ")})
	for k: String in goed[2]:
		if k.to_lower().begins_with("set-cookie:"):
			koek = k.get_slice("beheer=", 1).get_slice(";", 0)
			_assert("HttpOnly" in k and "SameSite=Strict" in k, "de sleutel is alleen voor deze pagina")
	_assert(goed[0] == 200 and koek.length() == 64, "de goede code werkt, ook met hoofdletters en een spatie")
	_assert(not koek in map.lees_tekst("beheer.json"), "de sleutel zelf staat niet in het bestand")
	for i in 5:
		await _http("POST", "/api/in", {"code": "fout%d" % i})
	_assert((await _http("POST", "/api/in", {"code": code}))[0] == 429, "na vijf foute codes moet je wachten")
	_assert((await _http("GET", "/api/stand"))[0] == 200, "wie binnen was, blijft binnen")
	_assert(not ServerRouter.geen_eigen_adres("84.12.3.4") and ServerRouter.geen_eigen_adres("192.168.1.20") and ServerRouter.geen_eigen_adres("100.101.102.103"), "alleen adressen van het eigen netwerk en Tailscale")
	var p := StreamPeerTCP.new()
	p.connect_to_host("127.0.0.1", WEB)
	await _wacht(1.0, func() -> bool:
		p.poll()
		return p.get_status() == StreamPeerTCP.STATUS_CONNECTED)
	p.put_data("GET / HTTP/1.1\r\nContent-Length: 99999999\r\nx: ".to_utf8_buffer() + "a".repeat(20000).to_utf8_buffer())
	await _wacht(0.5)
	_assert((await _http("GET", "/api/stand"))[0] == 200, "een veel te grote vraag doet geen kwaad")


func _spelers() -> void:
	print("-- spelers")
	var pas := {"id": "%032x" % 7919, "eigenaar": "%032x" % 1, "geheim": "%064x" % 104729, "naam": "Zilvermeeuw", "nummer": "12", "beslag": SpelerProfiel.KLEUREN[1],
		"plek": 3, "versie": 3, "vuil": 0.0, "plekken": [], "deuken": []}
	var a := await _speler("Anna", PP, pas)
	var b := await _speler("Stoute naam")
	var s: Dictionary = (await _http("GET", "/api/stand"))[1]
	_assert(s["spellen"].size() == 1 and s["spellen"][0]["spelers"].size() == 2 and s["spellen"][0]["spelers"][0]["vlet"]["naam"] == "Zilvermeeuw", "de beheerder ziet beide spelers en de eigen vlet")
	_assert(await _doe({"doe": "hernoem", "spel": PP, "speler": b.mijn_id, "naam": "Anna"}) == "", "naam veranderen")
	_assert(a.spelers[b.mijn_id]["naam"] == "Anna 2" and b.spelers[b.mijn_id]["naam"] == "Anna 2", "iedereen ziet de nieuwe naam, en nooit twee dezelfde")
	b.stop()
	await _wacht(0.5)
	b = await _speler("Stoute naam")
	_assert(a.spelers[b.mijn_id]["naam"] == "Anna 2", "terugkomen met de oude naam helpt niet")
	await _doe({"doe": "bericht", "spel": PP, "speler": b.mijn_id, "tekst": "Rustig aan"})
	_assert("Beheerder: Rustig aan" in b.get_meta("tekst") and not "Beheerder: Rustig aan" in a.get_meta("tekst"), "bericht aan één speler")
	await _doe({"doe": "bericht", "tekst": "Eten"})
	_assert("Beheerder: Eten" in b.get_meta("tekst") and "Beheerder: Eten" in a.get_meta("tekst"), "bericht aan iedereen")

	var nieuw := {}
	a.pas_anders.connect(func(_p: int, d: Dictionary) -> void: nieuw.merge(d, true))
	_assert(await _doe({"doe": "bootnaam", "spel": PP, "speler": a.mijn_id, "naam": "Waterrat"}) == "" and nieuw.get("naam") == "Waterrat" and nieuw.get("nieuwe_naam") == true, "de eigenaar krijgt de nieuwe bootnaam")
	_assert(b.passen.values().any(func(p: Dictionary) -> bool: return p["naam"] == "Waterrat"), "de anderen ook")
	await _doe({"doe": "bootnaam_af", "spel": PP, "speler": a.mijn_id})
	_assert(b.passen.values().any(func(p: Dictionary) -> bool: return p["naam"] == NaamFilter.NEUTRAAL), "een bootnaam weghalen")

	var w := server.wereld
	w.neem_thor(a.mijn_id)
	w.neem_rib(b.mijn_id)
	await _doe({"doe": "thor", "spel": PP})
	await _doe({"doe": "rib_weg", "spel": PP, "speler": b.mijn_id})
	_assert(w.stuurman == 0 and w.thor_vast and w.ribs.is_empty(), "de Thor terug in de haven en een RIB opruimen")
	_assert(w.neem_avontuur(a.mijn_id), "Anna stuurt de Avontuur")
	await _doe({"doe": "avontuur", "spel": PP})
	_assert(w.avontuur_man == 0 and w.avontuur_vast, "de Avontuur terug in de haven")
	await _doe({"doe": "haven", "spel": PP, "speler": b.mijn_id})
	_assert(not (w.boten[b.mijn_id]["moor"] as Dictionary).is_empty() and not b.moor.is_empty(), "een boot aan de steiger leggen")

	_assert(await _doe({"doe": "weg", "spel": PP, "speler": b.mijn_id, "minuten": 10}) == "", "wegsturen")
	await _wacht(1.0, func() -> bool: return b.melding != "")
	_assert("10 minuten" in b.melding and not a.spelers.values().any(func(x: Dictionary) -> bool: return x["naam"] == "Anna 2"), "de speler is eruit en ziet waarom")
	var c := await _speler("Iemand")
	_assert(c.staat != NetClient.Staat.BINNEN and "minuten" in c.melding, "hetzelfde apparaat komt er niet in")
	var st: Dictionary = (await _http("GET", "/api/stand"))[1]
	_assert(st["blok"].size() == 1 and st["log"][0][2] == "Anna 2 is weggestuurd (10 minuten)" and st["blok"][0]["naam"] == "Anna 2", "blokkade en gebeurtenissen staan op de pagina")
	await _doe({"doe": "toelaten", "ip": st["blok"][0]["ip"]})
	c = await _speler("Iemand")
	_assert(c.staat == NetClient.Staat.BINNEN, "weer toegelaten")
	_assert(await _doe({"doe": "hernoem", "spel": PP, "speler": 5, "naam": "X"}) != "" and await _doe({"doe": "weg", "spel": 3, "speler": 5}) != "" and await _doe({"doe": "x", "spel": PP}) != ""
		and await _doe({"spel": [], "speler": {}, "doe": 4}) != "", "onzin wordt geweigerd")
	a.stop()
	c.stop()
	await _wacht(0.5)


func _spellen() -> void:
	print("-- spellen en races")
	_assert(await _doe({"doe": "nieuw_spel", "soort": "race", "naam": "Vrijdag", "wind": 3, "wind_van": 270, "blijft": true, "race": {"afstand": 160, "aftellen": 30, "zelf_start": true}}) == "", "een race openen")
	var k: NetServer = server.kamers.values()[0]
	_assert(k.inst["naam"] == "Vrijdag" and k.race.afstand == 160 and k.race.aftellen == 30 and k.race.zelf_start and k.wereld.windstand == 3, "met de gekozen wind en baan")
	var a := await _speler("Anna", k.poort)
	await _doe({"doe": "race", "spel": k.poort, "aftellen": 60, "start": true})
	_assert(k.race.fase == NetRace.Fase.AFTELLEN and int(a.race["fase"]) == NetRace.Fase.AFTELLEN and k.race.aftellen == 60, "de beheerder start de race")
	await _doe({"doe": "race", "spel": k.poort, "opnieuw": true})
	_assert(k.race.fase == NetRace.Fase.WACHT, "en legt iedereen weer klaar")
	await _doe({"doe": "spel", "spel": k.poort, "naam": "Zaterdag", "wind": 1, "wind_van": 90, "max": 4})
	await _wacht(1.5)
	_assert(k.inst["naam"] == "Zaterdag" and k.inst["max"] == 4 and k.wereld.windstand == 1, "naam, wind en aantal zeilers aanpassen")
	var vast: Array = map.lees("beheer.json")["spellen"]
	_assert(vast.size() == 1 and vast[0]["naam"] == "Zaterdag" and int(vast[0]["race"]["afstand"]) == 160, "een vast spel wordt bewaard")
	var tweede := NetServer.new()
	root.add_child(tweede)
	tweede.start({"poort": PP + 40, "vindbaar": false})
	var web2 := BeheerDaden.new(tweede, map)
	web2.gegevens = map.lees("beheer.json")
	web2.open_vaste_spellen()
	var terug: NetServer = tweede.kamers.values()[0]
	_assert(terug.inst["naam"] == "Zaterdag" and terug.race.afstand == 160 and terug.wereld.windstand == 1 and not terug.inst["stop_als_leeg"], "en staat er na een herstart weer")
	tweede.stop()
	var derde := NetServer.new()
	root.add_child(derde)
	derde.start({"poort": PP + 60, "vindbaar": false})
	derde.open_kaarten()
	var ks: Array = derde.kamers.values()
	_assert(ks.size() == 1 and ks[0].inst["kaart"] == Kaart.HARDERHAVEN and not ks[0].inst["stop_als_leeg"] and derde._wie_ben_ik()["kamers"][0]["vast"], "naast de plas staat de server van de Scouting Zeilschool altijd open")
	var web3 := BeheerDaden.new(derde, map)
	web3._bewaar_vaste()
	_assert((web3.gegevens["spellen"] as Array).is_empty(), "die opent de server zelf, dus hij komt niet dubbel na een herstart")
	derde.stop()
	_assert(await _doe({"doe": "sluit", "spel": k.poort}) == "", "sluiten")
	await _wacht(2.0)
	_assert(server.kamers.is_empty() and "beheerder" in a.melding and (map.lees("beheer.json")["spellen"] as Array).is_empty(), "het spel is weg en de speler weet waarom")


func _woorden() -> void:
	print("-- verboden woorden")
	var extra := FileAccess.get_file_as_string(NaamFilter.EXTRA) if FileAccess.file_exists(NaamFilter.EXTRA) else ""      # die van deze computer straks terugzetten
	NetVletten.pad = "user://test_beheer_vletten.dat"
	var a := await _speler("Kwibus")
	_assert(await _doe({"doe": "woord_erbij", "woord": "kwibus"}) == "" and a.spelers[a.mijn_id]["naam"] != "Kwibus", "een verboden woord verdwijnt meteen uit de namen")
	_assert((await _http("GET", "/api/stand"))[1]["woorden"].has("kwibus"), "het staat in de lijst")
	await _doe({"doe": "woord_weg", "woord": "kwibus"})
	_assert(not NaamFilter.ongepast("kwibus") and NaamFilter.ongepast("hoer") and not "kwibus" in NaamFilter.eigen_woorden(), "weer toestaan; de rest van het filter blijft werken")
	NetVletten.pad = ""
	DirAccess.remove_absolute("user://test_beheer_vletten.dat")
	if extra == "":
		DirAccess.remove_absolute(NaamFilter.EXTRA)
	else:
		var f := FileAccess.open(NaamFilter.EXTRA, FileAccess.WRITE)
		f.store_string(extra)
		f.close()
	a.stop()
	await _wacht(0.3)


func _instellingen() -> void:
	print("-- server")
	_assert(await _doe({"doe": "server", "eigen_spellen": false, "wind": 4, "poort": 1234}) == "", "instellingen opslaan")
	var i := map.instellingen()
	_assert(i["eigen_spellen"] == false and i["wind"] == 4 and i["poort"] == NetProtocol.POORT, "in server.json, maar nooit een andere poort")
	server.inst["kamers"] = 0
	_assert(server._maak_kamer("1.2.3.4", '{"versie": "%s"}' % NetProtocol.spelversie()).has("fout"), "spelers mogen dan geen eigen spel openen")
	_assert(await _doe({"doe": "nieuw_spel", "soort": "vrij"}) == "" and server.kamers.size() == 1, "de beheerder wel")
	server.stop()
	var s: Dictionary = (await _http("GET", "/api/stand"))[1]
	_assert(s["aan"] == false and s["spellen"].is_empty() and await _doe({"doe": "nieuw_spel"}) != "", "de pagina blijft werken als de server uit staat")
	var oud := koek
	var r := await _http("POST", "/api/code", {})
	_assert(str(r[1]["code"]).length() == 12 and (await _http("GET", "/api/stand"))[0] == 401, "een nieuwe code logt iedereen uit")
	koek = oud
	_assert((await _http("GET", "/api/stand"))[0] == 401, "ook de oude sleutel werkt niet meer")
