extends SceneTree
## Slepen met de Baldur bij samen zeilen, met een trage verbinding: Anna vaart in het echte spelscherm en neemt haar eigen vlet
## mee, Bas haakt vanuit zijn vlet achteraan en daarna direct aan de beting.
## Run: godot --headless --path . --script res://tests/test_net_baldur.gd     (in echte tijd, ongeveer anderhalve minuut)

const PP := 48960
const Laadscherm := preload("res://scripts/ui/laadscherm.gd")
var _fouten := 0
var m: Node
var w: NetWereld
var ik := 0


func _assert(goed: bool, t: String) -> void:
	print("  [PASS] " if goed else "  [FAIL] ", t)
	if not goed:
		_fouten += 1


## Een tweede speler zonder beeld, in zijn vlet.
class Bas extends Node:
	var net := NetClient.new()
	var env := EnvState.new()
	var lake := LakeData.new()
	var phys := BoatPhysics.new()
	var st := {"rudder": 0.0, "sheet": 1.0, "jib_sheet": 1.0, "board": 0.0, "auto_hike": true, "main_hoist": 0.0, "jib_hoist": 0.0}
	var acc := 0.0
	var ergst := 0.0

	func _init() -> void:
		var model := ModelData.new()
		model.load_from_file("res://data/lelievlet.json")
		lake.load_from_file("res://data/plas.json")
		phys.load_config()
		phys.init_geometry(model)
		phys.havens = MaasgroepSite.new(lake).havens
		net.binnen.connect(func() -> void: NetWereld.zet_wind(env, lake, net.wind["stand"], net.wind["van"]))
		add_child(net)

	func _process(dt: float) -> void:
		if net.staat != NetClient.Staat.BINNEN:
			return
		net.werk_bij(phys)
		ergst = maxf(ergst, net.laatste_verschil)
		acc = acc + minf(dt, 0.05) * net.tempo if net.gestart else 0.0
		while acc >= NetProtocol.TIK:
			phys.step(net.voor_stap(st, env, lake, phys), env, lake, NetProtocol.TIK)
			net.na_stap(phys)
			acc -= NetProtocol.TIK


func _initialize() -> void:
	_run.call_deferred()


func _wacht(sec: float, tot := Callable()) -> void:
	var t0 := NetProtocol.nu_ms()
	while NetProtocol.nu_ms() - t0 < sec * 1000.0 and not (tot.is_valid() and tot.call()):
		await process_frame


func _toets(code: Key) -> void:
	for neer: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = neer
		Input.parse_input_event(e)
		await process_frame
	await process_frame


## Een vlet midden op de plas leggen, achter de Baldur (die met de boeg naar het oosten op x, z ligt).
func _leg_vlet(id: int, x: float, z: float) -> void:
	w.boten[id]["phys"].reset_state(x, z, PI * 0.5)
	w.boten[id]["resets"] = (int(w.boten[id]["resets"]) + 1) & 0xFF
	w.boten[id]["moor"] = {}


func _leg_baldur(x: float, z: float) -> void:
	var b: BaldurMode = m.baldur
	b.moored = false
	b.ship.lever = 0.0
	b.ship.reset_state(x, z, PI * 0.5)
	b.ship.start_engine()
	NetProtocol.zet_baldur(w.motorboot("baldur").schip, NetProtocol.baldur_stand_van(b.ship, false))      # zo'n sprong neemt de server niet aan
	w.motorboot("baldur").gemeld = w.tik
	w.motorboot("baldur").stand_tik = w.tik
	await _wacht(1.0)


## Varen met de sleep: geeft [afstand van de vlet, grootste en kleinste vaart van de Baldur in de tweede helft].
func _vaar(id: int, sec: float) -> Array:
	var b: BaldurMode = m.baldur
	var p0: Vector3 = w.boten[id]["phys"].pos
	b.ship.lever = 0.5
	var t0 := NetProtocol.nu_ms()
	var hoog := 0.0
	var laag := 99.0
	var recht := 1.0
	var trek := 0.0      # gemiddeld, wat de lijn aan de Baldur trekt
	var n := 0
	while NetProtocol.nu_ms() - t0 < sec * 1000.0:
		await process_frame
		recht = minf(recht, b.ship.basis.y.y)
		if NetProtocol.nu_ms() - t0 > sec * 600.0:
			hoog = maxf(hoog, b.ship.speed)
			laag = minf(laag, b.ship.speed)
			trek += (b.ship.trek[0][1] as Vector3).length() if not b.ship.trek.is_empty() else 0.0
			n += 1
	return [(w.boten[id]["phys"].pos as Vector3).distance_to(p0), hoog, laag, recht, trek / maxi(n, 1)]


## Hoe rustig de sleep is, los van hoe druk deze computer is: server en stuurman in stappen, met berichten die 'traag' stappen
## onderweg zijn (en soms drie langer).
func _rustig(traag: int) -> void:
	var ws := NetWereld.new()
	ws.nieuwe_boot(1)
	ws.nieuwe_boot(2)
	NetWereld.zet_wind(ws.env, ws.lake, 0, 0.0)
	ws.neem_motorboot(1)
	ws.boten[2]["phys"].reset_state(-8.0, 0.0, PI * 0.5)
	ws.boten[2]["moor"] = {}
	var env := EnvState.new()
	env.wind_speed = 0.0
	env.rebuild_waves()
	var ship := BaldurPhysics.new()
	ship.reset_state(0.0, 0.0, PI * 0.5)
	ship.start_engine()
	ship.lever = 0.5
	NetProtocol.zet_baldur(ws.motorboot("baldur").schip, NetProtocol.baldur_stand_van(ship, false))
	ws.motorboot("baldur").vast = false
	ws.motorboot("baldur").sleep.haak(2, 5.0)
	var lijn := BaldurBuilder.sleep(true)
	var toeval := RandomNumberGenerator.new()
	toeval.seed = 1
	var naar := []
	var terug := []
	var st := {}
	var hoog := 0.0
	var laag := 99.0
	for i in 1500:
		var klok := i + traag + 3      # de stuurman loopt voor op de server
		while not terug.is_empty() and int(terug[0][0]) <= i:
			st = terug.pop_front()[1]
		ship.trek = []
		if not st.is_empty():
			var xf: Transform3D = st["xf"]
			xf.origin += (st["v"] as Vector3) * (klok - int(st["tik"])) * NetProtocol.TIK
			var r: Vector3 = xf * Sleep.BOEG - ship.get_transform() * lijn.beting
			ship.trek = [[lijn.beting, lijn.trek_mee(r, st["v"] - ship.vel, st["lang"], st["f"], NetProtocol.TIK)]]
		ship.step(env, null, NetProtocol.TIK)
		if i % NetProtocol.STAND_ELKE == 0:
			naar.append([i + traag + toeval.randi_range(0, 3), klok, NetProtocol.baldur_stand_van(ship, false)])
		while not naar.is_empty() and int(naar[0][0]) <= i:
			var q: Array = naar.pop_front()
			ws.motorboot_stand(1, "baldur", q[2], q[1])
		ws.stap()
		if i % NetProtocol.STAND_ELKE == 0 and not ws.motorboot("baldur").sleep.links.is_empty():
			var p: BoatPhysics = ws.boten[2]["phys"]
			terug.append([i + traag + toeval.randi_range(0, 3), {"xf": p.get_boat_transform(), "v": p.get_world_velocity(), "tik": ws.tik,
				"lang": ws.motorboot("baldur").sleep.links[0]["lang"], "f": (ws.motorboot("baldur").krachten[0] as Vector3).length()}])
		if i > 700:
			hoog = maxf(hoog, ship.speed * 3.6)
			laag = minf(laag, ship.speed * 3.6)
	_assert(ws.motorboot("baldur").sleep.links.size() == 1 and laag > 6.5 and hoog < 9.2 and hoog - laag < 1.5,
		"berichten %d ms onderweg: rustig achter de Baldur, %.1f tot %.1f km/u" % [roundi(traag * 1000.0 / 60.0), laag, hoog])


func _run() -> void:
	print("=== Slepen met de Baldur bij samen zeilen ===")
	_rustig(1)
	_rustig(5)
	Engine.max_fps = 60
	var srv := NetServer.new()
	root.add_child(srv)
	srv.start({"naam": "Proef", "poort": PP, "vindbaar": false, "wind": 0})
	srv.lijn = NetLijn.new(40.0, 8.0, 0.01)
	w = srv.wereld
	var gs: Node = root.get_node("GameState")
	var c := NetClient.maak(self)
	c.lijn = NetLijn.new(40.0, 8.0, 0.01)
	c.verbind("127.0.0.1", PP, "Anna", {})
	await _wacht(10.0, func() -> bool: return c.staat == NetClient.Staat.BINNEN)
	gs.start(gs.Mode.SAMEN)
	await _wacht(90.0, func() -> bool: return c.gestart and current_scene != null and current_scene.get("net_spel") != null and current_scene.is_processing())
	m = current_scene
	var bas := Bas.new()
	bas.net.lijn = NetLijn.new(40.0, 8.0, 0.01)
	root.add_child(bas)
	bas.net.verbind("127.0.0.1", PP, "Bas", {})
	await _wacht(10.0, func() -> bool: return bas.net.gestart)
	await _wacht(1.5)
	ik = c.mijn_id
	var hij := bas.net.mijn_id
	var b: BaldurMode = m.baldur

	var plek := b._wal()
	m.walker.p = Vector3(plek.x, MaasgroepSite.QUAY_H, plek.y)
	await _wacht(0.3)
	await _toets(KEY_ENTER)
	await _wacht(3.0, func() -> bool: return b.driving)
	_assert(b.driving and w.motorboot("baldur").man == ik, "Anna stuurt de Baldur")
	await _toets(KEY_9)
	await _wacht(0.6)
	_assert(w.motorboot("baldur").sleep.links.is_empty(), "haar vlet ligt nog in de haven: te ver om aan te haken")

	m.walker.losgooien()
	await _leg_baldur(0.0, 0.0)
	_leg_vlet(ik, -8.0, 0.0)
	await _wacht(1.5)
	await _toets(KEY_9)
	await _wacht(3.0, func() -> bool: return b.aangehaakt())
	_assert(w.motorboot("baldur").sleep.ids() == [ik] and b.aangehaakt() and m.in_sleep(), "9: haar eigen vlet hangt aan de beting")
	_assert(bas.net._plek_in(bas.net.lijnen_motorboot(), ik) == 0, "Bas ziet de lijn ook")
	var r := await _vaar(ik, 14.0)
	_assert(r[0] > 8.0 and b.aangehaakt(), "de vlet komt mee (%.0f m, Baldur %.1f tot %.1f km/u)" % [r[0], r[2] * 3.6, r[1] * 3.6])
	_assert(r[3] > 0.95, "hij blijft rechtop")
	_assert(r[4] > 50.0, "de Baldur voelt de vlet trekken (%.0f N)" % r[4])
	var gat := (b.ship.get_transform() * b.sleep.beting).distance_to(m.phys.get_boat_transform() * Sleep.BOEG)
	_assert(absf(gat - float(b.lijnen()[0]["lang"] if b.aangehaakt() else 0.0)) < 0.6, "de lijn staat strak, %.1f m" % gat)

	# Bas haakt achteraan
	var p: BoatPhysics = w.boten[ik]["phys"]
	b.ship.lever = 0.0
	await _wacht(30.0, func() -> bool: return b.ship.speed < 0.5 and p.get_world_velocity().length() < 0.6)
	var f := p.get_boat_transform().basis.x
	var q := p.pos - f * 9.5
	w.boten[hij]["phys"].reset_state(q.x, q.z, p.get_compass_heading() if p.has_method("get_compass_heading") else PI * 0.5 - p.yaw)
	w.boten[hij]["resets"] += 1
	w.boten[hij]["moor"] = {}
	await _wacht(0.6)
	bas.net.vraag_haak(true)
	await _wacht(3.0, func() -> bool: return bas.net._plek_in(bas.net.lijnen_motorboot(), hij) == 1)
	_assert(w.motorboot("baldur").sleep.ids() == [ik, hij], "Bas hangt achter de vlet van Anna")
	bas.net.harde_sprongen = 0
	r = await _vaar(hij, 12.0)
	_assert(r[0] > 4.0 and r[3] > 0.95 and w.motorboot("baldur").sleep.ids().size() == 2, "twee vletten achter elkaar (%.0f m)" % r[0])
	b.ship.lever = 0.0
	await _toets(KEY_9)
	await _wacht(3.0, func() -> bool: return c.lijnen_motorboot().is_empty())
	_assert(w.motorboot("baldur").sleep.links.is_empty() and not m.in_sleep(), "9: Anna gooit de hele sleep los")

	# Bas direct aan de beting
	_leg_vlet(ik, -60.0, 60.0)
	await _leg_baldur(0.0, 30.0)
	_leg_vlet(hij, -8.0, 30.0)
	await _wacht(1.5)
	bas.net.vraag_haak(true)
	await _wacht(3.0, func() -> bool: return bas.net._plek_in(bas.net.lijnen_motorboot(), hij) == 0)
	_assert(w.motorboot("baldur").sleep.ids() == [hij] and not b.aangehaakt() and not b.lijnen().is_empty(), "Bas haakt vanuit zijn vlet aan de beting")
	bas.ergst = 0.0
	bas.net.harde_sprongen = 0
	r = await _vaar(hij, 14.0)
	_assert(r[0] > 8.0 and r[3] > 0.95, "Bas gaat mee (%.0f m)" % r[0])
	_assert(r[4] > 50.0 and r[4] < 1500.0, "de Baldur voelt de vlet van Bas trekken (%.0f N)" % r[4])
	_assert(bas.ergst < 1.0 and bas.net.harde_sprongen <= 1, "zijn vlet klopt bij hem met de server (ergst %.2f m)" % bas.ergst)
	bas.net.vraag_haak(false)
	await _wacht(3.0, func() -> bool: return c.lijnen_motorboot().is_empty())
	_assert(w.motorboot("baldur").sleep.links.is_empty(), "Bas gooit zichzelf los")
	bas.net.vraag_haak(true)
	await _wacht(1.0)
	m.terug_naar_start()
	await _wacht(2.0)
	_assert(w.motorboot("baldur").sleep.links.is_empty() and b.in_box(), "terug naar de box: de sleep is los")
	_assert(w.pak_los().size() < 1300, "het tweede bericht blijft klein (%d bytes)" % w.pak_los().size())
	print("DONE: %d failures" % _fouten)
	gs.back_to_menu()
	await _wacht(0.5)
	srv.stop()
	quit(1 if _fouten > 0 else 0)
