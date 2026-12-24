extends SceneTree
## De oefenpontons bij de zeilschool: liggen ze goed, bots je ertegen, en vaart de robot elke oefening uit vanaf een
## willekeurige plek, ook als de wind anders staat? Rekent zonder beeld.
## Run: godot --headless --path . --script res://tests/test_pontons.gd [-- ponton 0..2 [oefening]]
## Zonder ponton: de plek, de botsing en elke oefening een keer, verdeeld over de pontons. Met ponton: alle oefeningen daar.

const DT := 1.0 / 60.0

var _fouten := 0
var lake := LakeData.new()
var phys := BoatPhysics.new()
var env := EnvState.new()
var site: MaasgroepSite
var inp := {"rudder": 0.0, "player": 0.0, "sheet": 0.45, "jib_sheet": 0.45, "jib_mode": "normal", "board": 1.0, "piekeval": 0.55, "main_hoist": 1.0,
	"wrik": 0.0, "wrikstand": false, "jib_hoist": 1.0, "rif": 0.0, "stormfok": false, "outhaul": 0.5, "jib_lead": 0.45, "crew_trim_x": 0.0, "crew_hike_z": 0.0,
	"crew_count": 2, "auto_hike": true, "bailing": false, "touch_rudder": false, "touch_rudder_val": 0.0}


func _assert(goed: bool, t: String) -> void:
	print("  [PASS] " if goed else "  [FAIL] ", t)
	_fouten += 0 if goed else 1


func _init() -> void:
	lake.load_from_file(Kaart.bestand(Kaart.HARDERHAVEN))
	site = Kaart.site(lake)
	var arg := OS.get_cmdline_user_args()
	_begin_boot()
	if arg.is_empty():
		_plek()
		_botsing()
		_lijn()
		var k := 0
		for o: Dictionary in PontonOefening.lijst():
			_vaar(o, int(o["wsa"]), 225.0, k % Pontons.LIJST.size())
			k += 1
		_vaar(PontonOefening.van_id("hogerwal"), 2, 20.0, 2)
		_vaar(PontonOefening.van_id("lagerwal"), 3, 110.0, 0)
	else:
		for o: Dictionary in PontonOefening.lijst():
			if arg.size() < 2 or arg[1] == o["id"]:
				for w: float in [225.0, 60.0]:
					_vaar(o, int(o["wsa"]), w, int(arg[0]))
	print("=== %d fouten ===" % _fouten)
	quit(1 if _fouten > 0 else 0)


func _begin_boot() -> void:
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	phys.load_config()
	phys.init_geometry(model)
	phys.static_obstacles = site.obstacles()
	phys.havens = site.havens


func _plek() -> void:
	print("-- plek")
	var vast := site.obstacles()
	for i in Pontons.LIJST.size():
		var p := Pontons.plek(i)
		var ton := INF
		for t: Dictionary in Betonning.lijst():
			ton = minf(ton, p.distance_to(Vector2(t["x"], t["z"])))
		var vrij := INF
		for o: Dictionary in vast:
			vrij = minf(vrij, Geometry2D.get_closest_point_to_segment(p, o["a"], o["b"]).distance_to(p) - float(o["r"]))
		_assert(-lake.land_sdf(p.x, p.y) > 70.0 and ton > 80.0 and vrij > 40.0, "%s: %d m van de kant, %d m van een ton, %d m van steigers en boten" % [Pontons.naam(i), -lake.land_sdf(p.x, p.y), ton, vrij])
		var ruim := INF      # elke boei van elke oefening ligt in vrij water, uit elke windrichting
		for w in 24:
			var veld := Oefenveld.new(p, TAU * w / 24.0)
			for o: Dictionary in PontonOefening.lijst():
				ruim = minf(ruim, PontonOefening.ruimte(o, veld, lake, vast, PontonOefening.passend(o, veld, lake, vast)))
		_assert(ruim > 10.0, "%s: de krapste boei ligt %d m vrij" % [Pontons.naam(i), ruim])
	_assert(Kaart.site(_plas()).havens.pontons == null, "op de Kralingse Plas liggen er geen")


func _plas() -> LakeData:
	var l := LakeData.new()
	l.load_from_file(Kaart.bestand(Kaart.PLAS))
	return l


func _botsing() -> void:
	print("-- botsing en dek")
	var h := site.havens
	for i in Pontons.LIJST.size():
		var goed := true
		for wind: float in [0.0, 1.0, 4.0]:
			h.pontons.zet_wind(wind)
			var p := Pontons.plek(i)
			var op := CourseLoader.compass_to_dir(wind)
			var l := Pontons.langs(wind)
			var half := Pontons.lang(i) * 0.5 - 0.2
			for x: float in [-half, -half * 0.4, 0.0, half]:      # de hele lange kant is recht, tot in de hoeken
				var buiten := p + l * x + op * (Pontons.breed(i) * 0.5 + 0.02)
				var binnen := p + l * x + op * (Pontons.breed(i) * 0.5 - 0.02)
				goed = goed and _in(h.bij(buiten.x, buiten.y), buiten) <= 0.0 and _in(h.bij(binnen.x, binnen.y), binnen) > 0.0
				goed = goed and is_nan(site.deck_h(buiten.x, buiten.y)) and is_equal_approx(site.deck_h(binnen.x, binnen.y), Pontons.LIJST[i]["dek"])
		_assert(goed, "%s ligt dwars op de wind, met rechte kanten en een dek" % Pontons.naam(i))
	env.wind_base_from = 1.0
	env.wind_from = 1.3
	site.havens.zet_klok(env)
	_assert(h.pontons.wind == 1.0, "een vlaag of shift draait de pontons niet")


## Hoe diep q in een van de vormen steekt.
func _in(vormen: Array, q: Vector2) -> float:
	var uit := -INF
	for v: Dictionary in vormen:
		uit = maxf(uit, float(v["r"]) - Geometry2D.get_closest_point_to_segment(q, v["a"], v["b"]).distance_to(q))
	return uit


func _lijn() -> void:
	print("-- ankerlijn")
	_assert(NeusLijn.paal({"x": 1.0, "z": 2.0, "lang": 3.0}).y > 0.0 and NeusLijn.paal({"x": 1.0, "z": 2.0, "lang": NeusLijn.ANKER}).y < 0.0, "een lange lijn gaat naar de bodem, een korte om een paal")
	_assert(not PontonOefening.bestaat("x") and not PontonOefening.bestaat(3) and PontonOefening.bestaat("anker"), "alleen oefeningen die er zijn")


func _vaar(o: Dictionary, n: int, wind: float, nr: int) -> void:
	env.reset_rng(11)
	env.wind_speed = 4.5
	env.wind_base_from = deg_to_rad(wind)
	env.wind_from = env.wind_base_from
	env.sim_time = 0.0
	env.amp_scale_cb = Callable(lake, "amp_scale")
	env.golf_map_cb = Callable(lake, "update_golfgroei")
	env.golf_at_cb = Callable(lake, "golf_at")
	env.shelter_cb = Callable(lake, "shelter_at")
	env.fetch_cb = Callable(lake, "fetch_at")
	lake.rebuild_fetch(env.wind_base_from)
	env.rebuild_waves()
	site.havens.zet_klok(env)
	var veld := Oefenveld.new(Pontons.plek(nr), env.wind_base_from, 100.0)
	var loop := LesLoop.new(PontonOefening.als_les(o, n, nr, PontonOefening.passend(o, veld, lake, phys.static_obstacles)), veld)
	var van := veld.naar_wereld(Vector2(30, -55))      # daar kwam je toevallig aanvaren
	phys.trek = []
	phys.reset_state(van.x, van.y, veld.kompas(-70.0))
	phys.u = 1.2
	inp.merge({"main_hoist": 1.0, "jib_hoist": 1.0, "sheet": 0.4, "jib_sheet": 0.4, "neuslijn": null, "wrik": 0.0, "wrikstand": false}, true)
	phys.main_hoist = 1.0
	phys.jib_hoist = 1.0
	var stoot := func(v: float, _s: String, _w: Vector2) -> void: loop.stoot(v)
	phys.impact.connect(stoot)
	loop.begin_hier(phys, env, inp)
	var robot := LesRobot.new()
	var t := 0.0
	var pogingen := 1
	while t < 420.0 and not loop.af and not loop.opdracht().mislukt:
		loop.hulp.voor(inp)
		loop.stand.lees(phys, env, veld, inp)
		var kr := robot.stuur(inp, loop.opdracht(), loop.stand, phys, DT)
		inp["player"] = kr
		inp["rudder"] = kr
		if loop.opdracht().soort == "anker" and inp["neuslijn"] == null and loop.stand.v < 0.3 and loop.stand.hoek < 25.0:
			var b := phys.get_boat_transform() * Sleep.BOEG
			inp["neuslijn"] = {"x": b.x, "z": b.z, "lang": NeusLijn.ANKER}
		loop.hulp.na(inp, kr, loop.stand, phys, DT, loop.tot_steiger(), loop.stil_mag() or loop.stand.anker)
		site.havens.zet_klok(env)
		phys.trek = NeusLijn.trek(phys, inp["neuslijn"]) if inp["neuslijn"] != null else []
		phys.step(inp, env, lake, DT)
		env.sim_time += DT
		t += DT
		loop.stap(phys, env, inp, DT)
	phys.impact.disconnect(stoot)
	var pt: Array = loop.opdrachten.map(func(x: LesOpdracht) -> String: return "%s %d%s" % [x.soort, x.punten, " (%s)" % x.tip if x.tip != "" else ""])
	_assert(loop.af, "%s bij %s, WSA %d, wind %d: %d s, opdracht %d van %d, %s" % [o["naam"], Pontons.naam(nr), n, wind, t, loop.nu, loop.opdrachten.size(), pt])
	if not loop.af:
		var s := loop.stand
		print("      p %s rel %d v %.2f groot %.1f fok %.1f anker %s" % [s.p, s.rel, s.v, s.groot_op, s.fok_op, s.anker])
