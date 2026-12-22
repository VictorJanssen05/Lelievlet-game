class_name HellingHulp
extends RefCounted
## Scouts aan wal (ShoreScouts) die komen helpen trekken als je roept: ze lopen om gebouwen en water heen naar het touw,
## trekken mee en gaan na afloop terug naar waar ze mee bezig waren. Plekken zijn (a, d) in terrein-assen.

const HOORT := 30.0           # m: zo ver kun je roepen
const LOOP_V := 2.6           # m/s, een drafje
const TERUG_V := 1.3
const GEBIED := Rect2i(-2, -50, 32, 90)     # a, d, breedte, lengte van het looprooster (vakjes van 1 m)
const ANTWOORD := ["Ik kom!", "Ja, wacht!", "Ik help mee!", "Onderweg!", "Tuurlijk!"]

var site: MaasgroepSite
var scouts: ShoreScouts
var helpers: Array = []       # [{sc, oud, fase: "heen" | "touw" | "terug", p, pad, i, bij, bel, bel_t, wacht}]
var _rooster: AStarGrid2D


func _init(s: MaasgroepSite, sch: ShoreScouts) -> void:
	site = s
	scouts = sch


## Hoeveel scouts hangen er nu aan het touw?
func aan_touw() -> int:
	return helpers.filter(func(h): return h["fase"] == "touw").size()


## Hoeveel zijn er onderweg naar het touw?
func onderweg() -> int:
	return helpers.filter(func(h): return h["fase"] == "heen").size()


## Roep vanaf `van`: iedereen van Maasgroep 18 die het hoort komt naar het touw. plek(i) = plaats i aan het touw.
func roep(van: Vector2, plek: Callable, hooguit := 99) -> int:
	_bouw_rooster()
	var nieuw := []
	for sc: Dictionary in scouts.scouts:
		var bezig := helpers.filter(func(h): return h["sc"] == sc)
		if not bezig.is_empty():
			if bezig[0]["fase"] == "terug" and van.distance_to(bezig[0]["p"]) < HOORT:
				bezig[0]["fase"] = "heen"
				nieuw.append(bezig[0])
			continue
		var n: Node3D = sc["node"]
		var p := Vector2(n.position.z, n.position.x)
		if p.x < MaasgroepSite.B_SM or van.distance_to(p) > HOORT:      # achter het hek: Stella Maris
			continue
		var h := {"sc": sc, "oud": sc["mode"], "fase": "heen", "p": p, "start": p, "pad": [], "i": 0, "ph": randf() * TAU,
			"bel": _maak_bel(n), "bel_t": 0.0, "wacht": randf_range(0.3, 1.1)}
		sc["mode"] = "hulp"
		helpers.append(h)
		nieuw.append(h)
	# wie het dichtstbij is, krijgt de voorste vrije plek
	nieuw.sort_custom(func(x, y): return van.distance_to(x["p"]) < van.distance_to(y["p"]))
	var vol := helpers.filter(func(h): return h["fase"] != "terug" and not nieuw.has(h)).size()
	while nieuw.size() > maxi(0, hooguit - vol):      # genoeg handen: deze blijft waar hij was
		var over: Dictionary = nieuw.pop_back()
		over["fase"] = "terug"
		over["wacht"] = 0.0
		over["pad"] = [over["start"]] if over["p"] == over["start"] else _pad(over["p"], over["start"])
	var bezet := helpers.filter(func(h): return h["fase"] != "terug" and not nieuw.has(h)).map(func(h): return h["i"])
	var i := 1
	for h: Dictionary in nieuw:
		while bezet.has(i):
			i += 1
		h["i"] = i
		i += 1
		h["pad"] = _pad(h["p"], plek.call(h["i"]))
		zeg(h, ANTWOORD[int(h["i"]) % ANTWOORD.size()], 2.5)
	return nieuw.size()


func zeg(h: Dictionary, tekst: String, duur: float) -> void:
	(h["bel"] as Label3D).text = tekst
	h["bel_t"] = duur


## Klaar: iedereen gaat terug. juich = eerst nog even zwaaien.
func naar_huis(juich: bool) -> void:
	for h: Dictionary in helpers:
		if h["fase"] == "terug":
			continue
		h["fase"] = "terug"
		h["wacht"] = 3.0 + randf() if juich else 0.4
		h["juich"] = juich
		h["pad"] = _pad(h["p"], h["start"])
		if juich and int(h["i"]) in [2, 5]:      # niet allemaal door elkaar
			zeg(h, "Hij staat!" if h["i"] == 2 else "Goed zo!", 2.6)


## Elk beeldje. duwen = tegen de kar duwen met het gezicht naar kijk (a, d), in plaats van aan het touw. trek_v = snelheid van het touw (m/s), kracht 0..1, touw = func(d) -> wereldpunt op het touw.
func update(dt: float, t: float, plek: Callable, trek_v: float, kracht: float, touw: Callable, duwen := false, kijk := Vector2(0, 1)) -> void:
	for h: Dictionary in helpers.duplicate():
		var s: Sailor = h["sc"]["node"]
		h["bel_t"] = float(h["bel_t"]) - dt
		(h["bel"] as Label3D).visible = float(h["bel_t"]) > 0.0
		h["wacht"] = float(h["wacht"]) - dt
		if h["fase"] != "touw" and float(h["wacht"]) > 0.0:
			s.pose({"mode": "wave" if h.get("juich", false) or h["fase"] == "heen" else "stand", "t": t})
			continue
		h["juich"] = false
		if h["fase"] == "touw":
			var p: Vector2 = plek.call(h["i"])
			h["p"] = p
			h["ph"] = float(h["ph"]) + dt * (2.0 + 6.0 * absf(trek_v))
			_neer(s, p, kijk)
			if duwen:
				s.pose({"mode": "duw", "phase": h["ph"], "speed": minf(1.0, absf(trek_v)), "t": t})
				continue
			s.pose({"mode": "trek", "phase": h["ph"], "speed": minf(1.0, absf(trek_v) * 2.0), "kracht": kracht, "t": t})
			s.reach(0, touw.call(p.y + 0.62))
			s.reach(1, touw.call(p.y + 0.38))
			continue
		var pad: Array = h["pad"]
		if h["fase"] == "heen":      # het touw loopt ondertussen door
			pad[-1] = plek.call(h["i"])
		var v := LOOP_V if h["fase"] == "heen" else TERUG_V
		var q: Vector2 = h["p"]
		var doel: Vector2 = pad[0]
		var stap := v * dt
		if q.distance_to(doel) <= stap:
			h["p"] = doel
			pad.pop_front()
			if pad.is_empty():
				if h["fase"] == "heen":
					h["fase"] = "touw"
				else:
					h["sc"]["mode"] = h["oud"]
					(h["bel"] as Node).queue_free()
					helpers.erase(h)
			continue
		h["p"] = q.move_toward(doel, stap)
		h["ph"] = float(h["ph"]) + dt * TAU * (0.9 + v * 0.42) / 2.0
		_neer(s, h["p"], doel - q)
		s.pose({"mode": "run" if v > 2.0 else "walk", "phase": h["ph"], "speed": v, "t": t})


func _neer(s: Sailor, p: Vector2, kijk: Vector2) -> void:
	var w := site.to_world(p.x, p.y)
	var h := site.deck_h(w.x, w.y)
	s.position = Vector3(p.y, MaasgroepSite.QUAY_H if is_nan(h) else h, p.x)
	s.rotation.y = ShoreScouts._yaw(Vector2(kijk.y, kijk.x))


func _maak_bel(n: Node3D) -> Label3D:
	var l := bel()
	n.add_child(l)
	return l


## Tekstballon boven een hoofd.
static func bel() -> Label3D:
	var l := Label3D.new()
	l.position = Vector3(0, 2.05, 0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.font_size = 40
	l.outline_size = 14
	l.visible = false
	return l


# ---------------------------------------------------------------- de weg zoeken
func _loopbaar(p: Vector2) -> bool:
	var w := site.to_world(p.x, p.y)
	return not is_nan(site.deck_h(w.x, w.y)) and not site.blocked(w.x, w.y, 0.35)


func _bouw_rooster() -> void:
	_rooster = AStarGrid2D.new()
	_rooster.region = GEBIED
	_rooster.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_rooster.update()
	for a in range(GEBIED.position.x, GEBIED.end.x):
		for d in range(GEBIED.position.y, GEBIED.end.y):
			_rooster.set_point_solid(Vector2i(a, d), not _loopbaar(Vector2(a, d)))


func _vakje(p: Vector2) -> Vector2i:      # het dichtstbijzijnde vrije vakje
	var c := Vector2i(p.round())
	var best := c
	var bd := INF
	for da in range(-2, 3):
		for dd in range(-2, 3):
			var q := c + Vector2i(da, dd)
			if GEBIED.has_point(q) and not _rooster.is_point_solid(q) and p.distance_to(Vector2(q)) < bd:
				bd = p.distance_to(Vector2(q))
				best = q
	return best


## Looproute van -> naar, zonder onnodige knikken.
func _pad(van: Vector2, naar: Vector2) -> Array:
	var ruw: Array = Array(_rooster.get_point_path(_vakje(van), _vakje(naar)))
	ruw.append(naar)
	var uit := []
	var p := van
	var i := 0
	while i < ruw.size():
		var j := ruw.size() - 1
		while j > i and not _vrij_zicht(p, ruw[j]):
			j -= 1
		p = ruw[j]
		uit.append(p)
		i = j + 1
	return uit


func _vrij_zicht(p: Vector2, q: Vector2) -> bool:
	var n := int(ceil(p.distance_to(q) / 0.3))
	for k in range(1, n):
		if not _loopbaar(p.lerp(q, float(k) / n)):
			return false
	return true
