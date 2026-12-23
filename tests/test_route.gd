extends SceneTree
## De vaarroute naar de Coolhaven: overal water, deuren die op tijd opengaan, lage bruggen die een staande mast tegenhouden
## en huizen die alleen in de buurt geladen zijn.

var fouten := 0
var lake := LakeData.new()
var env := EnvState.new()
var havens: Havens
var phys: BoatPhysics

func _ok(goed: bool, tekst: String) -> void:
	print("[PASS] " if goed else "[FAIL] ", tekst)
	fouten += 0 if goed else 1


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	lake.load_from_file()
	_ok(Vaarroute.klaar() and lake.route != null, "route geladen (%d ms)" % (Time.get_ticks_msec() - t0))
	env.wind_speed = 4.0
	env.shelter_cb = Callable(lake, "shelter_at")
	env.golf_map_cb = Callable(lake, "update_golfgroei")
	env.golf_at_cb = Callable(lake, "golf_at")
	env.rebuild_waves()
	t0 = Time.get_ticks_msec()
	lake.rebuild_fetch(1.0)
	print("  luwte in %d ms" % (Time.get_ticks_msec() - t0))
	havens = MaasgroepSite.new(lake).havens
	_lijn()
	_golven()
	_deuren()
	_avontuur()
	_mast()
	_schutten()
	await _lader()
	print("DONE fouten=", fouten)
	quit(1 if fouten else 0)


func _punten(stap: float) -> PackedVector2Array:
	var uit := PackedVector2Array()
	var l: Array = Vaarroute.route["lijn"]
	for i in l.size() - 1:
		var a := Vaarroute._v(l[i])
		var b := Vaarroute._v(l[i + 1])
		for k in maxi(1, int(a.distance_to(b) / stap)):
			uit.append(a.lerp(b, k * stap / a.distance_to(b)))
	return uit


## Zoekt vanaf de plas een weg van 3 m breed naar het eind van de route, om steigers en pijlers heen.
func _lijn() -> void:
	var p := _punten(5.0)
	var droog := 0
	for q in p:
		if lake.land_sdf(q.x, q.y) >= 0.0:
			droog += 1
			print("  droog: ", q, " ", lake.land_sdf(q.x, q.y))
	_ok(p.size() > 1700 and droog == 0, "de hele route is water (%d punten, %d droog)" % [p.size(), droog])
	var eind := Vector2i((p[-1] / 1.0).round())
	var stapel: Array[Vector2i] = [Vector2i(p[0].round())]
	var gezien := {stapel[0]: true}
	var ver := 0
	# volg de route: alleen zoeken binnen 60 m ervan
	var buurt := {}
	for q in p:
		for j in range(-4, 5):
			for i in range(-4, 5):
				buurt[Vector2i((q / 15.0).floor()) + Vector2i(i, j)] = true
	while ver < stapel.size():
		var c := stapel[ver]
		ver += 1
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if gezien.has(n) or not buurt.has(Vector2i((Vector2(n) / 15.0).floor())):
				continue
			gezien[n] = true
			if lake.land_sdf(n.x, n.y) > -2.2:
				continue
			var vrij := true
			for o: Dictionary in havens._botsing.get(Havens._vak(n.x, n.y), []):
				if Geometry2D.get_closest_point_to_segment(Vector2(n), o["a"], o["b"]).distance_to(Vector2(n)) < float(o["r"]) + 1.2:
					vrij = false
					break
			if vrij:
				stapel.append(n)
	_ok(stapel.has(eind), "vrije doorvaart voor een vlet van de plas tot de Coolhaven")
	if not stapel.has(eind):
		var verst := 0
		for i in p.size():
			for c: Vector2i in [Vector2i(p[i].round())]:
				if gezien.has(c):
					verst = i
		print("  verst bij ", p[verst], " op ", verst * 5, " m")


func _golven() -> void:
	var hoogst := 0.0
	var luw := 0.0
	for q in _punten(50.0):
		if q.x < -1200.0:
			hoogst = maxf(hoogst, lake.golf_at(q.x, q.y).x)
			luw = maxf(luw, lake.shelter_at(q.x, q.y))
	_ok(hoogst > 0.005 and hoogst < 0.25, "kleine golven op de vaart (hoogste Hs %.2f m)" % hoogst)
	_ok(luw <= 1.0 and luw > 0.4, "luwte langs de route")


func _deuren() -> void:
	var r := lake.route
	for s: Dictionary in Vaarroute.sluizen:
		var nr: int = s["nr"]
		var m: Vector2 = (s["a"] + s["b"]) * 0.5
		r.schutten[nr] = [1, -1000.0]
		_ok(r.deur_open(nr, 1, 0.0) == 1.0 and r.deur_open(nr, 0, 0.0) == 0.0, "%s: één kant open" % s["naam"])
		var hier: Vector2 = (s["b"] as Vector2) + (s["b"] - s["a"]).normalized() * 8.0
		_ok(r.schut(hier, 0.0, [s["b"]]) != "", "%s: niet dicht met een boot tussen de deuren" % s["naam"])
		_ok(r.schut(m + Vector2(300, 0), 0.0, []) != "", "%s: knop werkt niet van ver" % s["naam"])
		_ok(r.schut(hier, 0.0, [m]) == "" and r.schut(hier, 5.0, []) != "", "%s: knop start het schutten, één keer" % s["naam"])
		var goed := true
		var vorig := r.peil(m.x, m.y, 0.0)
		var ruk := 0.0
		for k in int(Vaarroute.SCHUT * 10.0) + 10:
			var t := k * 0.1
			var open := [r.deur_open(nr, 0, t), r.deur_open(nr, 1, t)]
			var p := r.peil(m.x, m.y, t)
			for kant in 2:      # open deuren alleen bij gelijk water
				goed = goed and (open[kant] == 0.0 or absf(p - Vaarroute.PEIL[Vaarroute.water_aan(nr, kant)]) < 0.001)
			ruk = maxf(ruk, absf(p - vorig) / 0.1)
			vorig = p
		_ok(goed and r.deur_open(nr, 0, 100.0) == 1.0, "%s: deuren alleen open bij gelijk water" % s["naam"])
		_ok(ruk < 0.12, "%s: het water stijgt rustig (hoogste %.3f m/s)" % [s["naam"], ruk])
	# elk water hoort bij het goede peil
	var fout := 0
	for q in _punten(5.0):
		var g := Vaarroute.gebied(q.x, q.y)
		var moet := Vaarroute.PLAS if q.x > -812.0 else (Vaarroute.BOEZEM if q.x < -841.0 and q.x > -3490.0 else (Vaarroute.SCHIE if q.x < -3575.0 else -1))
		fout += 1 if moet >= 0 and g != moet else 0
	_ok(fout == 0, "waterstand klopt langs de hele route (%d fout)" % fout)
	fout = 0
	for k in Vaarroute.cellen.size() / 4:
		var q := Vector2(Vaarroute.cellen[k * 4 + 2], Vaarroute.cellen[k * 4 + 3])
		var g := Vaarroute.gebied(q.x, q.y)
		fout += 1 if g == Vaarroute.PLAS or (g == Vaarroute.SCHIE) != (q.x < -3530.0) and absf(q.x + 3530.0) > 60.0 else 0
	_ok(fout == 0, "waterstand klopt op de zijwateren (%d fout)" % fout)


## De Avontuur (25 x 4,6 m) kan van de plas tot vlak voor de sluis komen; in de kolk past hij niet.
func _avontuur() -> void:
	var vrij := func(q: Vector2, straal: float) -> bool:
		if lake.land_sdf(q.x, q.y) > -0.6 - straal:
			return false
		for o: Dictionary in havens._botsing.get(Havens._vak(q.x, q.y), []):
			if Geometry2D.get_closest_point_to_segment(q, o["a"], o["b"]).distance_to(q) < float(o["r"]) + straal:
				return false
		return true
	var begin := Vector2i(-350, 200)
	var stapel: Array[Vector2i] = [begin]
	var gezien := {begin: true}
	var verst := Vector2(begin)
	var i := 0
	while i < stapel.size():
		var c := stapel[i]
		i += 1
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if gezien.has(n) or n.x > -300 or n.x < -845 or n.y < 80 or n.y > 420:
				continue
			gezien[n] = true
			if vrij.call(Vector2(n), WachtschipPhysics.BEAM * 0.5 + 0.3):
				stapel.append(n)
				if n.x < verst.x:
					verst = Vector2(n)
	_ok(verst.x < -778.0, "de Avontuur kan komen tot %.0f m van de brug voor de sluis (%s)" % [verst.distance_to(Vector2(-798, 139)), verst])
	_ok(float(Vaarroute.sluizen[0]["half"]) * 2.0 < WachtschipPhysics.BEAM, "de kolk is met 4 m te smal voor de Avontuur (%.1f m)" % WachtschipPhysics.BEAM)


func _maak(p: Vector2, r: Vector2) -> void:
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	phys = BoatPhysics.new()
	phys.load_config()
	phys.init_geometry(model)
	phys.havens = havens
	phys.reset_state(p.x, p.y, atan2(r.x, -r.y))


func _vaar(s: float, inv: Dictionary, stop := Callable()) -> void:
	for i in int(s * 60.0):
		havens.klok = env.sim_time
		phys.step(inv, env, lake, 1.0 / 60.0)
		env.sim_time += 1.0 / 60.0
		if stop.is_valid() and stop.call():
			return


const KAAL := {"main_hoist": 0.0, "jib_hoist": 0.0, "sheet": 1.0, "jib_sheet": 1.0, "wrik": 1.0, "wrikstand": true, "board": 0.0, "crew_count": 2}

func _mast() -> void:
	env.wind_speed = 0.5
	var b: Dictionary = {}
	for x: Dictionary in Vaarroute.bruggen:      # een brug recht over de route
		for q in _punten(4.0):
			if q.x < -1300.0 and Geometry2D.is_point_in_polygon(q, x["vlak"]):
				b = x
				break
		if not b.is_empty():
			break
	var p := _punten(1.0)
	var k := 0
	while not Geometry2D.is_point_in_polygon(p[k], b["vlak"]):
		k += 1
	var r := (p[k + 4] - p[k - 14]).normalized()
	var over := func() -> float: return (Vector2(phys.pos.x, phys.pos.z) - p[k]).dot(r)
	for staand: bool in [true, false]:
		_maak(p[k - 9], r)
		if not staand:
			phys.main_hoist = 0.0
			phys.jib_hoist = 0.0
		var inv := KAAL.duplicate()
		if staand:
			inv["main_hoist"] = 1.0
			inv["jib_hoist"] = 1.0
		phys.u = 1.5
		_vaar(25.0, inv, func() -> bool:
			phys.u = maxf(phys.u, 0.8) if not staand else phys.u
			return over.call() > 12.0)
		if staand:
			_ok(over.call() < 0.5, "staande mast loopt vast tegen de brug van %.1f m (%.1f m verder)" % [b["onder"], over.call()])
		else:
			_ok(over.call() > 5.0, "zonder zeil en mast gaat de vlet eronderdoor (%.1f m verder)" % over.call())


## Wrikkend door allebei de sluizen, beide kanten op: de kolk in, vastleggen, op de knop drukken, meestijgen en eruit.
func _schutten() -> void:
	env.wind_speed = 0.5
	var r := lake.route
	for s: Dictionary in Vaarroute.sluizen:
		var nr: int = s["nr"]
		for van in 2:
			var a: Vector2 = s["a"] if van == 0 else s["b"]
			var b: Vector2 = s["b"] if van == 0 else s["a"]
			var as_ := (b - a).normalized()
			r.schutten[nr] = [van, -1000.0]
			_maak(a - as_ * 7.5, as_)
			var laag := lake.peil(phys.pos.x, phys.pos.z, env.sim_time)
			phys.pos.y += laag
			phys.main_hoist = 0.0
			phys.jib_hoist = 0.0
			var inv := KAAL.duplicate()
			var t0 := env.sim_time
			var gedrukt := false
			var door := false
			var scheef := 0.0
			var diep := 0.0
			for i in 60 * 300:
				var f := phys.get_forward_xz()
				var ik := Vector2(phys.pos.x, phys.pos.z)
				var dwars := (ik - a).dot(as_.orthogonal())
				var langs := (ik - a).dot(as_)
				scheef = maxf(scheef, absf(dwars))
				var midden := langs > float(s["lang"]) * 0.5
				if midden and not gedrukt:
					gedrukt = true
					_ok(r.schut(ik, env.sim_time, [ik]) == "", "%s: knop vanuit de kolk" % s["naam"])
				var wacht := gedrukt and r.bezig(nr, env.sim_time) > 0.0
				inv["wrik"] = 0.0 if wacht else 1.0
				inv["rudder"] = 0.0 if wacht else clampf(1.6 * Vector2(f.x, f.z).angle_to(as_) - 0.35 * dwars, -1.0, 1.0)
				if wacht:      # aan de touwen
					phys.u *= 0.95
					phys.v *= 0.95
				_vaar(1.0 / 60.0, inv)
				diep = maxf(diep, absf(phys.pos.y - lake.peil(phys.pos.x, phys.pos.z, env.sim_time)))
				if (Vector2(phys.pos.x, phys.pos.z) - b).dot(as_) > 6.0:
					door = true
					break
			var om := lake.peil(phys.pos.x, phys.pos.z, env.sim_time) - laag
			var moet: float = Vaarroute.PEIL[Vaarroute.water_aan(nr, 1 - van)] - Vaarroute.PEIL[Vaarroute.water_aan(nr, van)]
			_ok(door and scheef < float(s["half"]), "%s %s: geschut in %d s (%.1f m uit het midden)" % [s["naam"], "terug" if van == 0 else "heen", int(env.sim_time - t0), scheef])
			_ok(absf(om - moet) < 0.01 and diep < 0.35, "  %+.2f m, de boot blijft op het water liggen (hooguit %.2f m ernaast)" % [om, diep])
	# de RIB en de Thor drijven ook op de Boezem
	var rib := RibPhysics.new()
	rib.reset_state(-900.0, 105.0, 0.0, 0.05)
	rib.pos.y += Vaarroute.PEIL[1]
	var thor := ThorPhysics.new()
	thor.reset_state(-915.0, 105.0, 0.0)
	for i in 600:
		rib.step(env, lake, 1.0 / 60.0)
		thor.step(env, lake, 1.0 / 60.0)
		env.sim_time += 1.0 / 60.0
	_ok(absf(rib.pos.y - Vaarroute.PEIL[1]) < 0.4, "RIB drijft op de Boezem (y %.2f)" % rib.pos.y)
	_ok(absf(thor.get_transform().origin.y - Vaarroute.PEIL[1]) < 0.4, "Thor drijft op de Boezem (y %.2f)" % thor.get_transform().origin.y)


func _lader() -> void:
	var o := Omgeving.new()
	root.add_child(o)
	o.bouw_grond(lake, MaasgroepSite.new(lake))
	await o.bouw_gebouwen()
	var bos := Bos.new()
	var l := RouteLader.new()
	l.setup(o, bos)
	root.add_child(l)
	l.laad_nu(Vector2(-400, 0))
	_ok(l.geladen.is_empty(), "op de plas is er geen enkel vak van de route geladen")
	var meest := 0
	var langst := 0
	var p := _punten(200.0)
	for q in p:
		var t := Time.get_ticks_msec()
		l.laad_nu(q)
		langst = maxi(langst, Time.get_ticks_msec() - t)
		meest = maxi(meest, l.geladen.size())
	_ok(meest > 10 and meest < 50, "hooguit %d van de %d vakken tegelijk geladen (langste stap %d ms)" % [meest, Vaarroute.route["vakken"].size(), langst])
	var eind := p[-1]
	_ok(not is_nan(Vaarroute.hoogte(eind.x, eind.y)) and is_nan(Vaarroute.hoogte(-1500.0, -700.0)), "hoogte van het land bij de Coolhaven bekend, bij het begin weer weg")
	l.laad_nu(Vector2.ZERO)
	_ok(l.geladen.is_empty() and Vaarroute.hoogtes.is_empty(), "terug op de plas is alles weer weg")
