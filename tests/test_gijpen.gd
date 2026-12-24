extends "res://tests/test_sail.gd"
## Gijpen recht voor de wind en "superstrakke" schoten (Victor, 2026-12-24): helemaal aangehaald staat het grootzeil in het
## midden. De fok komt tot de lijn naar zijn leioog en wordt daarna alleen platter. Aan de wind vaar je net wat losser harder. Schoot in en weer uit bij recht voor de wind = gijp.

const DT := 1.0 / 60.0


func _initialize() -> void:
	print("=== Gijpen en superstrakke schoten ===")
	_assert(SailCloth.giek_hoek(0.0) <= 1.5, "schoot helemaal strak: giek in het midden")
	_assert(is_equal_approx(SailCloth.giek_hoek(SailCloth.STRAK), lerpf(8.0, 80.0, SailCloth.STRAK)), "geen sprong bij de overgang")
	_assert(is_equal_approx(SailCloth.giek_hoek(0.5), 44.0), "ruimere standen zijn gelijk gebleven")

	var s := 0.3
	for i in 300:
		s = SchootLoop.trek(s, -DT * 0.3)
	_assert(s == 0.0, "de schoot komt helemaal binnen")
	for i in 600:
		s = SchootLoop.trek(s, DT * 0.3)
	_assert(s == 1.0, "en gaat weer helemaal uit")

	var super_ := _aan_de_wind(0.0, 0.0)
	var losser := _aan_de_wind(0.08, 0.09)
	_assert(super_["fok"] > 18.0, "fok helemaal strak blijft bij de lijn naar zijn leioog (%.0f graden, losser %.0f)" % [super_["fok"], losser["fok"]])
	var plat := _aan_de_wind(0.08, 0.0)
	_assert(plat["bol"] < losser["bol"] * 0.75, "helemaal strak trekt de bolling uit de fok (%.0f%% tegen %.0f%%)" % [plat["bol"] * 100.0, losser["bol"] * 100.0])
	_assert(plat["u"] < losser["u"] * 0.99, "met een platte fok vaart hij langzamer (%.2f tegen %.2f m/s)" % [plat["u"], losser["u"]])
	_assert(losser["u"] > super_["u"] * 1.08, "aan de wind net wat losser is sneller (%.2f tegen %.2f m/s)" % [losser["u"], super_["u"]])

	for wind: float in [3.5, 5.5, 8.0]:
		for boeg: float in [1.0, -1.0]:
			_assert(_schoot_in_en_uit(wind, 180.0, boeg), "%.1f m/s, recht voor de wind, boeg %d: het zeil komt over" % [wind, boeg])
	for boeg: float in [1.0, -1.0]:
		_assert(not _schoot_in_en_uit(5.5, 160.0, boeg), "ruime wind, boeg %d: het zeil blijft aan zijn eigen kant" % boeg)
	print("=== %d fouten ===" % _failures)
	quit(1 if _failures else 0)


func _twa(p: BoatPhysics) -> float:
	return rad_to_deg(wrapf(p.get_compass_heading() - deg_to_rad(225.0), -PI, PI))


func _stap(c: Dictionary, inp: Dictionary, koers: float) -> void:
	var p: BoatPhysics = c["phys"]
	var env: EnvState = c["env"]
	inp["rudder"] = clampf(deg_to_rad(wrapf(koers - _twa(p), -180.0, 180.0)) * 2.6 + p.r * 1.4, -1.0, 1.0)
	p.step(inp, env, null, DT)
	env.sim_time += DT


func _aan_de_wind(groot: float, fok: float) -> Dictionary:
	var c := _make_sim(5.5)
	var p: BoatPhysics = c["phys"]
	p.reset_state(0, 0, deg_to_rad(225.0 + 55.0))
	p.u = 1.5
	var u := 0.0
	var bol := 0.0
	for i in 60 * 40:
		_stap(c, {"sheet": groot, "jib_sheet": fok, "jib_mode": "normal", "board": 1.0, "auto_hike": true}, 55.0)
		if i >= 60 * 30:
			u += p.u / 600.0
			bol += _bolling(p.jib_cloth) / 600.0
	return {"u": u, "fok": absf(rad_to_deg(p.jib_cloth.jib_clew_angle)), "bol": bol}


## Grootste diepte van het doek onderin de fok, als deel van de koorde.
func _bolling(fok: SailCloth) -> float:
	var rij := fok.nu + 1
	var a := fok.pos[rij]
	var b := fok.pos[rij + fok.nu]
	var diep := 0.0
	for i in range(1, fok.nu):
		diep = maxf(diep, (fok.pos[rij + i] - a).cross((b - a).normalized()).length())
	return diep / a.distance_to(b)


## Schoot helemaal in en meteen weer uit, op een vaste koers. Staat de giek daarna aan de andere kant?
func _schoot_in_en_uit(wind: float, koers: float, boeg: float) -> bool:
	var c := _make_sim(wind)
	var p: BoatPhysics = c["phys"]
	p.reset_state(0, 0, deg_to_rad(225.0 + 160.0 * boeg))
	p.u = 1.5
	var inp := {"sheet": 0.5, "jib_sheet": 0.5, "jib_mode": "normal", "board": 1.0, "auto_hike": true}
	var was := 0.0
	for i in 60 * 14:
		var t := i * DT
		if i == 180:
			was = signf(p.boom)
		if t > 5.0:
			inp["sheet"] = SchootLoop.trek(float(inp["sheet"]), DT * (-0.3 if t < 8.0 else 0.3))
		_stap(c, inp, minf(160.0 + maxf(0.0, t - 1.0) * 6.0, koers) * boeg)
	return signf(p.boom) == -was and absf(p.boom) > deg_to_rad(30.0)
