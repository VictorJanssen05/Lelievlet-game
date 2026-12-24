extends SceneTree
## Kaart Harderhaven / Veluwemeer: ligplaatsen, water, bruggen en aquaduct, en proefvaren met de echte BoatPhysics.
## Snel alleen de kaart nakijken: -- --vlug

const DT := 1.0 / 60.0
const BRUG_AS := Vector2(-0.77, 0.638)                  # van de zeilschool af, naar het zuidwesten
const OPENINGEN := [Vector2(-625.5, 189.9), Vector2(-605.0, 208.0)]
const AQ_IN := Vector2(-84.0, 503.0)
const AQ_UIT := Vector2(-160.0, 588.0)
const MOND := Vector2(-343.0, -248.0)                   # haveningang, midden tussen de rode en de groene lichtopstand
const MOND_UIT := Vector2(0.886, 0.463)

var fouten := 0
var lake := LakeData.new()
var site: MaasgroepSite
var env := EnvState.new()
var phys := BoatPhysics.new()
var obs: Array = []


func _ok(goed: bool, tekst: String) -> void:
	print("[PASS] " if goed else "[FAIL] ", tekst)
	fouten += 0 if goed else 1


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	_ok(lake.load_from_file(Kaart.bestand(Kaart.HARDERHAVEN)) and lake.kaart == Kaart.HARDERHAVEN, "kaart geladen (%d ms)" % (Time.get_ticks_msec() - t0))
	site = Kaart.site(lake)
	_ok(site is HarderhavenSite, "eigen haven")
	_plekken()
	_bootjes()
	_grens()
	_doorvaart()
	if "--log" in OS.get_cmdline_user_args():
		_kruis_aquaduct()
	elif not "--vlug" in OS.get_cmdline_user_args():
		_varen()
	print("DONE fouten=", fouten)
	quit(1 if fouten else 0)


func _diep(p: Vector2) -> float:
	return -lake.bodem_op(p.x, p.y, lake.land_sdf(p.x, p.y))


# ------------------------------------------------------------------ de vletten van de zeilschool
func _bootjes() -> void:
	var md := ModelData.new()
	md.load_from_file("res://data/lelievlet.json")
	var b := BoatBuilder.new(md, Vector3.UP)
	Vloot.passen = {}
	var kleuren := {}
	for i in range(9):
		kleuren[Vloot.naam(i)] = Vloot.opties(i)
	_ok(kleuren.size() == 9 and kleuren.keys().all(func(n: String) -> bool: return n.begins_with("Bootje ")), "de vletten heten naar hun kleur: %s" % ", ".join(kleuren.keys()))
	var nummers := {}
	for o: Dictionary in kleuren.values():
		nummers[o["nummer"]] = true
	_ok(nummers.size() == 9 and not nummers.has("") and kleuren["Bootje Blauw"]["nummer"] == "1460", "elk Bootje heeft zijn eigen zeilnummer: %s" % ", ".join(nummers.keys()))
	_ok(kleuren.values().all(func(o: Dictionary) -> bool: return Color.html(o["bak_kleur"]) == o["romp_kleur"]), "beslag in de kleur van de boot")
	_ok(range(9).all(func(i: int) -> bool: return Vloot.zonder_schade(i)), "de Bootjes krijgen geen schade")
	var i1 := 0
	var i2 := 5
	var opts := {"crew": false}
	opts.merge(Vloot.opties(i1))
	var boot := b.build_lelievlet(opts)
	b.restyle(boot, Vloot.opties(i2))
	var g: Node3D = boot["group"]
	var goed := true
	for n: String in ["vhull", "vrudder"]:
		var mi := g.get_node_or_null(n) as MeshInstance3D
		if mi == null:
			mi = g.find_child(n, true, false)
		var lak := false
		for s in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(s) as ShaderMaterial
			if m != null and m.shader.resource_path.ends_with("casco.gdshader"):
				lak = (m.get_shader_parameter("u_kleur") as Color).is_equal_approx(Vloot.opties(i2)["romp_kleur"])
		goed = goed and lak
	_ok(goed, "overstappen: romp en roer krijgen de kleur van de andere boot")
	g.free()
	var donker := func(kleur: String) -> int:      # donkere puntjes in een zeil zonder lelie en nummer
		var hoeken := [Vector2(0, 0), Vector2(-2.6, 0), Vector2(-2.0, 4.4), Vector2(0, 2.6)]
		var beeld: Image = SailArt.grootzeil(hoeken, {"x0": -2.7, "y0": -0.1, "s": 4.6}, Color.html(kleur), false, false, "")[0].get_image()
		var n := 0
		for x in range(0, SailArt.S, 4):
			for y in range(0, SailArt.S, 4):
				n += int(beeld.get_pixel(x, y).get_luminance() < 0.15)
		return n
	var wit: int = donker.call(Vloot.ZEILSCHOOL_ZEIL)
	var rood: int = donker.call("#7d1f24")
	_ok(wit < 40 and rood > 300, "latten en naden van de Bootjes zijn wit, bij Maasgroep 18 zwart (%d en %d donkere puntjes)" % [wit, rood])
	var bald: Dictionary = site.berths.filter(func(q: Dictionary) -> bool: return q["kind"] == "baldur")[0]
	var rib := site.to_local((site.rib_launch()["p"] as Vector2).x, (site.rib_launch()["p"] as Vector2).y)
	var vletten: Array = site.berths.filter(func(q: Dictionary) -> bool: return q["kind"] == "vlet")
	_ok(vletten.size() == 9 and vletten.all(func(q: Dictionary) -> bool: return float(q["d"]) > rib.y + 2.0) and rib.y > float(bald["d"]) + 2.0,
		"vanaf de kant: eerst de Baldur, dan de RIB, dan negen vletten")


# ------------------------------------------------------------------ de kaart
func _plekken() -> void:
	obs = site.obstacles()
	var los := true
	var diep := 99.0
	for b: Dictionary in site.berths:
		var w := site.to_world(float(b["a"]), float(b["d"]))
		diep = minf(diep, _diep(w))
		for l: Dictionary in obs + site.havens.bij(w.x, w.y):
			if l.get("boot", false):
				var q := Geometry2D.get_closest_point_to_segment(w, l["a"], l["b"])
				if q.distance_to(w) > 0.01 and q.distance_to(w) < float(l["r"]) + 0.6:      # 0: dat is hij zelf
					los = false
					print("  te dicht op ", l, " box ", b)
	_ok(site.berths.size() == 15, "%d ligplaatsen" % site.berths.size())
	_ok(diep > 0.6, "elke ligplaats heeft water (ondiepste %.2f m)" % diep)
	_ok(los, "geen ligplaats zit in een ander schip")
	var s := site.to_world(site.player_spawn.x, site.player_spawn.y)
	_ok(not is_nan(site.deck_h(s.x, s.y)), "je begint op de steiger van de zeilschool")
	var st := lake.start_point
	_ok(lake.land_sdf(st["x"], st["z"]) < -15.0, "startplek op open water (%.0f m uit de wal)" % -lake.land_sdf(st["x"], st["z"]))


func _grens() -> void:
	_ok(Vaargebied.nodig(lake) and Vaargebied.buiten(lake, MOND) == 0.0, "de haven ligt binnen het oefengebied")
	var goed := true
	for h in 24:
		var p := Vector2.from_angle(TAU * h / 24.0) * 1100.0
		if Vaargebied.buiten(lake, p) <= 0.0:
			goed = false
		var t := Vaargebied.terug(lake, p)
		var q: Vector2 = t["p"]
		if lake.land_sdf(q.x, q.y) > -10.0 or Vaargebied.buiten(lake, q) > 0.0:
			goed = false
			print("  slechte plek terug vanaf ", p, ": ", q)
	_ok(goed, "wie het gebied uit vaart, komt terug op water binnen de grens")
	var plas := LakeData.new()
	plas.load_from_file()
	_ok(not Vaargebied.nodig(plas) and not plas.heeft_diepte() and plas.kaart == Kaart.PLAS, "de Kralingse Plas heeft geen grens en geen dieptekaart nodig")


## Vrije breedte dwars op een lijn: hoe ver kun je naar links en rechts voor je iets raakt.
func _vrij(p: Vector2, dwars: Vector2) -> float:
	var som := 0.0
	for s: float in [-1.0, 1.0]:
		var d := 0.0
		while d < 40.0:
			var q := p + dwars * s * d
			var raak := lake.land_sdf(q.x, q.y) > 0.0
			for o: Dictionary in obs + site.havens.bij(q.x, q.y):
				raak = raak or Geometry2D.get_closest_point_to_segment(q, o["a"], o["b"]).distance_to(q) < float(o["r"])
			if raak:
				break
			d += 0.1
		som += d
	return som


func _doorvaart() -> void:
	var dwars := BRUG_AS.orthogonal()
	for i in OPENINGEN.size():
		var smal := 99.0
		var ondiep := 99.0
		for k in range(-24, 25):
			var p: Vector2 = OPENINGEN[i] + BRUG_AS * k
			smal = minf(smal, _vrij(p, dwars))
			ondiep = minf(ondiep, _diep(p))
		_ok(smal > 17.5 and smal < 23.0, "Harderbrug, opening %d: %.1f m vrij (Rijkswaterstaat: 20,0 m)" % [i + 1, smal])
		_ok(ondiep > 1.3, "Harderbrug, opening %d: %.1f m water" % [i + 1, ondiep])
	var mast := 0.0
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	mast = 5.3
	_ok(Harderbrug.DOORVAART > mast + 1.0, "de mast van de vlet (%.1f m) past onder de Harderbrug (%.2f m)" % [mast, Harderbrug.DOORVAART])
	var langs := (AQ_UIT - AQ_IN).normalized()
	var smal := 99.0
	var ondiep := 99.0
	for k in 90:
		var p := AQ_IN.lerp(AQ_UIT, 0.15 + 0.7 * k / 89.0)
		smal = minf(smal, _vrij(p, langs.orthogonal()))
		ondiep = minf(ondiep, _diep(p))
	_ok(smal > 17.0 and smal < 22.0, "aquaduct: %.1f m vrij (bekend: 19 m)" % smal)
	_ok(ondiep > 2.0, "aquaduct: %.1f m water (bekend: 3 m)" % ondiep)


# ------------------------------------------------------------------ varen
func _wind(kracht: float, van_graden: float) -> void:
	env.wind_speed = kracht
	env.wind_base_from = deg_to_rad(van_graden)
	env.wind_from = env.wind_base_from
	env.gust_enabled = false
	env.shelter_cb = Callable(lake, "shelter_at")
	env.golf_at_cb = Callable(lake, "golf_at")
	env.golf_map_cb = Callable(lake, "update_golfgroei")
	env.rebuild_waves()
	lake.rebuild_fetch(env.wind_base_from)


static func _kompas(d: Vector2) -> float:
	return fposmod(rad_to_deg(atan2(d.x, -d.y)), 360.0)


## Vaart met de stuurautomaat langs poortjes [midden, richting]. -> {"t", "tik" = zwaarste klap, "goed"}
func _tocht(van: Vector2, koers: float, poorten: Array, tijd: float) -> Dictionary:
	phys.static_obstacles = obs
	phys.havens = site.havens
	phys.reset_state(van.x, van.y, deg_to_rad(koers))
	var ap := CourseAutopilot.new()
	var klap := [0.0]
	var hoor := func(v: float, _s: String, _w: Vector2) -> void: klap[0] = maxf(klap[0], v)
	phys.impact.connect(hoor)
	var n := 0
	var t := 0.0
	while t < tijd and n < poorten.size():
		env.sim_time += DT
		t += DT
		var p := Vector2(phys.pos.x, phys.pos.z)
		var c: Vector2 = poorten[n][0]
		var d: Vector2 = (poorten[n][1] as Vector2).normalized()
		if (p - c).dot(d) > 0.0 and p.distance_to(c) < 14.0:
			n += 1
			continue
		phys.step(ap.controls({"type": "gate", "center": c, "dir": d, "width": 10.0, "lineup": 18.0}, p, phys, env, DT), env, lake, DT)
	phys.impact.disconnect(hoor)
	return {"t": t, "klap": klap[0], "goed": n == poorten.size(), "n": n, "p": Vector2(phys.pos.x, phys.pos.z), "wendingen": ap.tacks}


func _meld(naam: String, u: Dictionary) -> void:
	_ok(u["goed"] and u["klap"] < 0.8, "%s in %.0f s, %d wendingen, zwaarste klap %.2f m/s (poort %d, bij %s)" % [naam, u["t"], u["wendingen"], u["klap"], u["n"], u["p"].round()])


func _varen() -> void:
	# de haven uit met halve wind
	_wind(4.5, 300.0)
	var box := site.to_world(-14.0, 40.0)
	_meld("van de steiger de haven uit", _tocht(box, 150.0, [[Vector2(-330.0, -330.0), Vector2(0.1, 1.0)], [MOND, MOND_UIT], [Vector2(-290.0, -215.0), Vector2(1.0, 0.6)]], 400.0))
	# opkruisen in de haven: van de ingang terug naar de steigers, tegen de wind in
	_wind(4.5, 330.0)
	_meld("opkruisen in de haven", _tocht(Vector2(-350.0, -250.0), 280.0, [[Vector2(-345.0, -360.0), Vector2(0.0, -1.0)]], 600.0))
	# onder de Harderbrug door, twee kanten op
	for i in 2:
		var o: Vector2 = OPENINGEN[i]
		var d := BRUG_AS * (1.0 if i == 0 else -1.0)
		_wind(4.5, _kompas(d) + 100.0)
		_meld("onder de Harderbrug door, opening %d" % (i + 1), _tocht(o - d * 90.0, _kompas(d), [[o - d * 25.0, d], [o, d], [o + d * 40.0, d]], 300.0))
	# door het aquaduct met halve wind
	var a := (AQ_UIT - AQ_IN).normalized()
	_wind(4.5, _kompas(a) + 95.0)
	_meld("door het aquaduct", _tocht(AQ_IN - a * 60.0, _kompas(a), [[AQ_IN, a], [AQ_IN.lerp(AQ_UIT, 0.5), a], [AQ_UIT, a], [AQ_UIT + a * 40.0, a]], 400.0))
	_kruis_aquaduct()
	_botsing()
	_grond()


## Kort op kort overstag tussen de wanden, recht tegen de wind in.
func _kruis_aquaduct() -> void:
	var a := (AQ_UIT - AQ_IN).normalized()
	_wind(7.0, _kompas(a))      # tussen de bomen op het eiland blijft daar minder dan de helft van over
	phys.reset_state(AQ_IN.x + a.x * 4.0, AQ_IN.y + a.y * 4.0, deg_to_rad(_kompas(a) + 55.0))
	phys.u = 1.4
	var kant := 1.0
	var sinds := 0.0
	var wendingen := 0
	var klap := [0.0]
	var hoor := func(v: float, _s: String, _w: Vector2) -> void: klap[0] = maxf(klap[0], v)
	phys.impact.connect(hoor)
	var ver := 0.0
	var t := 0.0
	while t < 420.0 and ver < 85.0:
		env.sim_time += DT
		t += DT
		sinds += DT
		var p := Vector2(phys.pos.x, phys.pos.z)
		ver = (p - AQ_IN).dot(a)
		var rel := wrapf(phys.get_compass_heading() - env.wind_from, -PI, PI)
		# ruimte tot de wand: hoe ver uit het midden van de vaargoot zit de boeg straks
		var f := phys.get_forward_xz()
		var voor := p + Vector2(f.x, f.z) * (2.5 + 1.4 * phys.u)
		var bots: bool = (voor - AQ_IN).dot(Vector2(-a.y, a.x)) * kant > 6.5
		if bots and signf(rel) == kant and sinds > 3.0 and phys.u > 0.5:
			kant = -kant
			sinds = 0.0
			wendingen += 1
		var draait := rel * kant < deg_to_rad(38.0)
		var fout := wrapf(kant * deg_to_rad(50.0) - rel, -PI, PI)
		var roer := signf(fout) if draait else clampf(fout * 2.2 + phys.r * 1.4, -1.0, 1.0)
		if phys.u < 0.0:
			roer = -roer
		# door de wind met het grootzeil aan, daarna vieren tot de boot weer vaart loopt
		var bak := draait and rel * kant > -0.05 and rel * kant < deg_to_rad(25.0)
		var schoot := 0.14 if rel * kant < deg_to_rad(5.0) else (0.4 if phys.u < 0.6 else 0.2)
		if "--log" in OS.get_cmdline_user_args() and int(t * 60) % 300 == 0:
			print("  t %.0f (%.0f %.0f) ver %.1f rel %.0f u %.2f v %.2f sdf %.1f wind %.1f" % [t, p.x, p.y, ver, rad_to_deg(rel), phys.u, phys.v, lake.land_sdf(p.x, p.y), env.wind_speed * lake.shelter_at(p.x, p.y)])
		phys.step({"rudder": phys.pilot_helm(roer), "sheet": schoot, "jib_sheet": 0.16, "jib_mode": "bak" if bak else "normal", "board": 1.0,
			"piekeval": 0.55, "outhaul": 0.5, "jib_lead": 0.45, "crew_count": 2, "auto_hike": true}, env, lake, DT)
	phys.impact.disconnect(hoor)
	_ok(ver >= 85.0, "opkruisen door het aquaduct: %.0f m in %.0f s met %d wendingen, zwaarste klap %.2f m/s" % [ver, t, wendingen, klap[0]])


func _botsing() -> void:
	# recht op een pijler af: je wordt tegengehouden
	_wind(4.5, _kompas(BRUG_AS) + 100.0)
	var pijler: Vector2 = (Harderbrug.VOETEN[1][0] + Harderbrug.VOETEN[1][1]) * 0.5
	var dwars := BRUG_AS.orthogonal()
	phys.reset_state(pijler.x + dwars.x * 9.0, pijler.y + dwars.y * 9.0, deg_to_rad(_kompas(-dwars)))
	phys.u = 2.0
	var dichtst := 99.0
	for i in 60 * 12:
		env.sim_time += DT
		phys.step({"rudder": 0.0, "sheet": 1.0, "jib_sheet": 1.0, "board": 1.0, "main_hoist": 0.0, "jib_hoist": 0.0, "crew_count": 2}, env, lake, DT)
		var p := Vector2(phys.pos.x, phys.pos.z)
		dichtst = minf(dichtst, (p - pijler).dot(dwars))
	_ok(dichtst > 2.0 and dichtst < 6.0, "tegen een pijler: de boot stopt (midden tot %.1f m van de pijler)" % dichtst)


## Naar de ondiepte achter de rietdam: met het zwaard neer loop je vast, met het zwaard op kom je verder.
func _grond() -> void:
	var ver := []
	for zwaard: float in [1.0, 0.0]:
		_wind(5.0, 0.0)
		var p := Vector2(9e9, 9e9)
		# zoek een oever met een flauwe helling binnen het gebied
		for k in 400:
			var q := Vector2(-450.0 + (k % 20) * 8.0, 330.0 + (k / 20) * 12.0)
			if lake.land_sdf(q.x, q.y) < -14.0 and lake.land_sdf(q.x, q.y) > -20.0 and _diep(q) > 0.75:
				p = q
				break
		var g := lake.land_grad(p.x, p.y).normalized()
		_wind(5.0, _kompas(g) + 180.0 + 60.0)
		phys.reset_state(p.x, p.y, deg_to_rad(_kompas(g)))
		var grond := 0.0
		for i in 60 * 40:
			env.sim_time += DT
			phys.step({"rudder": 0.0, "sheet": 0.8, "jib_sheet": 0.8, "board": zwaard, "crew_count": 2, "auto_hike": true}, env, lake, DT)
			grond = maxf(grond, phys.grond_zwaard)
		ver.append([-lake.land_sdf(phys.pos.x, phys.pos.z), grond, phys.u])
	_ok(ver[0][1] > 0.1 and ver[1][1] < 0.05, "ondiep water: zwaard neer raakt de bodem (%.2f m), zwaard op niet (%.2f m)" % [ver[0][1], ver[1][1]])
