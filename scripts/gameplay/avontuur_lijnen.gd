class_name AvontuurLijnen
extends Node3D
## De vier landvasten van de Avontuur aan haar eigen ligplaats (stuurboord langs de onderste steiger, kop naar de wal):
##   koplijn        van de voorste bolder aan BAKBOORD, voor de boeg langs, schuin naar voren naar de steiger;
##   voorspring     van de voorste bolder aan STUURBOORD (de steigerkant) schuin naar achteren naar de steiger;
##   achterspring   van de achterste bolder aan stuurboord schuin naar voren naar de steiger;
##   achterlandvast van de achterste bolder aan bakboord, achter de kont langs, schuin naar achteren naar de steiger.
## Een spring houdt het schip in de lengte op zijn plek, kop- en achterlijn houden de kop en de kont tegen de steiger.
## Elke lijn kun je los of vast maken (1–4 aan het stuurwiel, of E bij de bolder). Een vaste lijn is een echt touw in de
## fysica: alleen trekken, rekt een beetje en dempt (WachtschipPhysics.lijn_kracht). Zo kun je bijvoorbeeld afvaren op
## de voorspring: alle andere lijnen los, roer naar de steiger en langzaam vooruit, dan draait de kont van de steiger af.

const K := 6.0e4                 # N/m, rek van een nylon landvast van ~24 mm met wat lengte
const C := 3.0e4                 # N·s/m, demping
const T_MAX := 9.0e4             # N, daarboven slipt hij over de bolder
const REIK := 14.0               # m, verder weg kun je een lijn niet meer vastmaken
const INHAAL := 0.25             # m/s: zo snel haalt de bemanning een lijn in als alles vast is bij de ligplaats
const SEGS := 12

## naam, bolder aan boord (x, y boven dek, z), gat/klamp waar hij over de rand gaat (of NAN), plek op de steiger in
## scheepsassen van de ligplaats (x, z), toets
const LIJNEN := [
	{"naam": "koplijn", "bolder": Vector2(10.7, -1.25), "gat": Vector2(12.45, 0.0), "wal": Vector2(16.5, 2.9), "toets": KEY_1},
	{"naam": "voorspring", "bolder": Vector2(10.7, 1.25), "gat": Vector2(NAN, NAN), "wal": Vector2(1.0, 2.9), "toets": KEY_2},
	{"naam": "achterspring", "bolder": Vector2(-10.9, 1.376), "gat": Vector2(NAN, NAN), "wal": Vector2(-1.0, 2.9), "toets": KEY_3},
	{"naam": "achterlandvast", "bolder": Vector2(-10.9, -1.376), "gat": Vector2(-12.45, 0.0), "wal": Vector2(-16.5, 2.9), "toets": KEY_4},
]

var mode: WachtschipMode
var vast := [true, true, true, true]
var lengte := [0.0, 0.0, 0.0, 0.0]     # m, lengte van het touw van de bolder (via het gat) tot de steiger
var spanning := [0.0, 0.0, 0.0, 0.0]   # N, nu
var _thuis_lengte := [0.0, 0.0, 0.0, 0.0]
var _wal: Array = []                   # Vector3, wereldplek van de bolder op de steiger
var _stukken: Array = []               # per lijn SEGS MeshInstance3D's
var _mat: StandardMaterial3D


func setup(m: WachtschipMode, thuis: Transform3D) -> void:
	mode = m
	name = "AvontuurLijnen"
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.86, 0.80, 0.62)
	_mat.roughness = 0.9
	var zwart := StandardMaterial3D.new()
	zwart.albedo_color = Color(0.08, 0.08, 0.08)
	zwart.roughness = 0.6
	var tp := CylinderMesh.new()
	tp.top_radius = 0.016; tp.bottom_radius = 0.016; tp.height = 1.0; tp.radial_segments = 6; tp.rings = 1
	for i in LIJNEN.size():
		var l: Dictionary = LIJNEN[i]
		var w2: Vector2 = l["wal"]
		var q := thuis * Vector3(w2.x, 0.0, w2.y)
		q.y = MaasgroepSite.JETTY_H
		_wal.append(q)
		# bolder op de steiger
		var bm := CylinderMesh.new()
		bm.top_radius = 0.11; bm.bottom_radius = 0.13; bm.height = 0.36
		var bo := MeshInstance3D.new()
		bo.mesh = bm
		bo.material_override = zwart
		bo.position = q + Vector3(0, 0.18, 0)
		add_child(bo)
		var st: Array = []
		for s in SEGS:
			var mi := MeshInstance3D.new()
			mi.mesh = tp
			mi.material_override = _mat
			add_child(mi)
			st.append(mi)
		_stukken.append(st)
		lengte[i] = _afstand(i, thuis) + 0.03
		_thuis_lengte[i] = lengte[i]


## Bolder aan boord, in scheepsassen (met hoogte).
func _bolder3(i: int) -> Vector3:
	var b: Vector2 = LIJNEN[i]["bolder"]
	return Vector3(b.x, AvontuurBuilder.dek(AvontuurBuilder.s_van(b.x)) + 0.30, b.y)


## Waar de lijn het schip verlaat (gat in de boeg/kont of de bolder zelf), in scheepsassen.
func _uit3(i: int) -> Vector3:
	var g: Vector2 = LIJNEN[i]["gat"]
	if is_nan(g.x):
		return _bolder3(i)
	return Vector3(g.x, AvontuurBuilder.reling(AvontuurBuilder.s_van(g.x)) - 0.05, g.y)


func _binnen(i: int) -> float:
	return _bolder3(i).distance_to(_uit3(i))


## Lengte langs de lijn van bolder tot steiger als het schip op xf ligt (in het vlak).
func _afstand(i: int, xf: Transform3D) -> float:
	var p := xf * _uit3(i)
	var q: Vector3 = _wal[i]
	return _binnen(i) + Vector2(q.x - p.x, q.z - p.z).length()


func naam(i: int) -> String:
	return LIJNEN[i]["naam"]


func aantal_vast() -> int:
	return vast.count(true)


## Samen zeilen: welke lijnen vastzitten als een getal, een bit per lijn.
func bits() -> int:
	var uit := 0
	for i in vast.size():
		uit |= int(bool(vast[i])) << i
	return uit


## Samen zeilen: de lijnen zoals wie stuurt ze heeft, op de lengte die past bij waar het schip nu ligt.
func zet_bits(b: int) -> void:
	var xf := mode.ship.get_transform()
	for i in vast.size():
		vast[i] = bool((b >> i) & 1)
		spanning[i] = 0.0
		if vast[i]:
			lengte[i] = maxf(_afstand(i, xf), _thuis_lengte[i])


func alles_vast() -> bool:
	return aantal_vast() == LIJNEN.size()


## Kan lijn i nu vast? (dichtbij genoeg en bijna stil)
func kan_vast(i: int) -> bool:
	return _afstand(i, mode.ship.get_transform()) < REIK and mode.ship.speed < 0.6


func zet(i: int, aan: bool) -> bool:
	if aan == vast[i]:
		return true
	if aan:
		if not kan_vast(i):
			return false
		lengte[i] = maxf(_afstand(i, mode.ship.get_transform()), _thuis_lengte[i])
	vast[i] = aan
	spanning[i] = 0.0
	return true


## Trekkracht van alle vaste lijnen op het schip, in scheepsassen: x = vooruit (N), y = stuurboord (N),
## z = moment (N·m, positief = draait naar stuurboord). Haalt de lijnen in als alles vast is bij de ligplaats.
func kracht(dt: float) -> Vector3:
	var s := mode.ship
	var xf := s.get_transform()
	var f3 := s.forward()
	var s3 := s.starboard()
	var uit := Vector3.ZERO
	var inhalen := alles_vast() and mode._dichtbij_thuis(3.0)
	for i in LIJNEN.size():
		spanning[i] = 0.0
		if not vast[i]:
			continue
		if inhalen:
			lengte[i] = move_toward(lengte[i], _thuis_lengte[i], INHAAL * dt)
		var lp := _uit3(i)
		var p := xf * lp
		var q: Vector3 = _wal[i]
		var d2 := Vector2(q.x - p.x, q.z - p.z)
		var dl := d2.length()
		var rek: float = _binnen(i) + dl - float(lengte[i])
		if rek <= 0.0 or dl < 1e-3:
			continue
		var dir := d2 / dl
		# snelheid van het lijnpunt (u, v en draaien; r naar stuurboord = yaw omlaag)
		var vel := f3 * (s.u - s.r * lp.z) + s3 * (s.v + s.r * lp.x)
		var rekt := -(vel.x * dir.x + vel.z * dir.y)      # > 0: lijn wordt langer
		var t := clampf(K * rek + C * rekt, 0.0, T_MAX)
		spanning[i] = t
		var fx := t * (dir.x * f3.x + dir.y * f3.z)
		var fy := t * (dir.x * s3.x + dir.y * s3.z)
		uit += Vector3(fx, fy, lp.x * fy - lp.z * fx)
	return uit


## Touwen in beeld: strak in een rechte lijn, slap met een doorhang.
func toon() -> void:
	var xf := mode.ship.get_transform()
	for i in LIJNEN.size():
		var st: Array = _stukken[i]
		for mi: MeshInstance3D in st:
			mi.visible = vast[i]
		if not vast[i]:
			continue
		var a := xf * _bolder3(i)
		var b := xf * _uit3(i)
		var q: Vector3 = _wal[i] + Vector3(0, 0.30, 0)
		var buiten := b.distance_to(q)
		var slap := maxf(float(lengte[i]) - _binnen(i) - buiten, 0.0)
		var hang := clampf(sqrt(slap * buiten) * 0.6, 0.02, 1.6) if float(spanning[i]) < 1.0 else 0.02
		var pts: Array = []
		var n_in := 2 if a.distance_to(b) > 0.05 else 0
		for k in n_in:
			pts.append(a.lerp(b, float(k) / n_in))
		var n_uit := SEGS - n_in
		for k in n_uit + 1:
			var f := float(k) / n_uit
			var p := b.lerp(q, f)
			p.y -= hang * 4.0 * f * (1.0 - f)
			pts.append(p)
		for k in SEGS:
			_zet_stuk(st[k], pts[k], pts[k + 1])


func _zet_stuk(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var l := a.distance_to(b)
	if l < 1e-3:
		mi.visible = false
		return
	var dir := (b - a) / l
	var as_ := Vector3.UP.cross(dir)
	var bas := Basis.IDENTITY
	if as_.length() > 1e-4:
		bas = Basis(as_.normalized(), acos(clampf(Vector3.UP.dot(dir), -1.0, 1.0)))
	mi.transform = Transform3D(bas * Basis.from_scale(Vector3(1.0, l, 1.0)), (a + b) * 0.5)


## Bolder aan boord in de wereld (voor de aanwijzing als je erbij staat).
func bolder_wereld(i: int) -> Vector3:
	return mode.ship.get_transform() * _bolder3(i)
