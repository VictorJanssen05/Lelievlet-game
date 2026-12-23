extends SceneTree
## Samen zeilen met de Thor: iemand pakt het stuurwiel, een vlet haakt aan, en bij allebei klopt het beeld met de server.
## Run: godot --headless --path . --script res://tests/test_net_thor.gd     (in echte tijd, ongeveer een halve minuut)

const PP := 48950
var _fouten := 0


func _assert(goed: bool, t: String) -> void:
	print("  [PASS] " if goed else "  [FAIL] ", t)
	if not goed:
		_fouten += 1


## Een speler zonder beeld: doet hetzelfde als main.gd met ThorMode.
class Speler extends Node:
	var net := NetClient.new()
	var env := EnvState.new()
	var lake := LakeData.new()
	var phys := BoatPhysics.new()
	var thor := ThorPhysics.new()
	var rib := RibPhysics.new()
	var rb := {"rudder": 0.0, "lever": 0.0, "outhaul": 0.4}
	var st := {"rudder": 0.0, "sheet": 1.0, "jib_sheet": 1.0, "board": 0.0, "auto_hike": true, "main_hoist": 0.0, "jib_hoist": 0.0}
	var th := {"rudder": 0.0, "lever": 0.0, "motor": false}
	var acc := 0.0
	var ergst := 0.0
	var meten := false
	var meldingen: Array[String] = []

	func _init(model: ModelData) -> void:
		lake.load_from_file("res://data/plas.json")
		env.amp_scale_cb = Callable(lake, "amp_scale")
		env.shelter_cb = Callable(lake, "shelter_at")
		env.fetch_cb = Callable(lake, "fetch_at")
		env.golf_map_cb = Callable(lake, "update_golfgroei")
		env.golf_at_cb = Callable(lake, "golf_at")
		phys.load_config()
		phys.init_geometry(model)
		phys.havens = MaasgroepSite.new(lake).havens
		net.gemeld.connect(func(t: String) -> void: meldingen.append(t))
		net.binnen.connect(func() -> void: NetWereld.zet_wind(env, lake, net.wind["stand"], net.wind["van"]))
		add_child(net)

	func _process(dt: float) -> void:
		if net.staat != NetClient.Staat.BINNEN:
			return
		net.werk_bij(phys, thor, rib)
		if meten:
			ergst = maxf(ergst, net.laatste_verschil)
		acc = acc + minf(dt, 0.05) * NetProtocol.klok_schaal * net.tempo if net.gestart else 0.0
		var n := 0
		while acc >= NetProtocol.TIK and n < 4:
			if net.stuur_ik_thor():
				var i := net.voor_stap(th, env, lake, phys, thor)
				NetWereld.stuur_thor(thor, i)
				thor.step(env, lake, NetProtocol.TIK)
			elif net.op_rib():
				NetWereld.stuur_rib(rib, net.voor_stap(rb, env, lake, phys, thor, rib))
				rib.step(env, lake, NetProtocol.TIK)
			else:
				phys.step(net.voor_stap(st, env, lake, phys, thor), env, lake, NetProtocol.TIK)
			net.na_stap(phys, thor, rib)
			acc -= NetProtocol.TIK
			n += 1


func _initialize() -> void:
	_run.call_deferred()


func _wacht(sec: float, tot := Callable()) -> void:
	var t0 := NetProtocol.nu_ms()
	while NetProtocol.nu_ms() - t0 < sec * 1000.0 and not (tot.is_valid() and tot.call()):
		await process_frame


## Overstappen in de RIB, varen, en terug in de vlet.
func _rib(w: NetWereld, a: Speler, b: Speler) -> void:
	var ik := a.net.mijn_id
	var plek: Dictionary = w.startplek(3)
	w.boten[ik]["phys"].reset_state(plek["x"], plek["z"], plek["koers"])
	w.boten[ik]["resets"] += 1
	a.net.vraag_rib("in")
	await _wacht(3.0, func() -> bool: return a.net.op_rib() and not b.net.kijk_rib(ik).is_empty())
	await _wacht(0.8)
	_assert(a.net.op_rib() and w.ribs.has(ik) and b.net.in_rib(ik) and bool(b.net.kijk(ik).get("onbemand", false)), "Anna stapt over in de RIB, haar vlet blijft onbemand liggen")
	await _wacht(1.0)
	var p0: Vector3 = w.ribs[ik]["phys"].pos
	a.ergst = 0.0
	a.net.harde_sprongen = 0
	a.rb["lever"] = 0.6
	var t0 := NetProtocol.nu_ms()
	var top := 0.0
	while NetProtocol.nu_ms() - t0 < 7000:
		a.rb["rudder"] = 0.25 * sin((NetProtocol.nu_ms() - t0) / 900.0)
		top = maxf(top, w.ribs[ik]["phys"].speed)
		await process_frame
	var p1: Vector3 = w.ribs[ik]["phys"].pos
	_assert(top > 3.0 and p1.distance_to(p0) > 10.0, "de RIB vaart %.0f km/u" % (top * 3.6))
	_assert(a.ergst < 0.6 and a.net.harde_sprongen == 0, "RIB bij Anna gelijk met de server (ergst %.2f m)" % a.ergst)
	_assert((b.net.kijk_rib(ik)["pos"] as Vector3).distance_to(p1) < 6.0, "Bas ziet haar varen")
	a.rb["lever"] = 0.0
	a.net.vraag_rib("weg")
	await _wacht(3.0, func() -> bool: return not a.net.op_rib() and not b.net.in_rib(ik))
	await _wacht(0.8)
	_assert(not w.ribs.has(ik) and not a.net.op_rib() and not b.net.kijk(ik).get("onbemand", true), "terug in de vlet")


func _run() -> void:
	print("=== Samen zeilen met de Thor ===")
	NetProtocol.klok_schaal = 0.5         # server en twee spelers in één proces
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var srv := NetServer.new()
	root.add_child(srv)
	srv.start({"naam": "Proef", "poort": PP, "vindbaar": false, "wind": 0})
	srv.lijn = NetLijn.new(40.0, 8.0, 0.01)
	var a := Speler.new(model)
	var b := Speler.new(model)
	var i := 0
	for s: Speler in [a, b]:
		s.net.lijn = NetLijn.new(40.0, 8.0, 0.01)
		root.add_child(s)
		s.net.verbind("127.0.0.1", PP, ["Anna", "Bas"][i], {})
		await _wacht(6.0, func() -> bool: return s.net.gestart)
		i += 1
	_assert(a.net.gestart and b.net.gestart, "allebei binnen")
	var w := srv.wereld
	for s: Speler in [a, b]:      # iedereen begint vastgemaakt in de haven; deze proef begint op het water
		w.reset(s.net.mijn_id)
	await _wacht(0.5)
	_assert(not a.net.thor_nu().is_empty() and bool(a.net.thor_nu()["vast"]), "de Thor ligt afgemeerd in de haven")

	a.net.vraag_thor(true)
	await _wacht(3.0, func() -> bool: return a.net.stuur_ik_thor())
	_assert(w.stuurman == a.net.mijn_id and a.net.stuur_ik_thor(), "Anna staat aan het stuurwiel")
	b.net.vraag_thor(true)
	await _wacht(1.5)
	_assert(w.stuurman == a.net.mijn_id and not b.meldingen.is_empty(), "Bas krijgt te horen dat er al iemand stuurt")
	_assert(bool(b.net.kijk(a.net.mijn_id).get("onbemand", false)), "de vlet van Anna blijft onbemand liggen")

	b.net.vraag_haak(true)
	await _wacht(1.0)
	_assert(w.sleep.links.is_empty(), "van ver weg kun je niet aanhaken")
	# leg de Thor op open water, met Bas erachter
	var plek: Dictionary = w.startplek(6)
	var pb: BoatPhysics = w.boten[b.net.mijn_id]["phys"]
	var koers := float(plek["koers"])
	var f := Vector2(sin(koers), -cos(koers))
	w.thor.reset_state(plek["x"], plek["z"], PI * 0.5 - koers)
	w.thor_resets += 1
	pb.reset_state(float(plek["x"]) - f.x * 11.5, float(plek["z"]) - f.y * 11.5, koers)
	w.boten[b.net.mijn_id]["resets"] += 1
	await _wacht(1.0)
	b.net.vraag_haak(true)
	await _wacht(3.0, func() -> bool: return b.net.in_sleep(b.net.mijn_id) == 0)
	_assert(w.sleep.ids() == [b.net.mijn_id] and b.net.in_sleep(b.net.mijn_id) == 0, "van dichtbij wel")
	a.th["motor"] = true
	await _wacht(0.8)
	a.th["lever"] = 0.5
	await _wacht(4.0)
	a.meten = true
	b.meten = true
	var p0 := pb.pos
	var t0 := NetProtocol.nu_ms()
	while NetProtocol.nu_ms() - t0 < 12000:
		a.th["rudder"] = 0.15 * sin((NetProtocol.nu_ms() - t0) / 2500.0)
		await process_frame
	_assert(w.thor.speed > 1.2 and pb.pos.distance_to(p0) > 12.0, "de Thor vaart %.1f km/u en Bas gaat mee (%.0f m)" % [w.thor.speed * 3.6, pb.pos.distance_to(p0)])
	_assert(a.ergst < 0.5 and a.net.harde_sprongen == 0, "Thor bij Anna gelijk met de server (ergst %.2f m)" % a.ergst)
	_assert(b.ergst < 0.5 and b.net.harde_sprongen <= 1, "gesleepte vlet bij Bas gelijk met de server (ergst %.2f m)" % b.ergst)
	var gat := (w.thor.get_transform() * Sleep.BETING).distance_to(pb.get_boat_transform() * Sleep.BOEG)
	_assert(gat < Sleep.rust(0) + 0.6, "de lijn houdt hem op %.1f m van de beting" % gat)

	a.net.vraag_thor(false)
	await _wacht(3.0, func() -> bool: return not a.net.stuur_ik_thor() and w.stuurman == 0 and not b.net.kijk(a.net.mijn_id).get("onbemand", true))
	_assert(w.stuurman == 0 and not b.net.kijk(a.net.mijn_id).get("onbemand", true) and w.sleep.ids().size() == 1, "stuurwiel los: Anna heeft haar vlet terug, de sleep blijft hangen")
	b.net.vraag_haak(false)
	await _wacht(3.0, func() -> bool: return b.net.in_sleep(b.net.mijn_id) < 0)
	_assert(w.sleep.links.is_empty(), "losgooien")
	await _rib(w, a, b)
	a.net.vraag_thor(true)
	await _wacht(3.0, func() -> bool: return a.net.stuur_ik_thor())
	a.net.stop()
	await _wacht(3.0, func() -> bool: return w.stuurman == 0)
	_assert(w.stuurman == 0 and w.boten.size() == 1, "schipper weg: het stuurwiel is weer vrij")

	# acht vletten in de sleep: past het in een stap?
	var vol := NetWereld.new()
	for n in 8:
		vol.nieuwe_boot(n + 1)
	vol.neem_thor(8)
	var q: Dictionary = vol.startplek(0)
	var g := vol.lake.start_point
	var weg := Vector2(-float(g["gx"]), -float(g["gz"])).normalized()      # van de wal af
	var yaw := atan2(-weg.y, weg.x)
	vol.thor.reset_state(float(q["x"]) + weg.x * 70.0, float(q["z"]) + weg.y * 70.0, yaw)
	for n in 7:
		var ver := 70.0 + Sleep.THOR_HEK - Sleep.TUSSEN - Sleep.BOEG.x - n * (Sleep.TUSSEN + Sleep.BOEG.x - Sleep.HEK.x)
		vol.boten[n + 1]["phys"].reset_state(float(q["x"]) + weg.x * ver, float(q["z"]) + weg.y * ver, PI * 0.5 - yaw)
		vol.sleep.haak(n + 1, Sleep.rust(n))
	for n in 60:
		vol.stap()
	var u0 := Time.get_ticks_usec()
	for n in 200:
		vol.stap()
	var ms := (Time.get_ticks_usec() - u0) / 200000.0
	_assert(vol.sleep.links.size() == 7 and vol.thor.pos.is_finite(), "zeven vletten aan de sleep")
	_assert(vol.pak_standen().size() < 1300, "standen passen in één pakketje (%d bytes)" % vol.pak_standen().size())
	print("     Thor met zeven vletten: %.1f ms per stap (beschikbaar: 16,7)" % ms)
	print("DONE: %d failures" % _fouten)
	srv.stop()
	quit(1 if _fouten > 0 else 0)
