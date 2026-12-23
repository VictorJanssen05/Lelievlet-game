extends SceneTree
## Samen zeilen door de sluis: één speler drukt op de knop, bij iedereen gaan de deuren en het water gelijk op.
## Run: godot --headless --path . --script res://tests/test_net_sluis.gd     (in echte tijd, ongeveer een minuut)

const PP := 48954
var _fouten := 0


func _assert(goed: bool, t: String) -> void:
	print("  [PASS] " if goed else "  [FAIL] ", t)
	if not goed:
		_fouten += 1


## Een speler zonder beeld, in zijn vlet.
class Speler extends Node:
	var net := NetClient.new()
	var env := EnvState.new()
	var lake := LakeData.new()
	var phys := BoatPhysics.new()
	var st := {"rudder": 0.0, "sheet": 1.0, "jib_sheet": 1.0, "board": 0.0, "auto_hike": true, "main_hoist": 0.0, "jib_hoist": 0.0}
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
		net.werk_bij(phys)
		if meten:
			ergst = maxf(ergst, net.laatste_verschil)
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
	var t0 := NetProtocol.nu_ms()
	while NetProtocol.nu_ms() - t0 < sec * 1000.0 and not (tot.is_valid() and tot.call()):
		await process_frame


func _run() -> void:
	print("=== Samen zeilen door de sluis ===")
	NetProtocol.klok_schaal = 0.5         # server en twee spelers in één proces
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var srv := NetServer.new()
	root.add_child(srv)
	srv.start({"naam": "Proef", "poort": PP, "vindbaar": false, "wind": 0})
	srv.lijn = NetLijn.new(40.0, 8.0, 0.01)
	var a := Speler.new(model)
	var b := Speler.new(model)
	var c := Speler.new(model)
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
	a.net.vraag_sluis()
	await _wacht(1.0)
	_assert(int(w.lake.route.schutten[0][0]) == 1 and not a.meldingen.is_empty(), "van ver weg werkt de knop niet")
	# Anna en Bas liggen achter elkaar in de kolk van het Kralingseverlaat
	var s0: Dictionary = Vaarroute.sluizen[0]
	var r: Vector2 = s0["r"]
	for k in 2:
		var id: int = [a, b][k].net.mijn_id
		var p: Vector2 = (s0["a"] as Vector2).lerp(s0["b"], 0.3 + 0.35 * k)
		w.boten[id]["phys"].reset_state(p.x, p.y, atan2(-r.x, r.y))
		w.boten[id]["resets"] += 1
	await _wacht(1.5)
	a.net.vraag_sluis()
	await _wacht(3.0, func() -> bool: return int(a.lake.route.schutten[0][0]) == 0 and int(b.lake.route.schutten[0][0]) == 0)
	_assert(w.lake.route.schutten == a.lake.route.schutten and w.lake.route.schutten == b.lake.route.schutten and int(b.lake.route.schutten[0][0]) == 0, "iedereen heeft dezelfde stand van de sluis (%s, %s, %s)" % [w.lake.route.schutten, a.lake.route.schutten, b.lake.route.schutten])
	b.net.vraag_sluis()
	await _wacht(1.0)
	_assert("De sluis is al bezig." in b.meldingen, "Bas kan er niet tussendoor drukken")
	a.meten = true
	b.meten = true
	# wie er halverwege bij komt, ziet de sluis ook bezig
	c.net.lijn = NetLijn.new(40.0, 8.0, 0.01)
	root.add_child(c)
	c.net.verbind("127.0.0.1", PP, "Cas", {})
	await _wacht(6.0, func() -> bool: return c.net.gestart)
	await _wacht(0.5)
	_assert(c.lake.route.schutten == w.lake.route.schutten, "Cas komt er later bij en ziet dezelfde stand")
	await _wacht(110.0, func() -> bool: return w.lake.route.bezig(0, w.env.sim_time) <= 0.0)
	await _wacht(1.0)
	for s: Speler in [a, b]:
		var y: float = w.boten[s.net.mijn_id]["phys"].pos.y
		_assert(absf(s.phys.pos.y - Vaarroute.PEIL[1]) < 0.3 and absf(y - s.phys.pos.y) < 0.1, "1,35 m omhoog, bij de speler en op de server gelijk (y %.2f en %.2f)" % [s.phys.pos.y, y])
		_assert(s.ergst < 0.5, "geen sprongen tijdens het schutten (ergst %.2f m)" % s.ergst)
	_assert(w.lake.route.deur_open(0, 0, w.env.sim_time) == 1.0, "de deuren naar de Boezem staan open")
	print("DONE fouten=", _fouten)
	quit(1 if _fouten else 0)
