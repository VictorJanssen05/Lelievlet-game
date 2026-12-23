extends SceneTree
## Persoonlijke vletten bij samen zeilen: naam, kleur en schade naar iedereen, wie later komt ziet alles, en de server
## houdt vals spel tegen. Een echte server met spelers zonder beeld, over het echte netwerk van deze computer.
## Run: godot --headless --path . --script res://tests/test_net_vlet.gd

const PP := 49120
var _fouten := 0
var server := NetServer.new()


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


func _pas(n: int, naam: String, plek: int) -> Dictionary:
	return {"id": "%032x" % (n * 7919), "eigenaar": "%032x" % n, "geheim": "%064x" % (n * 104729), "naam": naam, "nummer": "00%d" % n, "beslag": SpelerProfiel.KLEUREN[n],
		"plek": plek, "versie": 3, "vuil": 0.2, "plekken": [], "deuken": []}


func _speler(naam: String, pas: Dictionary, sleutel := "", plek := 3) -> NetClient:
	var c := NetClient.new()
	c.set_meta("tekst", [])
	c.set_meta("klap", {})
	c.gemeld.connect(func(t: String) -> void: (c.get_meta("tekst") as Array).append(t))
	c.pas_anders.connect(func(_p: int, d: Dictionary) -> void:
		if d.has("klap"):
			c.set_meta("klap", d))
	c.eigen_pas = pas
	root.add_child(c)
	c.verbind("127.0.0.1", PP, naam, {}, sleutel)
	if pas.is_empty():
		c._hallo["pas"] = {}
	c._hallo["boot"] = plek
	await _wacht(6.0, func() -> bool: return c.staat == NetClient.Staat.BINNEN)
	await _wacht(0.3)
	return c


func _van(kijker: NetClient, wie: NetClient) -> Dictionary:
	for p: Dictionary in kijker.passen.values():
		if int(p["speler"]) == wie.mijn_id:
			return p
	return {}


func _zelfde(a: Dictionary, b: Dictionary) -> bool:
	return BootPas.pak_schade(a["plekken"], a["deuken"]) == BootPas.pak_schade(b["plekken"], b["deuken"])


func _klap(v: float, x := 0.5) -> Dictionary:
	return {"soort": "klap", "mat": "staal", "e": 0.5 * 600.0 * v * v, "imp": 600.0 * v, "v": v, "vt": 0.1, "x": x, "z": -0.9, "nx": 0.0, "nz": 1.0}


func _te_voet(x: float, z: float) -> Dictionary:
	return {"te_voet": true, "schip": 0, "houding": "stand", "x": x, "y": 0.5, "z": z, "yaw": 0.0, "speed": 0.0, "vast": true, "droog": false}


func _run() -> void:
	print("=== Persoonlijke vletten bij samen zeilen ===")
	_inpakken()
	root.add_child(server)
	_assert(server.start({"poort": PP, "sleutel": "baas", "vindbaar": false}) == OK, "server start")
	var a := await _speler("Anna", _pas(1, "Zilvermeeuw", 3), "baas")
	var b := await _speler("Bas", _pas(2, "Waterrat", 3))
	await _samen(a, b)
	await _schade(a, b)
	var c := await _speler("Cas", _pas(4, "K u t b o o t", 5))
	await _namen(a, b, c)
	await _vals(a, b, c)
	await _echt_botsen(a, b)
	await _weg_en_terug(a, b)
	for x: NetClient in [a, b, c]:
		x.stop()
	server.stop()
	print("DONE OK" if _fouten == 0 else "FAILED: %d" % _fouten)
	quit(1 if _fouten > 0 else 0)


func _inpakken() -> void:
	var st := {"plekken": [], "deuken": []}
	for i in 400:
		SchadeSysteem.verwerk(st, _klap(0.5 + (i % 17) * 0.15, -2.3 + fmod(i * 0.37, 4.6)).merged({"z": 0.9 if i % 2 == 0 else -0.9}, true), 1700000000 + i)
	var ruw := BootPas.pak_schade(st["plekken"], st["deuken"])
	var terug := BootPas.lees_schade(ruw)
	_assert(st["plekken"].size() > 25 and terug["plekken"].size() == st["plekken"].size() and terug["deuken"].size() == st["deuken"].size() and BootPas.pak_schade(terug["plekken"], terug["deuken"]) == ruw,
		"%d plekken en %d deuken heen en terug in %d bytes" % [st["plekken"].size(), st["deuken"].size(), ruw.size()])
	var vol := _pas(9, "Naam van vierentwintig12", 2)
	vol.merge(st, true)
	_assert(NetProtocol.pak(NetProtocol.HALLO, {"pas": BootPas.pak(vol), "look": {"x": "y".repeat(1000)}}).size() < NetProtocol.MAX_BERICHT, "ook een vlet vol schade past in één bericht")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var goed := true
	for i in 400:
		var r := PackedByteArray()
		for k in rng.randi_range(0, 120):
			r.append(rng.randi() & 255)
		if r.size() > 1 and i % 2 == 0:
			r[0] = 1
			r.resize(1 + 28 + 1 + 25)
			r[29] = 1
		var u := BootPas.lees_schade(r)
		for p: Dictionary in u["plekken"] + u["deuken"]:
			goed = goed and absf(p["p"][0]) < 3.2 and p["r"] <= 0.33
	_assert(goed, "willekeurige bytes geven nooit onmogelijke schade")


func _samen(a: NetClient, b: NetClient) -> void:
	var p := _van(b, a)
	_assert(p.get("naam") == "Zilvermeeuw" and p.get("nummer") == "001" and p.get("beslag") == SpelerProfiel.KLEUREN[1], "Bas ziet naam, zeilnummer en beslag van Anna")
	var q := _van(a, b)
	_assert(q.get("naam") == "Waterrat" and int(q["plek"]) != int(p["plek"]), "Anna ziet de vlet van Bas, op een andere plek in de vloot")
	_assert(not p.has("geheim") and not q.has("geheim"), "de geheime sleutel gaat niet rond")


func _schade(a: NetClient, b: NetClient) -> void:
	server.wereld.vletten.botsing(a.mijn_id, _klap(2.2))
	await _wacht(0.4)
	var p := _van(b, a)
	_assert(not p["deuken"].is_empty() and not p["plekken"].is_empty() and _zelfde(p, _van(a, a)), "een harde klap: deuk en lakschade bij allebei gelijk")
	_assert(int(p["versie"]) == 4 and int((a.get_meta("klap") as Dictionary).get("niveau", 0)) >= 3 and (b.get_meta("klap") as Dictionary).is_empty(), "alleen Anna krijgt de uitleg")
	_assert(_van(b, b)["plekken"].is_empty() and _van(b, b)["deuken"].is_empty(), "de vlet van Bas blijft gaaf")
	var laat := await _speler("Laat", {})
	_assert(_zelfde(_van(laat, a), p) and laat.passen.size() == 2, "wie later komt ziet de schade ook, en vaart zonder eigen vlet in een clubvlet")
	laat.stop()
	await _wacht(0.3)


func _namen(a: NetClient, b: NetClient, c: NetClient) -> void:
	_assert(_van(a, c)["naam"] == NaamFilter.NEUTRAAL and _van(c, c).get("afgekeurd", false), "een vieze naam uit een aangepast spel komt niet verder dan de server")
	c.eigen_pas.merge({"naam": "Bruinvis", "versie": 4}, true)
	c.stuur_pas()
	await _wacht(0.4)
	_assert(_van(a, c)["naam"] == "Bruinvis", "een nette naam gaat wel door")
	b.vraag("keur_naam_af", {"wie": c.mijn_id})
	b.vraag("woord", {"woord": "bruinvis"})
	await _wacht(0.4)
	_assert(_van(a, c)["naam"] == "Bruinvis", "wie geen beheerder is kan niets afkeuren")
	b.vraag("meld_naam", {"wie": c.mijn_id})
	b.vraag("meld_naam", {"wie": c.mijn_id})
	await _wacht(0.4)
	_assert((a.get_meta("tekst") as Array).filter(func(t: String) -> bool: return "Bruinvis" in t).size() == 1, "de beheerder hoort één keer dat Bas een naam meldt")
	a.vraag("keur_naam_af", {"wie": c.mijn_id})
	await _wacht(0.4)
	_assert(_van(b, c)["naam"] == NaamFilter.NEUTRAAL and _van(c, c).get("afgekeurd", false), "de beheerder keurt hem af: iedereen ziet een neutrale naam")
	c.eigen_pas["versie"] = 5
	c.stuur_pas()
	await _wacht(0.4)
	_assert(_van(b, c)["naam"] == NaamFilter.NEUTRAAL, "dezelfde naam nog eens proberen helpt niet")
	c.eigen_pas.merge({"naam": "Snorrebaard", "versie": 6}, true)
	c.stuur_pas()
	await _wacht(0.4)
	_assert(_van(b, c)["naam"] == "Snorrebaard", "een andere naam wel")
	a.vraag("woord", {"woord": "snorrebaard"})
	await _wacht(0.4)
	_assert(_van(b, c)["naam"] == NaamFilter.NEUTRAAL, "een nieuw verboden woord geldt meteen")
	# bijnamen: de server keurt ze zelf, want een aangepast spel stuurt alles
	var vies := await _speler("N1ga", {})
	_assert(a.spelers[vies.mijn_id]["naam"] == NetServer.ZEILER, "een vieze bijnaam komt niet verder dan de server")
	_assert((vies.get_meta("tekst") as Array).any(func(t: String) -> bool: return t.begins_with(NaamFilter.AFGEKEURD_SPELER)), "en de speler hoort waarom")
	vies.stop()
	var net_ := await _speler("Kwibus", {})
	_assert(a.spelers[net_.mijn_id]["naam"] == "Kwibus", "een nette bijnaam blijft staan")
	a.vraag("woord", {"woord": "kwibus"})
	await _wacht(0.4)
	_assert(a.spelers[net_.mijn_id]["naam"].begins_with(NetServer.ZEILER), "een nieuw verboden woord geldt ook meteen voor bijnamen")
	net_.stop()
	await _wacht(0.3)


func _vals(a: NetClient, b: NetClient, c: NetClient) -> void:
	var voor := _van(b, a)
	var was := BootPas.pak_schade(voor["plekken"], voor["deuken"])
	# Bas doet zich voor als Anna
	var nep: Dictionary = a.eigen_pas.duplicate()
	nep.merge({"geheim": b.eigen_pas["geheim"], "naam": "Gestolen", "versie": 99}, true)
	b.vraag("pas", {"pas": BootPas.pak(nep)})
	b.vraag("schade", {"plek": voor["plek"], "schade": PackedByteArray([0, 0])})
	await _wacht(0.4)
	_assert(_van(b, a)["naam"] == "Zilvermeeuw" and BootPas.pak_schade(_van(b, a)["plekken"], _van(b, a)["deuken"]) == was, "een ander kan naam en schade van Anna niet veranderen")
	# Anna poetst haar schade weg terwijl ze op het water ligt
	a.eigen_pas.merge({"versie": 20, "plekken": [], "deuken": []}, true)
	a.stuur_pas()
	await _wacht(0.4)
	_assert(BootPas.pak_schade(_van(b, a)["plekken"], _van(b, a)["deuken"]) == was and _zelfde(_van(a, a), _van(b, a)), "op het water repareren telt niet; Anna krijgt haar schade terug")
	# in de loods wel
	server.wereld.boten[a.mijn_id]["droog"] = true
	a.eigen_pas["versie"] = 21
	a.stuur_pas()
	await _wacht(0.4)
	server.wereld.boten[a.mijn_id]["droog"] = false
	_assert(_van(b, a)["plekken"].is_empty() and _van(b, a)["deuken"].is_empty() and int(_van(b, a)["versie"]) == 21, "gerepareerd in de loods: Bas ziet het meteen")
	# in de vlet van een ander stappen. Die ligt vrij omdat Anna in een schouw zit.
	var w := server.wereld
	var plek: int = _van(b, a)["plek"]
	var schouw := 9
	var l: Dictionary = w.haven.liggers[schouw]
	var pa: Vector3 = w.boten[a.mijn_id]["phys"].pos
	w.boten[a.mijn_id]["moor"] = {"x": pa.x, "z": pa.z, "hdg": 0.0}
	w.boten[a.mijn_id]["loper"] = _te_voet(l["x"], l["z"])
	_assert(w.wissel(a.mijn_id, schouw, 5) and w.haven.liggers.has(plek), "Anna stapt in schouw Poseidon; haar vlet blijft liggen")
	var pb: Vector3 = w.boten[b.mijn_id]["phys"].pos
	w.boten[b.mijn_id]["moor"] = {"x": pb.x, "z": pb.z, "hdg": 0.0}
	w.boten[b.mijn_id]["loper"] = _te_voet(pa.x, pa.z)
	b.vraag("wissel", {"naar": plek, "nr": 6})
	await _wacht(0.4)
	_assert(int(w.haven.van[b.mijn_id]) != plek and Vloot.VAN_ANDER in b.get_meta("tekst"), "Bas mag er niet in, met uitleg")
	var d := await _speler("Dirk", {}, "", plek)
	_assert(int(w.haven.van[d.mijn_id]) != plek, "een nieuwe speler krijgt hem ook niet")
	d.stop()
	await _wacht(0.3)
	w.boten[a.mijn_id]["loper"] = _te_voet(pa.x, pa.z)
	_assert(w.wissel(a.mijn_id, plek, 7), "Anna stapt weer in haar eigen vlet")
	# twee keer dezelfde vlet
	var dubbel := await _speler("Dubbel", c.eigen_pas)
	_assert(_van(b, dubbel).is_empty() and not (dubbel.get_meta("tekst") as Array).is_empty(), "dezelfde vlet kan niet twee keer op het water")
	dubbel.stop()
	await _wacht(0.3)


## Bas vaart Anna aan: de server rekent één keer, en allebei de spelers zien hetzelfde.
func _echt_botsen(a: NetClient, b: NetClient) -> void:
	var w := server.wereld
	for id: int in [a.mijn_id, b.mijn_id]:
		w.boten[id]["moor"] = {}
		w.boten[id]["loper"] = {}
	var pa: BoatPhysics = w.boten[a.mijn_id]["phys"]
	var pb: BoatPhysics = w.boten[b.mijn_id]["phys"]
	var st: Dictionary = w.lake.start_point
	pa.reset_state(st["x"], st["z"], 0.0)
	pb.reset_state(float(st["x"]) - 4.6, st["z"], PI * 0.5)
	pb.u = 3.2
	var va := int(_van(a, a)["versie"])
	await _wacht(4.0)
	var van_a := _van(b, a)
	var van_b := _van(a, b)
	print("    Anna: %d plekken, %d deuken; Bas: %d plekken, %d deuken" % [van_a["plekken"].size(), van_a["deuken"].size(), van_b["plekken"].size(), van_b["deuken"].size()])
	_assert(int(van_a["versie"]) > va and van_a["plekken"].size() > 0 and van_b["plekken"].size() > 0, "aanvaring: allebei schade")
	_assert(_zelfde(van_a, _van(a, a)) and _zelfde(van_b, _van(b, b)) and _zelfde(van_a, w.vletten.van[a.mijn_id]), "server, Anna en Bas hebben precies dezelfde schade")


func _weg_en_terug(a: NetClient, b: NetClient) -> void:
	var was := _van(b, a).duplicate(true)
	var plek := int(was["plek"])
	a.stop()
	await _wacht(3.0, func() -> bool: return not b.passen.has(plek))
	_assert(not b.passen.has(plek) and server.wereld.haven.liggers.has(plek), "Anna gaat weg: haar vlet ook, op die plek ligt weer een clubvlet")
	var oud := _pas(1, "Zilvermeeuw", 3)      # een oud profiel, van voor de schade
	var a2 := await _speler("Anna", oud)
	_assert(_zelfde(_van(b, a2), was) and int(_van(b, a2)["versie"]) >= int(was["versie"]), "een oud profiel terugzetten wist de schade niet")
	var dief := oud.duplicate()
	dief["geheim"] = "%064x" % 12345
	a2.stop()
	await _wacht(0.5)
	var d := await _speler("Dief", dief)
	_assert(_van(b, d).is_empty(), "zonder de geheime sleutel kun je de vlet van Anna niet claimen")
	d.stop()
	await _wacht(0.5)
	# de wifi van Anna viel weg: haar oude verbinding staat nog in de lijst als ze terugkomt
	var weg := await _speler("Anna", oud)
	server._bekend[weg.mijn_id].erase("laden")
	server.wereld.boten[weg.mijn_id]["stil"] = 999
	var terug := await _speler("Anna", oud)
	_assert(not _van(b, terug).is_empty() and not server.spelers.has(weg.mijn_id), "wifi even weg: Anna krijgt haar eigen vlet terug")
	weg.stop()
	terug.stop()
