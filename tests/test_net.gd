extends SceneTree
## Headless test voor samen zeilen (WP-8.1): berichten, server, twee spelers over een (slecht) netwerk,
## eerlijkheid, botsen, en een los serverproces dat via de wifi-zoeker wordt gevonden.
## Run: godot --headless --path . --script res://tests/test_net.gd     (duurt ongeveer een minuut, in echte tijd)

const PP := 48900   # eigen poort, dan botst de test niet met een spel dat openstaat

var _fouten := 0


func _assert(goed: bool, t: String) -> void:
	print("  [PASS] " if goed else "  [FAIL] ", t)
	if not goed:
		_fouten += 1


## Een speler zonder beeld: doet hetzelfde als main.gd.
class Speler extends Node:
	var net := NetClient.new()
	var env := EnvState.new()
	var lake := LakeData.new()
	var phys := BoatPhysics.new()
	var st := {"rudder": 0.0, "sheet": 0.45, "jib_sheet": 0.45, "board": 1.0, "auto_hike": true}
	var acc := 0.0
	var ergst := 0.0
	var meten := false
	var verschillen: Array[float] = []

	func _init(model: ModelData) -> void:
		lake.load_from_file("res://data/plas.json")
		env.amp_scale_cb = Callable(lake, "amp_scale")
		env.shelter_cb = Callable(lake, "shelter_at")
		env.fetch_cb = Callable(lake, "fetch_at")
		env.golf_map_cb = Callable(lake, "update_golfgroei")   # dezelfde golven als de server (en als main.gd)
		env.golf_at_cb = Callable(lake, "golf_at")
		phys.load_config()
		phys.init_geometry(model)
		var site := MaasgroepSite.new(lake)
		phys.static_obstacles = site.obstacles(true)
		phys.havens = site.havens
		net.binnen.connect(func() -> void: NetWereld.zet_wind(env, lake, net.wind["stand"], net.wind["van"]))
		add_child(net)

	func _process(dt: float) -> void:
		if net.staat != NetClient.Staat.BINNEN:
			return
		var voor := net.laatste_stand_tik
		net.werk_bij(phys)
		if meten and net.laatste_stand_tik == voor and net._verleden.size() > 60:
			ergst = maxf(ergst, net.laatste_verschil)
			verschillen.append(net.laatste_verschil)
		acc = acc + minf(dt, 0.05) * NetProtocol.klok_schaal * net.tempo if net.gestart else 0.0
		var n := 0
		while acc >= NetProtocol.TIK and n < 4:
			phys.step(net.voor_stap(st, env, lake, phys), env, lake, NetProtocol.TIK)
			net.na_stap(phys)
			acc -= NetProtocol.TIK
			n += 1


func _initialize() -> void:
	_run.call_deferred()


func _wacht(sec: float, tot := Callable()) -> void:
	var eind := NetProtocol.nu_ms() + int(sec * 1000.0)
	while NetProtocol.nu_ms() < eind:
		await process_frame
		if tot.is_valid() and tot.call():
			return


func _run() -> void:
	Engine.max_fps = 120
	print("=== Samen zeilen (WP-8.1) ===")
	_berichten()
	_wereld()
	await _samen()
	NetProtocol.klok_schaal = 1.0
	await _host_stopt()
	await _los_proces()
	await _internet_lijst()
	_race_baan()
	await _eigen_spel()
	await _echt_spel()
	print("DONE: %d failure(s)" % _fouten)
	quit(1 if _fouten > 0 else 0)


func _berichten() -> void:
	print("-- berichten")
	var st := {"rudder": -0.4, "sheet": 0.7, "jib_sheet": 0.2, "jib_mode": "bak", "board": 0.0, "main_hoist": 0.0, "crew_count": 3, "bailing": true, "auto_hike": false, "crew_hike_z": 0.5}
	var uit := NetProtocol.lees_invoer(NetProtocol.pak_invoer(st))
	_assert(absf(uit["rudder"] + 0.4) < 1e-3 and absf(uit["sheet"] - 0.7) < 1e-3 and uit["jib_mode"] == "bak" and uit["board"] == 0.0
		and uit["main_hoist"] == 0.0 and uit["jib_hoist"] == 1.0 and uit["crew_count"] == 3 and uit["bailing"] and not uit["auto_hike"], "bediening komt goed over")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var binnen := true
	for i in 300:
		var b := PackedByteArray()
		for k in NetProtocol.INVOER_BYTES:
			b.append(rng.randi() & 0xFF)
		var d := NetProtocol.lees_invoer(b)
		for n in ["rudder", "crew_trim_x", "crew_hike_z"]:
			binnen = binnen and absf(d[n]) <= 1.0
		for n in ["sheet", "jib_sheet", "piekeval", "outhaul", "jib_lead", "board"]:
			binnen = binnen and d[n] >= 0.0 and d[n] <= 1.0
		binnen = binnen and d["crew_count"] >= 2 and d["crew_count"] <= 4 and d["jib_mode"] in NetProtocol.FOK
	_assert(binnen, "willekeurige bytes geven nooit bediening buiten de grenzen")
	_assert(NetProtocol.pak_invoer({"rudder": NAN, "sheet": INF}).size() == NetProtocol.INVOER_BYTES, "NaN in de bediening wordt opgevangen")
	_assert(NetProtocol.lees(PackedByteArray([0, 1, 2])).is_empty(), "een kapot bericht geeft niets terug")
	_assert(NetProtocol.nette_naam("  Jan\n\t de zeer lange naam ") == "Jan de zeer la" and NetProtocol.nette_naam("") == "Zeiler", "bijnaam wordt netjes gemaakt")
	_assert(NetProtocol.lees_adres("192.168.1.5") == ["192.168.1.5", NetProtocol.POORT] and NetProtocol.lees_adres("zeil.nl:5000") == ["zeil.nl", 5000] and NetProtocol.lees_adres("a b")[0] == "", "adres lezen")
	var ts := {"name": "x", "friendly": "Tailscale", "addresses": ["fd7a:115c:a1e0::1", "100.101.102.103"]}
	_assert(NetProtocol.tailscale_adres([{"name": "y", "friendly": "Wi-Fi", "addresses": ["192.168.1.5"]}, ts]) == "100.101.102.103"
		and NetProtocol.tailscale_adres([{"name": "z", "friendly": "Mobiel", "addresses": ["100.80.1.2"]}]) == ""
		and NetProtocol.tailscale_adres([{"name": "x", "friendly": "Tailscale", "addresses": ["169.254.3.4"]}]) == "", "Tailscale-adres herkennen, alleen als Tailscale aanstaat")
	var f := FileAccess.open("user://test_server.json", FileAccess.WRITE)
	f.store_string('{"naam": "Clubhuis", "poort": 5000, "max": 4}')
	f.close()
	var sm: GDScript = load("res://scripts/net/server_main.gd")
	var ins: Dictionary = sm.lees_instellingen(PackedStringArray(["--config=user://test_server.json", "--poort=5001", "--wifi"]))
	_assert(ins == {"naam": "Clubhuis", "poort": 5001, "max": 4, "stop_zonder_beheerder": true}, "instelbestand en losse instellingen voor de server")
	DirAccess.remove_absolute("user://test_server.json")


func _wereld() -> void:
	print("-- wereld op de server")
	var w := NetWereld.new()
	for i in NetProtocol.MAX_SPELERS:
		w.nieuwe_boot(i + 10)
	var ok := true
	for a: int in w.boten:
		var p: Vector3 = w.boten[a]["phys"].pos
		ok = ok and w.lake.land_sdf(p.x, p.z) < -8.0
		for b: int in w.boten:
			ok = ok and (a == b or p.distance_to(w.boten[b]["phys"].pos) > 6.0)
	_assert(ok, "acht startplekken op het water, vrij van elkaar")

	# meerdere kernen of niet, de uitkomst moet gelijk zijn. De boten verstoren elkaars wind (vuile wind,
	# lijboeg), dus vergelijk met een tweede wereld met dezelfde acht boten: de volgorde waarin de
	# kernen de boten rekenen mag niets uitmaken.
	var solo := NetWereld.new()
	for i in NetProtocol.MAX_SPELERS:
		solo.nieuwe_boot(i + 10)
	var t0 := Time.get_ticks_usec()
	for i in 600:
		w.stap()
	var ms := (Time.get_ticks_usec() - t0) / 600000.0
	for i in 600:
		solo.stap()
	var d: float = solo.boten[13]["phys"].pos.distance_to(w.boten[13]["phys"].pos)
	_assert(d < 1e-4, "acht boten tegelijk rekenen geeft twee keer dezelfde uitkomst (%.6f m)" % d)
	print("     8 boten: %.1f ms per stap (beschikbaar: 16,7 ms)" % ms)

	# botsen: twee boten recht op elkaar af
	var b := NetWereld.new()
	b.nieuwe_boot(1)
	b.nieuwe_boot(2)
	var p1: BoatPhysics = b.boten[1]["phys"]
	var p2: BoatPhysics = b.boten[2]["phys"]
	p2.reset_state(p1.pos.x + 9.0, p1.pos.z, -PI * 0.5)
	p1.reset_state(p1.pos.x, p1.pos.z, PI * 0.5)
	p1.u = 1.5
	p2.u = 1.5
	var dichtst := 99.0
	var geraakt := false
	for i in 600:
		b.stap()
		geraakt = geraakt or p1.in_contact or p2.in_contact
		var f1 := p1.get_forward_xz() * BoatPhysics.HULL_HALF_LEN
		var f2 := p2.get_forward_xz() * BoatPhysics.HULL_HALF_LEN
		var cp := BoatPhysics.closest_points_segments(Vector2(p1.pos.x - f1.x, p1.pos.z - f1.z), Vector2(p1.pos.x + f1.x, p1.pos.z + f1.z),
			Vector2(p2.pos.x - f2.x, p2.pos.z - f2.z), Vector2(p2.pos.x + f2.x, p2.pos.z + f2.z))
		dichtst = minf(dichtst, (cp[0] as Vector2).distance_to(cp[1]))
	_assert(geraakt and dichtst > BoatPhysics.HULL_HALF_BEAM * 2.0 * 0.5, "boten botsen en varen niet door elkaar (hartlijnen minstens %.2f m)" % dichtst)

	# wie niets meer stuurt, laat de schoten los
	b.boten[1]["laatste"]["sheet"] = 0.2
	b.boten[1]["stil"] = 0
	for i in NetWereld.STIL_NA + 1:
		b.stap()
	_assert(b.boten[1]["laatste"]["sheet"] == 1.0, "valt een speler stil, dan gaan zijn schoten los")


## Welk deel van de echte tijd haalt deze computer met de server (2 boten) en twee spelers in één proces?
func _haalbaar(model: ModelData) -> float:
	var w := NetWereld.new()
	w.nieuwe_boot(1)
	w.nieuwe_boot(2)
	var s := Speler.new(model)
	NetWereld.zet_wind(s.env, s.lake, 2, s.env.wind_base_from)
	var t0 := Time.get_ticks_usec()
	for i in 60:
		w.stap()
		for k in 2:
			s.phys.step(s.st, s.env, s.lake, NetProtocol.TIK)
	var ms := (Time.get_ticks_usec() - t0) / 60000.0
	s.free()
	return clampf(0.5 * 16.7 / ms, 0.1, 1.0)   # de helft over: inhalen na een hapering kost dubbel


func _samen() -> void:
	print("-- twee spelers over een slecht netwerk (100 ms heen en terug, 2% weg)")
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	NetProtocol.klok_schaal = _haalbaar(model)
	print("     klok op %d%%: zo snel kan deze computer de server en twee spelers samen rekenen" % int(NetProtocol.klok_schaal * 100.0))
	var srv := NetServer.new()
	root.add_child(srv)
	_assert(srv.start({"naam": "Proef", "poort": PP, "sleutel": "geheim", "stop_zonder_beheerder": true, "vindbaar": false, "max": 2}) == OK, "server start")
	srv.lijn = NetLijn.new(45.0, 10.0, 0.02)
	var a := Speler.new(model)
	var b := Speler.new(model)
	for s: Speler in [a, b]:
		s.net.lijn = NetLijn.new(45.0, 10.0, 0.02)
		root.add_child(s)
	a.net.verbind("127.0.0.1", PP, "Anna", {}, "geheim")
	await _wacht(3.0, func() -> bool: return a.net.gestart)
	b.net.verbind("127.0.0.1", PP, "Anna", {"jacket": 2}, "fout")
	await _wacht(3.0, func() -> bool: return b.net.gestart)
	_assert(a.net.gestart and b.net.gestart, "allebei binnen")
	_assert(a.net.spelers.size() == 2 and b.net.spelers[b.net.mijn_id]["naam"] == "Anna 2", "spelerslijst klopt, dubbele naam krijgt een nummer")
	_assert(a.net.beheerder and not b.net.beheerder, "alleen wie de sleutel heeft is beheerder")

	var vol := NetClient.new()
	root.add_child(vol)
	var reden := [""]
	vol.mislukt.connect(func(r: String) -> void: reden[0] = r)
	vol.verbind("127.0.0.1", PP, "Te laat", {})
	await _wacht(4.0, func() -> bool: return reden[0] != "")
	_assert("vol" in reden[0], "derde speler krijgt te horen dat het vol is")
	vol.free()
	NetClient.melding = ""

	await _wacht(4.0)   # klok laten inlopen
	a.meten = true
	b.meten = true
	var t0 := NetProtocol.nu_ms()
	while NetProtocol.nu_ms() - t0 < 12000:
		var t := (NetProtocol.nu_ms() - t0) / 1000.0
		a.st["rudder"] = 0.5 * sin(t * 0.8)
		b.st["rudder"] = 0.4 if fmod(t, 4.0) < 2.0 else -0.4   # schokkerig sturen is het moeilijkst
		b.st["sheet"] = 0.3 + 0.3 * absf(sin(t * 0.5))
		await process_frame
	for s: Speler in [a, b]:
		s.verschillen.sort()
		_assert(s.ergst < 0.5 and s.net.harde_sprongen == 0, "eigen boot blijft gelijk met de server (mediaan %.3f m, ergst %.3f m, voorraad %d stappen)"
			% [s.verschillen[s.verschillen.size() / 2] if not s.verschillen.is_empty() else -1.0, s.ergst, int(s.net.marge)])
		_assert(not s.verschillen.is_empty() and s.net.marge >= 0.0, "bediening komt op tijd aan op de server")
	var gezien := a.net.kijk(b.net.mijn_id)
	var echt: Vector3 = srv.wereld.boten[b.net.mijn_id]["phys"].pos
	_assert(not gezien.is_empty() and Vector2(gezien["x"] - echt.x, gezien["z"] - echt.z).length() < 1.5, "A ziet de boot van B waar hij is (%.2f m achter)" % Vector2(gezien["x"] - echt.x, gezien["z"] - echt.z).length())

	# wind: alleen de beheerder, en voor iedereen gelijk
	b.net.vraag_wind(0, 0.0)
	await _wacht(1.5)
	_assert(srv.wereld.windstand == 2, "een gewone speler kan de wind niet veranderen")
	a.net.vraag_wind(3, deg_to_rad(90.0))
	await _wacht(2.5)
	_assert(srv.wereld.windstand == 3 and absf(a.env.wind_speed - NetWereld.WINDKRACHT[3]) < 1e-6 and absf(b.env.wind_speed - NetWereld.WINDKRACHT[3]) < 1e-6
		and absf(angle_difference(a.env.wind_base_from, b.env.wind_base_from)) < 1e-6, "de beheerder wel, en iedereen krijgt dezelfde wind")
	a.env.sim_time = 500.0
	b.env.sim_time = 500.0
	a.env.wind_from = a.env.wind_base_from
	b.env.wind_from = b.env.wind_base_from
	_assert(absf(a.env.gust_at(30.0, 40.0, 500.0) - b.env.gust_at(30.0, 40.0, 500.0)) < 1e-9 and absf(a.env.water_height(3.0, 4.0, 500.0) - b.env.water_height(3.0, 4.0, 500.0)) < 1e-9, "zelfde vlaag en zelfde golf op dezelfde plek en tijd")

	# een computer die even hapert loopt achter op de server: snel inhalen, anders wordt hij al die tijd niet verbeterd
	b.set_process(false)
	await _wacht(0.6)
	b.set_process(true)
	await _wacht(1.5)
	_assert(b.net.tik > b.net.laatste_stand_tik and b.net.marge >= 0.0, "na een hapering snel weer gelijk (%d stappen voor, voorraad %d)" % [b.net.tik - b.net.laatste_stand_tik, int(b.net.marge)])

	# valsspelen: de boot lokaal verzetten helpt niet
	var voor: Vector3 = srv.wereld.boten[b.net.mijn_id]["phys"].pos
	b.phys.pos += Vector3(40.0, 0.0, 0.0)
	await _wacht(1.0)
	var na: Vector3 = srv.wereld.boten[b.net.mijn_id]["phys"].pos
	_assert(na.distance_to(voor) < 5.0 and b.phys.pos.distance_to(na) < 3.0, "jezelf verplaatsen kan niet: de server zet je terug (server %.1f m verder, verschil %.1f m, %d keer teruggezet)"
		% [na.distance_to(voor), b.phys.pos.distance_to(na), b.net.harde_sprongen])

	# rommel sturen
	for i in 50:
		var r := PackedByteArray()
		for k in (i * 7) % 60 + 1:
			r.append(randi() & 0xFF)
		b.net._stuur(r)
	await _wacht(0.7)
	_assert(srv.spelers.size() == 2 and srv.wereld.boten[b.net.mijn_id]["phys"].pos.is_finite(), "server overleeft rommel")

	a.net.vraag_reset()
	await _wacht(1.0)
	var plek: Vector3 = srv.wereld.boten[a.net.mijn_id]["phys"].pos
	_assert(a.phys.pos.distance_to(plek) < 1.5, "terug naar de start gaat via de server")

	var weg := [""]
	b.net.mislukt.connect(func(r: String) -> void: weg[0] = r)
	a.net.stop()
	await _wacht(3.0, func() -> bool: return weg[0] != "")
	_assert(weg[0] != "" and srv._enet == null, "host weg: server stopt en de ander krijgt een melding")
	for n: Node in [a, b, srv]:
		n.free()


## Op Linux crashte het spel hier (2026-12-20): verbinding opgeruimd tijdens haar eigen poll().
func _host_stopt() -> void:
	print("-- de host stopt, tien keer achter elkaar")
	var goed := 0
	for k in 10:
		var s := NetServer.new()
		root.add_child(s)
		s.start({"poort": PP + 20 + k, "sleutel": "x", "stop_zonder_beheerder": true, "vindbaar": false})
		var a := NetClient.new()
		var b := NetClient.new()
		for c: NetClient in [a, b]:
			root.add_child(c)
			c.verbind("127.0.0.1", PP + 20 + k, "Zeiler", {}, "x" if c == a else "")
		await _wacht(5.0, func() -> bool: return a.staat == NetClient.Staat.BINNEN and b.staat == NetClient.Staat.BINNEN)
		a.stop()
		await _wacht(5.0, func() -> bool: return b.staat == NetClient.Staat.UIT)
		goed += int(b.staat == NetClient.Staat.UIT and "host" in NetClient.melding and s._enet == null)
		NetClient.melding = ""
		for n: Node in [a, b, s]:
			n.free()
	_assert(goed == 10, "iedereen gaat netjes terug, zonder crash (%d van 10)" % goed)


func _los_proces() -> void:
	print("-- los serverproces, gevonden via de zoeker")
	var poort := PP + 5
	var pid := NetServer.start_proces("Test & co", poort, "abc", 1)
	_assert(pid > 0, "serverproces gestart")
	var z := NetZoeker.new()
	root.add_child(z)
	var mijn := func() -> Array: return z.spellen.values().filter(func(s: Dictionary) -> bool: return s["poort"] == poort)
	await _wacht(30.0, func() -> bool: return not mijn.call().is_empty())
	var s: Array = mijn.call()
	_assert(not s.is_empty() and s[0]["naam"] == "Test & co" and s[0]["spelers"] == 0, "spel gevonden op het netwerk, met de goede naam")
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var a := Speler.new(model)
	root.add_child(a)
	a.net.verbind("127.0.0.1", poort, "Host", {}, "abc")
	await _wacht(5.0, func() -> bool: return a.net.gestart)
	await _wacht(3.0)
	_assert(a.net.gestart and a.net.wind["stand"] == 1 and a.net.harde_sprongen == 0, "meevaren op het losse serverproces")
	a.net.stop()
	await _wacht(8.0, func() -> bool: return not OS.is_process_running(pid))
	_assert(not OS.is_process_running(pid), "serverproces stopt vanzelf als de host weg is")
	if OS.is_process_running(pid):
		OS.kill(pid)
	a.free()
	z.free()


func _internet_lijst() -> void:
	print("-- servers op internet uit internet-servers.json")
	var z := NetZoeker.new()
	z.haal_lijst = false      # anders komt de echte lijst van GitHub halverwege binnen en overschrijft de proeflijst
	root.add_child(z)
	_assert(not z.zet_internet_lijst("geen json") and z.zet_internet_lijst(FileAccess.get_file_as_string("res://internet-servers.json")),
		"internet-servers.json in de repo is een geldige lijst")
	_assert(z.zet_internet_lijst('{"servers": [{"adres": "localhost:48780"}, {"adres": "1.2.3.4"}, {"adres": "kapot adres"}]}') \
		and z.internet == ["localhost", "1.2.3.4"], "lijst gelezen, kapotte adressen eruit (%s)" % [z.internet])
	var ips: Array[String] = []
	for i in 40:
		ips = z._internet_ips()
		if ips.size() == 2:
			break
		await _wacht(0.1)
	_assert(ips.has("1.2.3.4") and ips.has("127.0.0.1"), "naam opgezocht zonder te wachten (%s)" % [ips])
	z.free()


func _race_baan() -> void:
	print("-- racebaan voor elke windrichting")
	var lake := LakeData.new()
	lake.load_from_file("res://data/plas.json")
	var goed := 0
	for k in 8:
		var baan := NetRace.maak_baan(lake, deg_to_rad(45.0 * k))
		var c := CourseLoader.parse(baan, lake) if not baan.is_empty() else {}
		goed += int(not c.is_empty() and bool(c["valid"]))
		if c.is_empty() or not bool(c["valid"]):
			print("    wind %d graden: %s" % [45 * k, c.get("errors", ["geen plek"])])
		if not c.is_empty():
			var soorten: Array = c["gates"].map(func(g: Dictionary) -> String: return g["type"])
			var op := CourseLoader.compass_to_dir(deg_to_rad(45.0 * k))
			var lang: float = ((c["gates"][1]["center"] as Vector2) - (c["gates"][0]["center"] as Vector2)).dot(op)
			if soorten != ["start", "mark", "mark", "finish"] or lang < 75.0 or lang > 125.0:
				goed -= 1
				print("    wind %d graden: %s, %.0f m" % [45 * k, soorten, lang])
	_assert(goed == 8, "bij alle 8 windrichtingen een geldige baan op het water (%d van 8)" % goed)


## Een speler opent een eigen race op een server met kamers, een tweede ziet hem in de lijst en doet mee.
func _eigen_spel() -> void:
	print("-- eigen spel openen op de server: race")
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var srv := NetServer.new()
	root.add_child(srv)
	_assert(srv.start({"naam": "Clubhuis", "poort": PP + 40, "kamers": 2, "vindbaar": true}) == OK, "server met kamers start")
	var z := NetZoeker.new()
	root.add_child(z)
	var hoofd := func() -> Dictionary:
		for s: Dictionary in z.spellen.values():
			if s["poort"] == PP + 40 and not s["kamer"]:
				return s
		return {}
	await _wacht(6.0, func() -> bool: return not hoofd.call().is_empty())
	_assert(bool(hoofd.call().get("kan_maken", false)), "de zoeker ziet dat je hier een eigen spel kunt openen")
	var gemaakt := [0, ""]
	z.kamer_gemaakt.connect(func(_a: String, p: int, sl: String) -> void:
		gemaakt[0] = p
		gemaakt[1] = sl)
	z.maak_kamer("127.0.0.1", "Race van Sam", "race", {"wind": 1, "wind_van": PI, "race": {"afstand": 80, "aftellen": 60, "zelf_start": true}})
	await _wacht(4.0, func() -> bool: return gemaakt[0] != 0)
	_assert(gemaakt[0] == PP + 41 and srv.kamers.has(PP + 41), "race geopend op de volgende poort (%d)" % gemaakt[0])
	var fout := [""]
	z.kamer_fout.connect(func(r: String) -> void: fout[0] = r)
	z.maak_kamer("127.0.0.1", "Nog een", "vrij")
	await _wacht(3.0, func() -> bool: return fout[0] != "")
	_assert("wachten" in fout[0], "niet twee spellen vlak na elkaar van hetzelfde adres")
	var kamer := func() -> Dictionary:
		for s: Dictionary in z.spellen.values():
			if s["kamer"] and s["poort"] == PP + 41:
				return s
		return {}
	await _wacht(4.0, func() -> bool: return not kamer.call().is_empty())
	var k: Dictionary = kamer.call()
	_assert(k.get("soort", "") == "race" and k.get("naam", "") == "Race van Sam", "het eigen spel staat in de lijst, als race")

	var a := Speler.new(model)
	var b := Speler.new(model)
	for sp: Speler in [a, b]:
		root.add_child(sp)
	a.net.verbind("127.0.0.1", PP + 41, "Sam", {}, gemaakt[1])
	b.net.verbind("127.0.0.1", PP + 41, "Noor", {})
	await _wacht(6.0, func() -> bool: return a.net.gestart and b.net.gestart)
	var r: NetRace = srv.kamers[PP + 41].race
	_assert(a.net.beheerder and not b.net.beheerder, "wie het spel opende, is de host")
	_assert(srv.kamers[PP + 41].wereld.windstand == 1 and r.afstand == 80 and r.fase == NetRace.Fase.WACHT, "wind en afstand van de host; iedereen wacht op zijn start")
	b.net.vraag_race({"start": true})
	await _wacht(0.8)
	_assert(r.fase == NetRace.Fase.WACHT, "een ander kan de race niet starten")
	a.net.vraag_wind(2, PI * 0.5)
	a.net.vraag_race({"afstand": 120, "aftellen": 30})
	await _wacht(2.5, func() -> bool: return r.afstand == 120 and r.aftellen == 30 and absf(float(r.baan["wind"]["from_deg"]) - 90.0) < 1.0)
	_assert(r.afstand == 120 and r.aftellen == 30 and absf(float(r.baan["wind"]["from_deg"]) - 90.0) < 1.0, "de host verandert wind, afstand en aftellen: de baan ligt opnieuw op de wind")
	a.net.vraag_race({"start": true})
	await _wacht(3.0, func() -> bool: return int(b.net.race.get("fase", 0)) == NetRace.Fase.AFTELLEN and b.net.race.get("stand", {}).size() == 2)
	_assert(a.net.soort == "race" and int(b.net.race.get("fase", -1)) == NetRace.Fase.AFTELLEN and b.net.race.get("stand", {}).size() == 2,
		"allebei binnen, de race telt af en ze doen allebei mee")
	var lijn: Vector2 = CourseLoader.parse(r.baan, a.lake)["gates"][0]["center"]
	var achter := true
	for id: int in r.lopers:
		var p: Vector3 = srv.kamers[PP + 41].wereld.boten[id]["phys"].pos
		achter = achter and Vector2(p.x, p.z).distance_to(lijn) < 80.0
	_assert(achter, "iedereen ligt achter de startlijn")
	# startschot naar voren halen, dan hoeft de test niet 45 s te wachten
	r.start_tik = srv.kamers[PP + 41].wereld.tik + 30
	await _wacht(3.0, func() -> bool: return int(a.net.race.get("fase", 0)) == NetRace.Fase.BEZIG)
	_assert(int(a.net.race.get("fase", 0)) == NetRace.Fase.BEZIG, "startschot: de race loopt")
	var laat := Speler.new(model)
	root.add_child(laat)
	laat.net.verbind("127.0.0.1", PP + 41, "Laat", {})
	await _wacht(6.0, func() -> bool: return laat.net.gestart)
	var pl: Vector3 = srv.kamers[PP + 41].wereld.boten[laat.net.mijn_id]["phys"].pos if laat.net.gestart else Vector3.ZERO
	_assert(Vector2(pl.x, pl.z).distance_to(lijn) < 80.0 and r.lopers.has(laat.net.mijn_id), "wie iets later komt, begint ook in het startvak en doet mee")
	laat.net.stop()
	laat.queue_free()
	for sp: Speler in [a, b]:
		sp.net.stop()
	await _wacht(3.0)
	var leeg: bool = srv.kamers.has(PP + 41) and srv.kamers[PP + 41].spelers.is_empty()
	_assert(leeg, "spelers weg: het eigen spel is leeg")
	srv.kamers[PP + 41].leeg_stop_ms = 0   # niet een hele minuut wachten
	await _wacht(3.0, func() -> bool: return not srv.kamers.has(PP + 41))
	_assert(not srv.kamers.has(PP + 41), "een leeg eigen spel stopt vanzelf en de poort komt vrij")
	var vies := srv._maak_kamer("192.0.2.9", JSON.stringify({"versie": NetProtocol.spelversie(), "naam": "Race N1ga", "soort": "race"}))
	_assert(vies.has("gemaakt") and srv.kamers[vies["gemaakt"]].inst["naam"] == "Race", "een vieze naam voor een spel komt niet in de lijst")
	srv.stop()
	for n: Node in [a, b, z, srv]:
		n.free()


## Het gewone spelscherm in de stand Samen zeilen: verbonden, zonder parkoertjes, en netjes weg bij Esc.
func _echt_spel() -> void:
	print("-- het echte spelscherm")
	var gs: Node = root.get_node("GameState")
	var poort := PP + 6
	var pid := NetServer.start_proces("Spel", poort, "abc", 2)
	var c := NetClient.maak(self)
	c.verbind("127.0.0.1", poort, "Host", {}, "abc")
	c.eigen_server = pid
	await _wacht(20.0, func() -> bool: return c.staat == NetClient.Staat.BINNEN)
	_assert(c.staat == NetClient.Staat.BINNEN, "binnen bij de eigen server")
	gs.start(gs.Mode.SAMEN)
	await _wacht(40.0, func() -> bool: return c.gestart)
	await _wacht(2.0)
	var m: Node = current_scene
	_assert(m != null and m.get("net_spel") != null and c.gestart and m.phys.pos.is_finite(), "spelscherm vaart mee met de server")
	_assert(m.course_mode == null and not str(m.menu_regels()).contains("arkoers"), "geen parkoertjes bij samen zeilen")
	PauzeMenu.open_voor(m)
	var t0: float = m.sim_t
	await _wacht(0.5)
	_assert(PauzeMenu.huidig(self).is_open() and not paused and m.sim_t > t0, "menu bij samen zeilen: het spel loopt door")
	PauzeMenu.huidig(self).sluit()
	m._set_wind(1)
	await _wacht(3.0, func() -> bool: return m.wind_level == 1)
	_assert(m.wind_level == 1, "de host stelt de wind in")
	_assert(m.walker.on_foot and m.walker.moor != null, "je begint op de steiger, met je vlet ernaast")
	c.vraag_rib("in")
	await _wacht(4.0, func() -> bool: return m.tender.driving)
	await _wacht(0.5)
	_assert(m.tender.driving and m.tender.node.visible and m.player_boat["group"].visible and not m.in_vlet(), "in de RIB; je vlet blijft liggen")
	c.vraag_rib("weg")
	await _wacht(4.0, func() -> bool: return not m.tender.driving)
	await _wacht(0.5)
	_assert(m.walker.on_foot and m.player_boat["group"].visible, "RIB weg: je staat weer op de steiger")
	m._reset_boat()
	gs.back_to_menu()
	await _wacht(8.0, func() -> bool: return not OS.is_process_running(pid))
	_assert(c.staat == NetClient.Staat.UIT and not OS.is_process_running(pid), "terug naar het menu sluit het spel en de server")
	if OS.is_process_running(pid):
		OS.kill(pid)
