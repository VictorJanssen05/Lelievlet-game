extends SceneTree
## Slepen: Thor met drie vletten. Kracht in de lijnen, vaart, zwaard op of neer, wel of niet sturen.
## Run: godot --headless --path . --script res://tests/test_sleep.gd

const DT := 1.0 / 60.0
var _fouten := 0


func _assert(goed: bool, t: String) -> void:
	print("  [PASS] " if goed else "  [FAIL] ", t)
	if not goed:
		_fouten += 1


## 45 s slepen; geeft vaart (km/u), grootste scheefstand per vlet (graden), piek- en gemiddelde trekkracht.
func _vaar(model: ModelData, zwaard: float, sturen: bool) -> Dictionary:
	var env := EnvState.new()
	env.wind_speed = 2.5
	env.gust_enabled = false
	env.rebuild_waves()
	var th := ThorPhysics.new()
	th.start_engine()
	var sl := Sleep.new()
	var bs := {}
	var x := Sleep.THOR_HEK - Sleep.TUSSEN - Sleep.BOEG.x
	for i in 3:
		var p := BoatPhysics.new()
		p.load_config()
		p.init_geometry(model)
		p.reset_state(x, 0.3 * (i % 2), PI / 2)
		p.main_hoist = 0.0
		p.jib_hoist = 0.0
		p.board = zwaard
		bs[i] = p
		sl.haak(i, Sleep.rust(i))
		x -= Sleep.TUSSEN + Sleep.BOEG.x - Sleep.HEK.x
	var uit := {"scheef": [0.0, 0.0, 0.0], "piek": 0.0, "som": 0.0, "n": 0, "gat": 0.0, "evenwicht": 0.0}
	for s in int(45.0 / DT):
		var t := s * DT
		th.lever = minf(t / 8.0, 1.0)
		th.rudder_cmd = clampf(th.yaw * 2.0 - th.r * 1.5, -1.0, 1.0)
		var xf := {}
		for i: int in bs:
			xf[i] = bs[i].get_boat_transform()
		var f := sl.stap(th.get_transform(), xf, DT)
		uit["evenwicht"] = maxf(uit["evenwicht"], ((f["thor"] as Vector3) + (f[0][0] as Vector3)).length() + ((f[0][1] as Vector3) + (f[1][0] as Vector3)).length())
		th.trek = [[Sleep.BETING, f["thor"]]]
		for i: int in bs:
			var p: BoatPhysics = bs[i]
			p.trek = [[Sleep.BOEG, f[i][0]], [Sleep.HEK, f[i][1]]]
			var inp := {"rudder": 0.0, "free_helm": not sturen, "sheet": 1.0, "jib_sheet": 1.0, "board": zwaard, "main_hoist": 0.0,
				"jib_hoist": 0.0, "crew_count": 2, "auto_hike": true}
			if sturen:       # richt de boeg op waar de lijn heen gaat
				var doel: Vector3 = (th.get_transform() * Sleep.BETING if i == 0 else xf[i - 1] * Sleep.HEK) - p.pos
				inp["rudder"] = clampf(-angle_difference(p.yaw, atan2(-doel.z, doel.x)) * 1.5 + p.r * 0.8, -0.4, 0.4)
			p.step(inp, env, null, DT)
		th.step(env, null, DT)
		env.sim_time += DT
		uit["piek"] = maxf(uit["piek"], sl.links[0]["f"])
		if t > 20.0:
			uit["som"] += float(sl.links[0]["f"])
			uit["n"] += 1
			for i in 3:
				uit["scheef"][i] = maxf(uit["scheef"][i], absf(rad_to_deg(angle_difference(th.yaw, bs[i].yaw))))
			var hek: Vector3 = bs[0].get_boat_transform() * Sleep.HEK
			uit["gat"] = maxf(uit["gat"], hek.distance_to(bs[1].get_boat_transform() * Sleep.BOEG))
	uit["kmu"] = th.speed * 3.6
	uit["kracht"] = uit["som"] / uit["n"]
	return uit


func _initialize() -> void:
	print("=== Slepen ===")
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	# trekken aan de paal
	var th := ThorPhysics.new()
	th.start_engine()
	for i in 600:
		th.lever = 1.0 if i > 5 else 0.0
		th.u = 0.0; th.v = 0.0; th.r = 0.0
		th.step(null, null, DT)
	var paal := (1.0 - ThorPhysics.THRUST_DED) * th.thrust
	var kw := ThorPhysics.net_torque_nm(2700.0) * 2700.0 * TAU / 60.0 / 1000.0
	_assert(kw / 0.7355 > 40.0 and kw / 0.7355 < 45.0, "motor %.0f pk" % (kw / 0.7355))
	_assert(paal > 3500.0 and paal < 6000.0, "paaltrek %.1f kN bij %d tpm" % [paal / 1000.0, th.rpm])

	var sl := Sleep.new()
	sl.haak(1, 6.0)
	var slap := sl.stap(Transform3D.IDENTITY, {1: Transform3D(Basis(), Vector3(Sleep.BETING.x - 4.0 - Sleep.BOEG.x, 0, 0))}, DT)
	_assert((slap["thor"] as Vector3) == Vector3.ZERO, "een slappe lijn duwt niet")
	sl.haak(2, 5.0)
	sl.haak(3, 5.0)
	_assert(sl.los(2) == [2, 3] and sl.ids() == [1], "wie losgooit, neemt mee wat erachter hangt")

	sl.haak(4, 5.0)
	sl.stap(Transform3D.IDENTITY, {1: Transform3D(Basis(), Vector3(-6, 0, 0)), 4: Transform3D(Basis(), Vector3(-90, 0, 0))}, DT)
	_assert(sl.ids() == [1], "een boot die ver weg is teruggezet, zit niet meer vast")

	var op := _vaar(model, 0.0, false)
	var neer := _vaar(model, 1.0, false)
	var stuur := _vaar(model, 0.0, true)
	for r: Array in [["zwaard op, niemand stuurt", op], ["zwaard neer, niemand stuurt", neer], ["zwaard op, iedereen stuurt", stuur]]:
		print("     %s: %.1f km/u, scheef %.0f / %.0f / %.0f graden, trek %.0f N (piek %.0f)" % ([r[0], r[1]["kmu"]] + r[1]["scheef"] + [r[1]["kracht"], r[1]["piek"]]))
	_assert(maxf(op["evenwicht"], neer["evenwicht"]) < 0.01, "elke lijn trekt aan beide boten even hard")
	_assert(op["kmu"] > 8.0 and op["kmu"] < 12.0, "met drie vletten %.1f km/u (los 13)" % op["kmu"])
	_assert(op["gat"] < 4.6, "de lijn blijft ongeveer 4 m (%.2f)" % op["gat"])
	_assert(op["piek"] < 8000.0, "geen onmogelijke rukken (piek %.0f N)" % op["piek"])
	_assert(op["scheef"][2] > op["scheef"][0] and op["scheef"][2] > 4.0, "ongestuurd slingert de achterste het meest")
	_assert(stuur["scheef"][2] < 0.5 * op["scheef"][2], "wie stuurt, blijft recht achter de sleep")
	_assert(neer["scheef"][2] > 1.5 * op["scheef"][2], "met het zwaard neer slingert hij veel meer")
	print("DONE: %d failures" % _fouten)
	quit(1 if _fouten > 0 else 0)
