class_name HarderhavenSite
extends MaasgroepSite
## Haven van het Scoutcentrum aan de Harderdijk in Harderhaven, waar de zeilschool zit. Zelfde vragen als MaasgroepSite, andere
## indeling. Opgemeten op de luchtfoto's van PDOK (2016 tot en met 2026, 8 cm per pixel) en in de BGT; wat er bekend is en wat
## geschat, staat in ONDERZOEK-HARDERHAVEN.md.
##
## Assen: d = langs de steigers het water op, a = langs de oever naar het zuidwesten; (0, 0) = begin van de grote steiger.

const WORTEL := Vector2(-362.0, -430.0)
const RICHTING := Vector2(0.55, 0.835)
const TWEEDE := 43.6          # a van de tweede steiger
const DERDE := 71.3           # a van de derde steiger
const REM := [Vector2(-330.2, -449.6), Vector2(-316.2, -402.6)]      # palenrij tussen het sluiskanaal en de haven
const BOX_1 := 9.7            # d van de eerste box aan de grote steiger
const BOX := 2.9              # m van box tot box
const SCHIP2 := {"a": 74.3, "d": 21.0, "lengte": 21.5, "breed": 4.2}  # het schip aan de derde steiger, op alle foto's
const PONTON := {"a": -24.0, "d": 13.0, "lengte": 10.4, "breed": 6.0}  # werkponton; ligt elk jaar ergens anders
## Omgekeerde vletten op het gras, zoals op de foto van 2026: [x, z, yaw]
const OP_DE_KANT := [[-418.8, -397.6], [-416.6, -399.0], [-414.4, -400.3], [-412.4, -401.5], [-410.4, -402.7], [-408.2, -404.0],
	[-432.6, -388.6], [-430.8, -390.3], [-428.4, -391.9], [-426.0, -393.6]]
const HAGEN := [[-374.0, -460.0, -359.5, -436.5], [-446.5, -404.5, -434.5, -411.0], [-434.5, -411.0, -432.5, -405.5], [-460.0, -420.5, -421.0, -439.0]]
## Palen langs de steigers, [a, d], naar de foto van Victor (24-12-2026): langs de lange kant om de 14 m een, en aan de kop alleen
## op de twee hoeken. Alleen de grote steiger staat op de foto; de andere twee volgen dezelfde regel.
const STEIGER_PALEN := [[1.03, 1.6], [1.03, 15.7], [1.03, 29.8], [1.03, 44.1], [-7.33, 44.1],
	[43.97, 5.0], [44.78, 19.7], [40.07, 18.5],
	[72.05, 5.0], [72.66, 37.1], [64.87, 37.1], [70.2, 19.0]]
const VLAGGENSTOK := Vector2(1.28, 43.85)      # a, d: witte stok naast de hoekpaal van de grote steiger
const KRAAN := Vector2(-359.8, -433.4)
const VUUR := Vector2(-354.0, -455.2)

static var _haven := {}
var panden: Array = []      # [{"p": PackedVector2Array, "r": Rect2}] gebouwen waar je niet doorheen loopt
var lijnen: Array = []      # [Vector2, Vector2, straal] hagen, muren en boten op de kant (wereld)


func _init(lake: LakeData) -> void:
	super(lake)
	origin = WORTEL
	u = RICHTING.normalized()
	v = Vector2(-u.y, u.x)
	heeft_loods = false
	rib_klaar = true
	rib_ruimte = 2.0
	rib_plek = "in de tweede box aan de grote steiger"
	_layout()
	_lees_panden()
	for w: Array in HAGEN:
		lijnen.append([Vector2(w[0], w[1]), Vector2(w[2], w[3]), 0.5])
	for b: Array in OP_DE_KANT:
		var r := u * 2.0
		lijnen.append([Vector2(b[0], b[1]) - r, Vector2(b[0], b[1]) + r, 0.8])
	lijnen.append_array(Aquaduct.muren())
	havens.pontons = Pontons.new()
	havens.voeg(Harderbrug.botsing() + Aquaduct.botsing() + Betonning.botsing() + Hoogspanning.botsing())


func _layout() -> void:
	jetties.clear(); berths.clear(); buildings.clear(); walls.clear(); fences.clear()
	# ---- grote steiger met een dwarse kop naar het noordoosten
	jetties.append([0.0, -1.0, 0.0, 43.6, 1.8])
	jetties.append([0.9, 43.4, -7.2, 43.4, 1.6])
	# ---- tweede steiger met een plankier aan het eind
	jetties.append([TWEEDE - 0.5, -1.6, TWEEDE + 0.5, 19.8, 1.1])
	jetties.append([TWEEDE - 0.1, 17.0, TWEEDE - 3.4, 17.0, 2.8])
	# ---- derde steiger, ook met een dwarse kop
	jetties.append([DERDE - 0.3, -1.6, DERDE + 0.3, 36.7, 1.8])
	jetties.append([DERDE + 1.1, 36.4, DERDE - 6.3, 36.4, 1.5])
	# ---- plankier bij de kraan: hier gaan kano's en kleine boten te water
	jetties.append([-9.0, -8.2, -9.0, -1.0, 2.0])

	# De lelievletten liggen met de neus naar de grote steiger en de spiegel naar de palen (Victor, 24-12-2026). De eerste twee boxen
	# vanaf de kant zijn voor de Baldur en de RIB, met de boeg naar het open water: gas geven en je vaart weg.
	berths.append({"a": -4.1, "d": BOX_1, "dir": Vector2(-1, 0), "kind": "baldur"})
	# De Whaly en de Animal van de zeilschool liggen aan de andere kant van de steiger, ook met de boeg naar buiten. a = hun zwaartepunt.
	berths.append({"a": 3.5, "d": BOX_1, "dir": Vector2(1, 0), "kind": "whaly"})
	berths.append({"a": 3.3, "d": BOX_1 + BOX, "dir": Vector2(1, 0), "kind": "animal"})
	for k in 9:
		var d := BOX_1 + BOX * (k + 2)
		berths.append({"a": -0.9 - 0.3 - VLET_HALF_LEN, "d": d, "dir": Vector2(1, 0), "neus_in": true, "kind": "vlet", "box": k + 1,
			"boot": k, "wal": Vector2(0.0, d)})
	# De drie schouwen van het spel aan de tweede steiger, waar op de zomerfoto's ook vletten liggen
	for k in 3:
		var d := 7.6 + 3.3 * k
		berths.append({"a": TWEEDE + 0.55 + 0.35 + 0.4 + SCHOUW_LEN, "d": d, "dir": Vector2(1, 0), "kind": "schouw", "box": 10 + k,
			"boot": Vloot.KEUS + 3 + k, "wal": Vector2(TWEEDE + d * 0.047 - 0.4, d)})
	player_berth = vloot_berth(Vloot.gekozen())
	player_spawn = Vector2(0.0, float(player_berth["d"]))


func _lees_panden() -> void:
	if _haven.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/harderhaven/haven.json"))
		if d is Dictionary:
			_haven = d
	for p: Array in _haven.get("panden", []):
		var q := PackedVector2Array()
		for i in range(0, p.size(), 2):
			q.append(Vector2(p[i], p[i + 1]))
		var r := Rect2(q[0], Vector2.ZERO)
		for w in q:
			r = r.expand(w)
		panden.append({"p": q, "r": r})


# ---------------------------------------------------------------- vragen
func contains(_x: float, _z: float, _margin := 0.0) -> bool:
	return false      # geen opgehoogd terrein: de grond komt helemaal uit de hoogtekaart


func in_inlet_local(_l: Vector2, _margin := 0.0) -> bool:
	return false


func voor_kade(_x: float, _z: float, _marge := 0.0) -> bool:
	return false


func near_inlet(_x: float, _z: float, _margin: float) -> bool:
	return false


func langs_kade(_x: float, _z: float) -> bool:
	return false


func in_slipgeul(_x: float, _z: float) -> bool:
	return false


func in_shed(_x: float, _z: float) -> bool:
	return false


func in_loods(_x: float, _z: float) -> bool:
	return false


func deck_h(x: float, z: float) -> float:
	return JETTY_H if op_dek(to_local(x, z)) else havens.deck_h(x, z)


func blocked(x: float, z: float, r := 0.28) -> bool:
	var q := Vector2(x, z)
	for b: Dictionary in panden:
		if not (b["r"] as Rect2).grow(r).has_point(q):
			continue
		var p: PackedVector2Array = b["p"]
		if Geometry2D.is_point_in_polygon(q, p):
			return true
		for i in p.size():
			if _seg_dist(q, p[i], p[(i + 1) % p.size()]) < r:
				return true
	for w: Array in lijnen:
		if _seg_dist(q, w[0], w[1]) < r + float(w[2]):
			return true
	return false


## Hier haal je de RIB: op de grote steiger, bij de tweede box.
func shed_motor_local() -> Vector2:
	return Vector2(0.0, BOX_1 + BOX)


## De RIB ligt klaar in de tweede box, met de motor naar de steiger.
func rib_launch() -> Dictionary:
	return {"p": to_world(-2.9, BOX_1 + BOX), "hdg": atan2(-v.x, v.y)}


func obstacles(met_vloot := false) -> Array:
	var uit: Array = []
	for j: Array in jetties:
		var r := float(j[4]) * 0.5
		var p := Vector2(j[0], j[1])
		var q := Vector2(j[2], j[3])
		var in_ := (q - p).normalized() * r
		uit.append(_cap(p.x + in_.x, p.y + in_.y, q.x - in_.x, q.y - in_.y, r))
	uit.append({"a": REM[0], "b": REM[1], "r": 0.25})
	for s: Dictionary in [SCHIP2, PONTON]:
		var r := float(s["breed"]) * 0.5
		var half := float(s["lengte"]) * 0.5 - r
		var c := _cap(s["a"], float(s["d"]) - half, s["a"], float(s["d"]) + half, r)
		c["boot"] = true
		c["mat"] = "staal"
		uit.append(c)
	for b: Dictionary in berths:
		var paal: Variant = box_paal(b, berths)
		if paal != null:
			var pw := to_world((paal as Vector2).x, (paal as Vector2).y)
			uit.append({"a": pw, "b": pw, "r": PAAL_R})
		if b.has("boot") and not met_vloot:
			continue
		var r := VLET_HALF_BEAM
		var half := VLET_HALF_LEN - r
		if b["kind"] == "schouw":
			r = SCHOUW_BREED
			half = float(BootType.van(BootType.SCHOUW)["half_len"]) - r
		elif b["kind"] in Bijboot.SOORTEN:
			r = Bijboot.breed(b["kind"]) * 0.5
			half = Bijboot.lang(b["kind"]) * 0.5 - r
		var dir: Vector2 = b["dir"]
		var c := _cap(float(b["a"]) - dir.x * half, float(b["d"]) - dir.y * half, float(b["a"]) + dir.x * half, float(b["d"]) + dir.y * half, r)
		c["boot"] = true
		uit.append(c)
	return uit
