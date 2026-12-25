class_name AvontuurLopen
extends RefCounted
## Lopen aan boord van de Avontuur, net als op de Thor: over de loopplank of de reling aan boord, over het dek en de
## gangboorden, de deur van de stuurhut open (E) en naar binnen, Enter bij het stuurwiel = sturen. Je loopt mee met
## het varende schip. Zwemmers botsen tegen de romp in plaats van erdoorheen te zwemmen.
## Walker vraagt dit via dezelfde haken als de Thor (Walker.schepen): dek_op, mag, schuif, draag, onthoud.
## De vorm komt uit AvontuurBuilder (romp, roefen) en AvontuurStuurhut (hut, deuren, stuurstand).

const STAP := 0.55              # zo hoog stap je zonder springen
const STAP_ZWEM := 0.75         # zwemmend kun je iets hoger op een plank of trap klimmen
const LIJF := 0.2               # m: zo dicht kom je met je lijf bij een wand
const RAND := 0.03              # m: zo dicht kom je er schuin langs lopend bij
const WAND := 9.0               # hoogte die "muur" betekent
const DEUR_R := 1.0             # m van het midden van de deur: E = open/dicht
const WIEL_R := 0.65            # m van de stuurplek: Enter = stuurwiel pakken
const STUURPLEK := Vector3(-6.62, AvontuurStuurhut.VLOER, 0.0)
const PLANK_X := [-6.62, -6.05] # loopplank bij de deur (scheeps-x)
const PLANK_L := 0.95           # m, zo ver steekt hij buiten de romp

var mode: WachtschipMode
var aan_boord := false
var deur_open := [false, false] # bakboord, stuurboord
var deur_f := [0.0, 0.0]
var plank_zij := 1.0            # aan welke kant de steiger ligt (+1 = stuurboord)
var plank_uit := true           # loopplank ligt er (alleen op de eigen ligplaats)
var plank: Node3D               # de loopplank (zichtbaar als plank_uit)
var _lok := Vector3.ZERO        # waar je op het schip staat (scheepsassen)
var _yaw0 := 0.0


func _init(m: WachtschipMode) -> void:
	mode = m
	_bouw_plank()


## Houten loopplank met latjes, van de reling naast de stuurhut naar de steiger (stuurboord).
func _bouw_plank() -> void:
	plank = Node3D.new()
	plank.name = "Loopplank"
	mode.node.add_child(plank)
	var hout := StandardMaterial3D.new()
	hout.albedo_color = Color(0.52, 0.38, 0.24)
	hout.roughness = 0.85
	var s0 := AvontuurBuilder.s_van(-6.3)
	var a := Vector3((PLANK_X[0] + PLANK_X[1]) * 0.5, AvontuurBuilder.reling(s0) + 0.0, plank_zij * (AvontuurBuilder.breed(s0) - 0.05))
	var c := Vector3(a.x, MaasgroepSite.JETTY_H, plank_zij * (AvontuurBuilder.breed(s0) + PLANK_L))
	var lang := a.distance_to(c)
	var piv := Node3D.new()
	piv.position = (a + c) * 0.5
	piv.basis = Basis(Vector3(1, 0, 0), atan2(-(c.y - a.y), absf(c.z - a.z)) * plank_zij)
	plank.add_child(piv)
	var bord := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(PLANK_X[1] - PLANK_X[0], 0.05, lang)
	bord.mesh = bm
	bord.material_override = hout
	piv.add_child(bord)
	for i in 5:
		var lat := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(PLANK_X[1] - PLANK_X[0] - 0.04, 0.025, 0.04)
		lat.mesh = lm
		lat.material_override = hout
		lat.position = Vector3(0.0, 0.035, (float(i) - 2.0) * lang / 5.5)
		piv.add_child(lat)


func _xf() -> Transform3D:
	return mode.ship.get_transform()


func _naar_lokaal(p: Vector3) -> Vector3:
	return _xf().affine_inverse() * p


static func _in_hut(x: float, z: float) -> bool:
	return x > AvontuurStuurhut.X0 and x < AvontuurStuurhut.X1 and absf(z) < AvontuurStuurhut.B


func binnen() -> bool:
	return aan_boord and _in_hut(_lok.x, _lok.z) and _lok.y > AvontuurStuurhut.VLOER - 0.2


# ------------------------------------------------------------------ vorm
## Bovenkant van wat er op (x, z) staat, in scheepsassen: dek, reling, roef, hut, of NAN buiten het schip.
func top(x: float, z: float) -> float:
	const L := AvontuurBuilder.LEN
	if plank_uit and x > PLANK_X[0] and x < PLANK_X[1] and z * plank_zij > 0.0:
		var s0 := AvontuurBuilder.s_van(x)
		var rand := AvontuurBuilder.breed(s0)
		var uit := absf(z) - rand
		if uit > -0.05 and uit < PLANK_L:
			var y0 := AvontuurBuilder.reling(s0) + 0.03
			return lerpf(y0, MaasgroepSite.JETTY_H + 0.03 - mode.ship.heave, clampf(uit / PLANK_L, 0.0, 1.0))
	if absf(x) > L * 0.5:
		return NAN
	var s := AvontuurBuilder.s_van(x)
	var br := AvontuurBuilder.breed(s)
	var az := absf(z)
	if az > br:
		return NAN
	if az > br - 0.11:
		return AvontuurBuilder.reling(s) + 0.03          # de reling: je stapt eroverheen
	# stuurhut
	if _in_hut(x, z):
		return _hut(x, z)
	# lange roef en roef achter: te hoog om op te stappen
	if x > AvontuurBuilder.ROEF[0] and x < AvontuurBuilder.ROEF[1] and az < AvontuurBuilder.ROEF_B + 0.06:
		return AvontuurBuilder.ROEF_TOP + 0.09 * (1.0 - pow(z / 1.78, 2.0))
	if x > AvontuurBuilder.ACHTER[0] and x < AvontuurBuilder.ACHTER[1]:
		var f := clampf((AvontuurBuilder.ACHTER[1] - x) / (AvontuurBuilder.ACHTER[1] - AvontuurBuilder.ACHTER[0]), 0.0, 1.0)
		if az < AvontuurBuilder._achter_b(f) + 0.04:
			return AvontuurBuilder.ACHTER_TOP + 0.07
	var d := AvontuurBuilder.dek(s)
	# rode beugel voor de hut, uitlaten, mast, luik en ankerlier
	if absf(x - (AvontuurStuurhut.X1 + 0.42)) < 0.06 and z > -1.48 and z < 1.21:
		return 2.0
	if absf(x - (AvontuurStuurhut.X1 + 0.34)) < 0.14 and az > 1.22 and az < 1.72 and z > 0.0:
		return WAND
	if Vector2(x - 7.13, z).length() < 0.16:
		return WAND
	if x > 8.18 and x < 9.30 and az < 0.58:
		return AvontuurBuilder.dek(AvontuurBuilder.s_van(8.74)) + 0.11
	if x > 10.85 and x < 11.72 and az > 0.65 and az < 1.45:
		return d + 0.09
	if x > 11.20 and x < 12.15 and az < 0.52:
		return d + 0.65
	return d


## In de stuurhut: vloer, wanden met de deuren, stuurstand, lessenaar en het marifoonkastje.
func _hut(x: float, z: float) -> float:
	const B := AvontuurStuurhut.B
	const V := AvontuurStuurhut.VLOER
	var muur := WAND if mode.hut_f < 0.99 else AvontuurStuurhut.RAAM_Y
	var az := absf(z)
	if az > B - 0.06:
		var kant := 0 if z < 0.0 else 1
		if x > AvontuurStuurhut.DEUR_X[0] + 0.04 and x < AvontuurStuurhut.DEUR_X[1] - 0.04 and deur_f[kant] > 0.85:
			return V + 0.04                                   # drempel van de open deur
		return muur
	if x < AvontuurStuurhut.X0 + 0.06 or x > AvontuurStuurhut.X1 - 0.06:
		return muur
	if x > -5.97 and z > -0.64 and z < 0.32:
		return WAND                                           # stuurstand
	if x > -5.95 and z > 0.46:
		return WAND                                           # lessenaar met het meterpaneel
	if x > -6.22 and x < -5.97 and az < 0.52:
		return WAND                                           # het stuurwiel zelf
	if x > -7.68 and x < -6.80 and z < -B + 0.50:
		return WAND                                           # marifoonkastje
	return V


## Waar sta je op (x, z) met je voeten op `voet` (scheepsassen)? NAN = niets binnen bereik (dan beslist de wal/het water).
func _vloer_lok(x: float, z: float, voet: float, stap: float) -> float:
	var h := top(x, z)
	if is_nan(h) or h > voet + stap:
		return NAN
	return h


# ------------------------------------------------------------------ haken voor Walker (zoals ThorMode)
func _dichtbij(x: float, z: float) -> bool:
	return Vector2(x - mode.ship.pos.x, z - mode.ship.pos.z).length_squared() < 16.0 * 16.0


## Vloer van de Avontuur op wereldplek (x, z) voor iemand met zijn voeten op hoogte y: wereldhoogte of NAN.
func dek_op(x: float, z: float, y: float, zwemt: bool) -> float:
	if not _dichtbij(x, z):
		return NAN
	var l := _naar_lokaal(Vector3(x, y, z))
	var h := _vloer_lok(l.x, l.z, l.y, STAP_ZWEM if zwemt else STAP)
	return NAN if is_nan(h) else (_xf() * Vector3(l.x, h, l.z)).y


## Mag je van p naar (x, z)? Niet door de romp, de reling op van onder water, wanden, roefen of de stuurstand.
func mag(p: Vector3, x: float, z: float, zwemt: bool) -> bool:
	if not _dichtbij(x, z):
		return true
	var van := _naar_lokaal(p)
	var naar := _naar_lokaal(Vector3(x, p.y, z))
	var stap := STAP_ZWEM if zwemt else STAP
	var d := Vector2(naar.x - van.x, naar.z - van.z)
	var voor := d.normalized() * LIJF if d.length_squared() > 1e-10 else Vector2.ZERO
	var op_dek := _binnen_reling(van.x, van.z)
	# schuin langs een wand kijkt `voor` er bijna langs: blijf er ook dwars een klein stukje vanaf. Precies op de rand van de
	# wand ben je anders door afronding opeens niet meer aan boord.
	var dwars := Vector2(naar.x, naar.z) + Vector2(signf(d.x) if absf(d.x) > 1e-4 else 0.0, signf(d.y) if absf(d.y) > 1e-4 else 0.0) * RAND
	for q: Vector2 in [Vector2(naar.x, naar.z), Vector2(naar.x, naar.z) + voor, dwars]:
		var h := top(q.x, q.y)
		if not is_nan(h) and h > van.y + stap:
			return false
		# over de reling stap je niet zomaar overboord: alleen met een sprong, of bij de loopplank
		if op_dek and not _binnen_reling(q.x, q.y) and not _bij_plank(q.x, q.y) and van.y < h + 0.3:
			return false
	return true


func _binnen_reling(x: float, z: float) -> bool:
	return absf(x) < AvontuurBuilder.LEN * 0.5 and absf(z) < AvontuurBuilder.breed(AvontuurBuilder.s_van(x)) - 0.11


func _bij_plank(x: float, z: float) -> bool:
	return plank_uit and x > PLANK_X[0] + 0.05 and x < PLANK_X[1] - 0.05 and z * plank_zij > 0.0


## Tegen een wand: schuif erlangs, in de richtingen van het schip.
func schuif(p: Vector3, x: float, z: float, zwemt: bool) -> Vector2:
	var d := Vector2(x - p.x, z - p.z)
	for as3: Vector3 in [mode.ship.forward(), mode.ship.starboard()]:
		var a := Vector2(as3.x, as3.z)
		var q := Vector2(p.x, p.z) + a * d.dot(a)
		if absf(d.dot(a)) > 1e-5 and mag(p, q.x, q.y, zwemt):
			return q
	return Vector2(p.x, p.z)


## Vóór het lopen: neem de zeiler mee met het schip.
func draag(w: Walker) -> void:
	if aan_boord:
		w.p = _xf() * _lok
		w.hdg -= mode.ship.yaw - _yaw0
		mode.main.cam_yaw += mode.ship.yaw - _yaw0
	_yaw0 = mode.ship.yaw


## Na het lopen: onthoud waar hij op het schip staat.
func onthoud(w: Walker) -> void:
	aan_boord = false
	if w.swim or not w.on_foot:
		return
	var l := _naar_lokaal(w.p)
	var h := top(l.x, l.z)
	if not is_nan(h) and h < WAND - 1.0 and absf(l.y - h) < 1.0:
		# niet op de loopplank zelf (die hoort bij de steiger)
		var s := AvontuurBuilder.s_van(l.x)
		if absf(l.z) <= AvontuurBuilder.breed(s):
			aan_boord = true
			_lok = l


# ------------------------------------------------------------------ deuren en het stuurwiel
func bij_wiel() -> bool:
	return binnen() and Vector2(_lok.x - STUURPLEK.x, _lok.z - STUURPLEK.z).length() < WIEL_R


## Bij welke deur sta je (0 = bakboord, 1 = stuurboord, -1 = geen)? Van binnen en van buiten.
func bij_deur() -> int:
	if not aan_boord:
		return -1
	var mid_x := (float(AvontuurStuurhut.DEUR_X[0]) + float(AvontuurStuurhut.DEUR_X[1])) * 0.5
	for k in 2:
		var zij := -1.0 if k == 0 else 1.0
		if Vector2(_lok.x - mid_x, _lok.z - zij * AvontuurStuurhut.B).length() < DEUR_R:
			return k
	return -1


func deur_wissel(k: int) -> void:
	deur_open[k] = not deur_open[k]


func update(dt: float) -> void:
	for k in 2:
		deur_f[k] = move_toward(deur_f[k], 1.0 if deur_open[k] else 0.0, dt / 0.9)


## Aanwijzing voor InteractPrompts ({} = niets).
func aanwijzing() -> Dictionary:
	var xf: Transform3D = mode.node.global_transform
	if not aan_boord:
		return {}
	if bij_wiel():
		return {"key": "Enter", "text": "Stuurwiel pakken", "pos": xf * (AvontuurStuurhut.WIEL + Vector3(0.05, 0.6, 0)), "act": Callable()}
	# bij een bolder met een landvast: E = los of vast
	var lj := mode.lijnen
	if lj != null:
		for i in AvontuurLijnen.LIJNEN.size():
			var b := AvontuurLijnen._bolder3(i)
			if Vector2(_lok.x - b.x, _lok.z - b.z).length() < 0.9:
				var nm := lj.naam(i).capitalize()
				return {"key": "E", "text": ("%s losgooien" if lj.vast[i] else "%s vastmaken") % nm, "pos": lj.bolder_wereld(i) + Vector3(0, 0.9, 0), "act": mode.lijn_wissel.bind(i)}
	var k := bij_deur()
	if k >= 0:
		var zij := -1.0 if k == 0 else 1.0
		var mid_x := (float(AvontuurStuurhut.DEUR_X[0]) + float(AvontuurStuurhut.DEUR_X[1])) * 0.5
		return {"key": "E", "text": "Deur sluiten" if deur_open[k] else "Deur openen", "pos": xf * Vector3(mid_x, 2.5, zij * AvontuurStuurhut.B), "act": deur_wissel.bind(k)}
	return {}


## Na het loslaten van het stuurwiel: je staat achter het wiel.
func op_stuurplek() -> void:
	sta_op(STUURPLEK)


func sta_op(lok: Vector3) -> void:
	_lok = lok
	_yaw0 = mode.ship.yaw
	aan_boord = true
