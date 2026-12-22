extends "res://tests/test_sail.gd"
## De fok gaat nooit vanzelf over: de gekozen schoot blijft aan door de wind heen, tot de speler wisselt.

func _initialize() -> void:
	var ctx := _make_sim(6.2)
	var env: EnvState = ctx["env"]
	var phys: BoatPhysics = ctx["phys"]
	phys.reset_state(0, 0, deg_to_rad(225.0 + 50.0))
	phys.u = 1.4
	var inp := {"rudder": 0.0, "sheet": 0.2, "jib_sheet": 0.2, "jib_mode": "normal", "board": 1.0, "auto_hike": true}
	var goed := true
	var t := 0.0
	var begin := ""
	var hd := 50.0
	while t < 30.0 and hd > -25.0:
		phys.kies_fok_kant(inp)
		hd = rad_to_deg(wrapf(PI * 0.5 - phys.yaw - deg_to_rad(225.0), -PI, PI))
		inp["rudder"] = clampf(-(hd - 50.0) * 0.03 - phys.r * 0.8, -0.4, 0.4) if t < 6.0 else -0.6
		phys.step(inp, env, null, 1.0 / 60.0)
		env.sim_time += 1.0 / 60.0
		t += 1.0 / 60.0
		if t > 5.0 and begin == "":
			begin = str(inp["jib_mode"])
			goed = _meld(begin in ["sb", "bb"] and not phys.fok_over, "voor de overstag trekt de fok aan lij (%s)" % begin) and goed
	goed = _meld(hd < -20.0, "de boeg is door de wind (%.0f graden)" % hd) and goed
	goed = _meld(str(inp["jib_mode"]) == begin and phys.fok_kant() == begin and phys.fok_over, "dezelfde schoot staat nog aan: de fok staat bak") and goed
	var zij := signf(phys.jib_cloth.pos[phys.jib_cloth.nu].z)
	phys.wissel_fok(inp)
	for i in 180:
		inp["rudder"] = 0.0
		phys.step(inp, env, null, 1.0 / 60.0)
		env.sim_time += 1.0 / 60.0
	goed = _meld(str(inp["jib_mode"]) != begin and not phys.fok_over and signf(phys.jib_cloth.pos[phys.jib_cloth.nu].z) == -zij, "na wisselen staat de fok aan de andere kant") and goed
	var over := NetProtocol.lees_invoer(NetProtocol.pak_invoer(inp))
	goed = _meld(over["jib_mode"] == inp["jib_mode"], "de keuze gaat mee naar de server") and goed
	quit(0 if goed else 1)


func _meld(ok: bool, wat: String) -> bool:
	print("%s %s" % ["PASS" if ok else "FAIL", wat])
	return ok
