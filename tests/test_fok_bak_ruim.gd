extends "res://tests/test_sail.gd"
## Ruime wind, fok bak, grootzeil iets aangehaald, roer midden: de boot loeft op. Hij bleef rechtdoor varen, omdat
## het overtrokken grootzeil in de berekening te veel extra wind in de bakke fok blies.
## Rond 120 tot 130 graden houdt de bakke fok hem tegen: verder oploeven tot aan de wind hoort niet.

func _initialize() -> void:
	for twa: float in [150.0, -150.0]:
		var eind := _koers_na(twa)
		_assert(eind < 137.0, "fok bak op %.0f graden: de boot loeft op (na 36 s op %.0f)" % [twa, eind])
		_assert(eind > 100.0, "de bakke fok houdt hem daarna tegen (%.0f)" % eind)
	quit(1 if _failures else 0)


## Eerst 8 s koers houden, dan 36 s met het roer midden. Geeft de hoek met de wind.
func _koers_na(twa: float) -> float:
	var ctx := _make_sim(5.5)
	var env: EnvState = ctx["env"]
	var phys: BoatPhysics = ctx["phys"]
	phys.reset_state(0, 0, deg_to_rad(225.0 + twa))
	phys.u = 1.8
	var inp := {"rudder": 0.0, "sheet": 0.5, "jib_sheet": 0.2, "jib_mode": "bak", "board": 1.0, "auto_hike": true}
	var hd := twa
	for i in 60 * 44:
		inp["rudder"] = clampf(-(hd - twa) * 0.04 - phys.r, -0.5, 0.5) if i < 480 else 0.0
		phys.step(inp, env, null, 1.0 / 60.0)
		env.sim_time += 1.0 / 60.0
		hd = rad_to_deg(wrapf(PI * 0.5 - phys.yaw - deg_to_rad(225.0), -PI, PI))
	return absf(hd)
