extends "res://tests/test_sail.gd"
## Wrikken (scripts/core/boat_physics.gd): met gestreken zeilen en de wrikriem (input "wrik") komt de vlet op gang tot
## ruim 2 knopen, en met het roer stuur je de riem: dezelfde kant op als het roer bij varen.

func _initialize() -> void:
	var fails := 0
	var uit := []
	for rud: float in [0.0, 0.6]:
		var ctx := _make_sim(1.0)
		var env: EnvState = ctx["env"]
		var phys: BoatPhysics = ctx["phys"]
		phys.reset_state(0.0, 0.0, deg_to_rad(225.0))   # neus in de wind: de zeilen (gestreken) doen niets
		var h0 := phys.get_compass_heading()
		var inp := {"rudder": rud, "sheet": 1.0, "jib_sheet": 1.0, "main_hoist": 0.0, "jib_hoist": 0.0, "board": 1.0, "wrik": 1.0}
		var dh5 := 0.0
		for i in range(60 * 30):
			env.sim_time += 1.0 / 60.0
			phys.step(inp, env, null, 1.0 / 60.0)
			if i == 60 * 8:
				dh5 = wrapf(rad_to_deg(phys.get_compass_heading() - h0), -180.0, 180.0)
		var dh := wrapf(rad_to_deg(phys.get_compass_heading() - h0), -180.0, 180.0)
		uit.append([phys.u, dh5])
		print("roer %.1f: na 30 s %.2f m/s (%.1f kn), na 8 s koers %+.0f graden, riem %.0f N" % [rud, phys.u, phys.u / 0.5144, dh5, phys.wrik_kracht])
	var ok1: bool = uit[0][0] > 0.6 and uit[0][0] < 1.25 and absf(uit[0][1]) < 15.0
	print("  [%s] rechtdoor wrikken: %.2f m/s (verwacht 0,6-1,25 m/s, ~1,2-2,4 kn)" % ["PASS" if ok1 else "FAIL", uit[0][0]])
	# roer +0,6 bij gewoon varen draait de koers omhoog (kompas +): wrikken met roer moet dezelfde kant op
	var ok2: bool = uit[1][1] > 20.0
	print("  [%s] met roer +0,6 draait hij dezelfde kant op als met het roer bij varen (%+.0f graden in 8 s)" % ["PASS" if ok2 else "FAIL", uit[1][1]])
	fails += 0 if ok1 else 1
	fails += 0 if ok2 else 1
	fails += _achteruit()
	print("DONE %s" % ("FAIL" if fails > 0 else "OK"))
	quit(1 if fails > 0 else 0)


## Achteruit gaat net zo hard als vooruit, ook met een stevige wind van achteren, en hij stuurt als met het roer in
## achteruit: roer + laat de boeg de andere kant op gaan dan vooruit.
func _achteruit() -> int:
	var fails := 0
	for geval: Array in [[1.0, 0.0, 0.0], [7.0, 180.0, 0.0], [1.0, 0.0, 0.6], [1.0, 0.0, -0.6]]:      # wind m/s, wind van (graden t.o.v. de boeg), roer
		var ctx := _make_sim(float(geval[0]))
		var env: EnvState = ctx["env"]
		var phys: BoatPhysics = ctx["phys"]
		phys.reset_state(0.0, 0.0, deg_to_rad(225.0))
		var h0 := phys.get_compass_heading()
		env.wind_base_from = h0 + deg_to_rad(float(geval[1]))
		env.wind_from = env.wind_base_from
		var p0 := phys.pos
		var voor := Vector3(cos(phys.yaw), 0.0, -sin(phys.yaw))
		var inp := {"rudder": geval[2], "sheet": 1.0, "jib_sheet": 1.0, "main_hoist": 0.0, "jib_hoist": 0.0, "board": 1.0, "wrik": -1.0, "wrikstand": true}
		var dh8 := 0.0
		for i in range(60 * 20):
			env.sim_time += 1.0 / 60.0
			phys.step(inp, env, null, 1.0 / 60.0)
			if i == 60 * 8:
				dh8 = wrapf(rad_to_deg(phys.get_compass_heading() - h0), -180.0, 180.0)
		var weg := -(phys.pos - p0).dot(voor)
		var roer := float(geval[2])
		var ok := weg > (10.0 if float(geval[0]) < 3.0 else 4.0) if roer == 0.0 else dh8 * signf(roer) < -10.0
		print("  [%s] achteruit, wind %.0f m/s van %.0f graden, roer %+.1f: %.1f m naar achteren in 20 s, %.2f m/s, koers na 8 s %+.0f" % ["PASS" if ok else "FAIL", geval[0], geval[1], roer, weg, phys.u, dh8])
		fails += 0 if ok else 1
	return fails
