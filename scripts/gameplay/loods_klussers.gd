class_name LoodsKlussers
extends Node3D
## Drie scouts in blauwe overall die altijd in de botenloods aan het klussen zijn: een riem schuren op de werkbank, een
## giek lakken op de schragen, spullen halen in de verfhoek, en schuren of verven aan de vletten die binnen staan.
## Na een tijdje loopt iedereen naar een ander karwei. Rijdt er een kar naar binnen, dan gaan ze aan de kant.
## Puur beeld (geen botsing). Hangt in de terrein-assen (X = d, Z = a); plekken zijn (a, d).

const LOOP_V := 1.1
const VAK := 0.5                  # m, looprooster
const ZICHT := 45.0               # m: verder weg staan ze stil en zie je ze niet
const VLOER := MaasgroepSite.QUAY_H + 0.05
## Vaste karweitjes: [waar je staat, waar je handen zijn (a, hoogte boven de tegels, d), gereedschap]
const VAST := [
	[Vector2(4.75, -19.56), Vector3(4.75, 0.99, -19.92), "p150"],
	[Vector2(6.05, -19.56), Vector3(6.05, 0.99, -19.92), "p240"],
	[Vector2(9.35, -19.82), Vector3(9.35, 0.99, -20.20), "beige"],
	[Vector2(3.35, -11.98), Vector3(3.35, 0.99, -11.62), ""],
]
const ACHTER := 3                 # de eerste drie zijn uit de weg van de kar
const PRAAT := ["Staal kan tegen korrel 80, hout niet!", "Op hout nooit grover dan 150.", "Eerst ontvetten, dan pas verven!", "Hou je kwast een beetje schuin.",
	"Niet verven als het nog nat is, hoor.", "Wie heeft korrel 120 gezien?", "Handschoenen aan bij de ammonia!", "Mooi rood is niet lelijk.",
	"Dit wordt weer een plaatje."]

var klus: KlusMode
var site: MaasgroepSite
var werkers: Array = []           # [{s, p, pad, werk, t, ph, maat, bel, bel_t, hand, id}]
var _rooster: AStarGrid2D
var _rooster_van := -1
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _praat_t := 4.0
var _was_binnen := false


func setup(k: KlusMode) -> void:
	klus = k
	site = k.site
	name = "LoodsKlussers"
	_rng.seed = 95
	for i in 3:
		var look := Sailor.random_look(_rng)
		look.merge({"jacket": 6, "pants": 6, "vest": false, "shorts": false, "hat": [0, 2, 0][i], "hair": [1, 0, 3][i]}, true)
		var s := Sailor.new(look)
		add_child(s)
		var bel := HellingHulp.bel()
		s.add_child(bel)
		var hand := Node3D.new()
		if s.mens != null:
			s.add_child(hand)
			s.mens.houd(hand, 1)
		else:
			hand.position = Vector3(0, -0.285, 0)
			(s.arms[1]["el"] as Node3D).add_child(hand)
		var w := {"s": s, "p": VAST[i][0], "pad": [], "werk": VAST[i], "t": _rng.randf_range(12.0, 40.0), "ph": _rng.randf() * TAU, "maat": i * 4.0,
			"bel": bel, "bel_t": 0.0, "hand": hand, "id": ""}
		werkers.append(w)
		_geef(w, VAST[i][2])


## Schuurblokje of kwast in de rechterhand.
func _geef(w: Dictionary, id: String) -> void:
	if w["id"] == id:
		return
	w["id"] = id
	for c in (w["hand"] as Node3D).get_children():
		c.queue_free()
	if id == "":
		return
	var b := TerreinBouwer.new()
	if KlusSpullen.soort(id) == "schuur":
		b.doos(-0.05, 0.05, -0.02, 0.018, -0.035, 0.035, TerreinMaterialen.std(Color(0.58, 0.40, 0.24), 0.95))
		b.doos(-0.052, 0.052, -0.024, -0.019, -0.037, 0.037, TerreinMaterialen.std(KlusSpullen.kleur(id), 1.0))
	else:
		b.buis(Vector3(0, 0.05, 0), Vector3(0.02, -0.05, 0), 0.010, 0.010, TerreinMaterialen.std(Color(0.62, 0.40, 0.17), 0.4), 8)
		b.doos(0.0, 0.04, -0.10, -0.05, -0.025, 0.025, TerreinMaterialen.std(KlusSpullen.kleur(id), 0.2))
	b.klaar(w["hand"], false)


# ------------------------------------------------------------------ karweitjes
func _kar_binnen() -> bool:
	var l: LoodsMode = klus.main.helling.loods
	return l.vrij and l.a < 17.0


## Alles wat er nu te doen is.
func karweien() -> Array:
	var uit := VAST.slice(0, ACHTER) if _kar_binnen() else VAST.duplicate()
	if _kar_binnen():
		return uit
	var l: LoodsMode = klus.main.helling.loods
	for i in MaasgroepSite.LOODS_PLEKKEN.size():
		if l.bezet(i) < 0:
			continue
		var q: Dictionary = MaasgroepSite.LOODS_PLEKKEN[i]
		var langs := HellingKar.voorkant(q["hoek"])
		var dwars := Vector2(-langs.y, langs.x)
		for kant: float in [-1.0, 1.0]:
			for x: float in [-0.9, 0.7]:
				var m := Vector2(q["a"], q["d"]) + langs * x
				var sta := m + dwars * kant * 1.32
				if _loopbaar(sta, 0.25):
					var h := m + dwars * kant * 0.89
					uit.append([sta, Vector3(h.x, 1.17, h.y), ["p80", "p150", "rood", "p240"][(i + int(kant) + int(x > 0.0) * 2 + 1) % 4]])
	return uit


func _vrij(k: Array) -> bool:
	for w: Dictionary in werkers:
		if (w["werk"][0] as Vector2).distance_to(k[0]) < 0.9:
			return false
	var sp: Vector3 = klus.main.walker.p      # niet waar jij net staat
	return not klus.main.walker.on_foot or site.to_local(sp.x, sp.z).distance_to(k[0]) > (2.0 if klus.actief else 1.0)


func _in_de_weg(p: Vector2) -> bool:
	var sp: Vector3 = klus.main.walker.p
	return site.to_local(sp.x, sp.z).distance_to(p) < 1.3


func _kies(w: Dictionary) -> void:
	var kan := karweien().filter(_vrij)
	if kan.is_empty():
		w["t"] = 5.0
		return
	# liefst aan een boot, als die er staat
	var boot := kan.filter(func(k: Array) -> bool: return not k in VAST)
	var al := werkers.filter(func(x: Dictionary) -> bool: return x != w and not x["werk"] in VAST).size()
	if al >= 2:      # niet met z'n drieën aan de vletten: er blijft ook altijd iemand bij de bank of de verfhoek
		kan = kan.filter(func(k: Array) -> bool: return k in VAST)
		boot = []
		if kan.is_empty():
			w["t"] = 5.0
			return
	var k: Array = boot[_rng.randi() % boot.size()] if not boot.is_empty() and _rng.randf() < 0.65 else kan[_rng.randi() % kan.size()]
	w["werk"] = k
	w.erase("doel")
	w["pad"] = _pad(w["p"], k[0])
	w["t"] = _rng.randf_range(6.0, 9.0) if k[2] == "" else _rng.randf_range(18.0, 45.0)


# ------------------------------------------------------------------ elk beeldje
func update(dt: float) -> void:
	var w0: Walker = klus.main.walker
	var cam: Camera3D = klus.main.camera
	var midden := site.to_world(7.8, -15.8)
	visible = Vector2(cam.global_position.x, cam.global_position.z).distance_to(midden) < ZICHT
	if not visible:
		return
	_t += dt
	var binnen := w0.on_foot and site.in_loods(w0.p.x, w0.p.z)
	var kar := _kar_binnen()
	for w: Dictionary in werkers:
		w["bel_t"] = float(w["bel_t"]) - dt
		(w["bel"] as Label3D).visible = float(w["bel_t"]) > 0.0
		if kar and not w["werk"] in VAST.slice(0, ACHTER):
			_kies(w)
		elif klus.actief and _in_de_weg(w["werk"][0]):      # jij wilt daar klussen
			_kies(w)
		if (w["pad"] as Array).is_empty():
			_werk(w, dt)
		else:
			_loop(w, dt)
	_praat_t -= dt
	if binnen and not _was_binnen:
		_zeg(_dichtbij(w0), "Hoi! Kom je ook klussen?")
	elif binnen and _praat_t <= 0.0:
		_zeg(werkers[_rng.randi() % werkers.size()], PRAAT[_rng.randi() % PRAAT.size()])
	_was_binnen = binnen


func _zeg(w: Dictionary, tekst: String) -> void:
	(w["bel"] as Label3D).text = tekst
	w["bel_t"] = 3.5
	_praat_t = _rng.randf_range(14.0, 26.0)


func _dichtbij(sp: Walker) -> Dictionary:
	var l := site.to_local(sp.p.x, sp.p.z)
	var best: Dictionary = werkers[0]
	for w: Dictionary in werkers:
		if l.distance_to(w["p"]) < l.distance_to(best["p"]):
			best = w
	return best


func _zet(w: Dictionary, kijk: Vector2, dt: float) -> void:
	var s: Sailor = w["s"]
	var p: Vector2 = w["p"]
	s.position = Vector3(p.y, VLOER, p.x)
	var wil := ShoreScouts._yaw(Vector2(kijk.y, kijk.x))
	s.rotation.y = lerp_angle(s.rotation.y, wil, minf(1.0, dt * 9.0))


func _werk(w: Dictionary, dt: float) -> void:
	var s: Sailor = w["s"]
	var k: Array = w["werk"]
	var h: Vector3 = k[1]
	var kijk := Vector2(h.x, h.z) - (w["p"] as Vector2)
	_zet(w, kijk, dt)
	_geef(w, k[2])
	w["t"] = float(w["t"]) - dt
	if float(w["t"]) <= 0.0:
		_kies(w)
		return
	var schuur := KlusSpullen.soort(k[2]) == "schuur"
	# af en toe even rechtop kijken hoe het wordt
	if fmod(_t + float(w["maat"]), 13.0) < 1.8:
		s.pose({"mode": "stand", "t": _t + float(w["ph"])})
		return
	w["ph"] = float(w["ph"]) + dt * (11.0 if schuur else 4.0)
	s.pose({"mode": "klus", "phase": w["ph"], "t": _t, "diep": 1.0 if h.y < 1.1 else 0.0})
	var langs := Vector2(kijk.y, -kijk.x).normalized()      # naar rechts, van de scout uit gezien
	var slag := langs * sin(float(w["ph"])) * (0.07 if schuur else 0.11)
	var rechts := langs * 0.09
	var hoog := MaasgroepSite.QUAY_H + h.y
	var doel := [to_global(Vector3(h.z - rechts.y * 1.8, hoog, h.x - rechts.x * 1.8)),
		to_global(Vector3(h.z + slag.y + rechts.y, hoog + (0.03 if schuur else 0.08), h.x + slag.x + rechts.x))]
	w["doel"] = doel      # [links, rechts]
	for i in 2:
		s.reach(i, doel[i])
	# haren of schuurpapier naar het werk toe: omlaag op de bank, naar voren tegen een romp
	(w["hand"] as Node3D).global_basis = s.global_basis.orthonormalized() * Basis(Vector3.BACK, 0.35 if h.y < 1.1 else 1.25)


func _loop(w: Dictionary, dt: float) -> void:
	var pad: Array = w["pad"]
	var q: Vector2 = w["p"]
	var doel: Vector2 = pad[0]
	var v := LOOP_V * (1.8 if _kar_binnen() else 1.0)
	w["p"] = q.move_toward(doel, v * dt)
	w["ph"] = float(w["ph"]) + dt * TAU * (0.9 + v * 0.42) / 2.0
	if q.distance_to(doel) > 0.01:
		_zet(w, doel - q, dt)
	(w["s"] as Sailor).pose({"mode": "walk", "phase": w["ph"], "speed": v, "t": _t})
	if (w["p"] as Vector2).distance_to(doel) < 0.01:
		pad.pop_front()


# ------------------------------------------------------------------ de weg zoeken
func _loopbaar(p: Vector2, r := 0.22) -> bool:
	var w := site.to_world(p.x, p.y)
	return site.in_loods(w.x, w.y) and not site.blocked(w.x, w.y, r)


func _bouw_rooster() -> void:
	var van := site.losse_lijnen.hash()      # alleen opnieuw als er een vlet bij kwam of wegging
	if _rooster != null and van == _rooster_van:
		return
	_rooster_van = van
	_rooster = AStarGrid2D.new()
	_rooster.region = Rect2i(4, -42, 24, 22)
	_rooster.cell_size = Vector2(VAK, VAK)
	_rooster.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_rooster.update()
	for x in range(_rooster.region.position.x, _rooster.region.end.x):
		for y in range(_rooster.region.position.y, _rooster.region.end.y):
			_rooster.set_point_solid(Vector2i(x, y), not _loopbaar(Vector2(x, y) * VAK))


func _vakje(p: Vector2) -> Vector2i:
	var c := Vector2i((p / VAK).round())
	var best := c
	var bd := INF
	for x in range(-3, 4):
		for y in range(-3, 4):
			var q := c + Vector2i(x, y)
			if _rooster.region.has_point(q) and not _rooster.is_point_solid(q) and p.distance_to(Vector2(q) * VAK) < bd:
				bd = p.distance_to(Vector2(q) * VAK)
				best = q
	return best


func _pad(van: Vector2, naar: Vector2) -> Array:
	_bouw_rooster()
	var uit := Array(_rooster.get_point_path(_vakje(van), _vakje(naar)))
	uit.append(naar)
	return uit
