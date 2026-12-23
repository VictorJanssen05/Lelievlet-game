class_name MensZit
extends RefCounted
## Waar en hoe een bemanningslid in de lelievlet zit, en hoe hij van plek naar plek gaat.
## De fysica rekent met een vloeiende gewichtsplaats (HullHydrostatics.crew_positions). Een mens kan alleen ergens op
## zitten: achterdek, doften, boord of voordek. Hier kiezen we de plek die het dichtst bij dat gewicht ligt.
## Van links naar rechts schuift hij over zijn doft, van voor naar achter stapt hij over de doften heen.
## Alles in bootruimte (+X boeg, +Y op, +Z stuurboord). Verandert niets aan de fysica.

## Hoogtes gemeten aan het 3D-model van de vlet (data/lelievlet.json).
const DEK_ACHTER := -1.45          # voorrand van het achterdek
const DEK_VOOR := 1.27             # achterrand van het voordek
const DOFTEN := [Vector2(-0.68, -0.47), Vector2(0.31, 0.51)]
const DOFT_Y := 0.38
const ZIT_HOOGTE := 0.113          # heupgewricht boven het hout waar je op zit

## x = heup, z = grootste afstand uit het midden, voet = hoe ver de voeten voor de heup staan, draai = naar binnen gekeerd
const PLEKKEN := [
	{"x": -1.98, "z": 0.34, "voet": 0.40, "draai": 0.45},      # helemaal achter: voeten op het dek
	{"x": -1.58, "z": 0.46, "voet": 0.44, "draai": 0.62},      # voorrand achterdek: voeten op de vloer
	{"x": -0.60, "z": 0.60, "voet": 0.44, "draai": 0.12},      # middelste doft
	{"x": 0.39, "z": 0.62, "voet": 0.44, "draai": 0.12},       # voorste doft
	{"x": 1.66, "z": 0.40, "voet": 0.40, "draai": 0.12},       # verder naar voren gaat niet: zitten op het voordek
]
const LOOP := 1.0                  # m/s over de doften
const SCHUIF := 0.95               # m/s van boord naar boord

var plek := -1
var binnen := 0.0                  # m naar binnen, als er al iemand op deze plek zit
var heup := Vector3.ZERO
var kant := 1.0                    # -1 = bakboord, 1 = stuurboord
var duik := 0.0
var hang := 0.0
var _draai := 0.0
var _voet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _van: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _stap := [1.0, 1.0]            # 0..1 = onderweg, 1 = staat
var _om := Vector3.UP              # waar het bovenlijf rechtop vindt (loopt iets achter: traagheid)
var _t := -1e9
var _hand := -1
var _schoot := 0.0
var _trek := 0.0
var _loopt := false
var _zaad := randf() * 10.0


## Bovenkant van het hout onder (x, z).
static func vloer(x: float, z: float) -> float:
	var az := absf(z)
	if x < DEK_ACHTER:
		return 0.30 - (x + 1.5) * 0.15 + (0.4 - az) * 0.08
	if x > DEK_VOOR:
		return 0.31 + (x - 1.4) * 0.055 + (0.4 - az) * 0.08
	for d: Vector2 in DOFTEN:
		if x > d.x and x < d.y:
			return DOFT_Y
	if az < 0.10 and x > 0.15 and x < 0.88:
		return 0.21                # zwaardkast
	return -0.09 - 0.022 * (x + 0.8) + maxf(0.0, az - 0.60) * 1.0


## Verdeelt de bemanning: iedereen de dichtstbijzijnde vrije plek; met zijn tweeën op een doft schuift de tweede op.
static func verdeel(zitters: Array, xs: Array) -> void:
	var bezet := {}
	for i in zitters.size():
		var z: MensZit = zitters[i]
		var best := -1
		var kost := INF
		for p in PLEKKEN.size():
			var k := absf(float(PLEKKEN[p]["x"]) - float(xs[i])) + 0.55 * int(bezet.get(p, 0))
			if p == z.plek:
				k -= 0.12          # niet heen en weer blijven stappen
			if int(bezet.get(p, 0)) >= (2 if p in [2, 3] else 1):
				continue
			if k < kost:
				kost = k
				best = p
		z.plek = best
		z.binnen = 0.52 * int(bezet.get(best, 0))
		bezet[best] = int(bezet.get(best, 0)) + 1


## De hand aan de kant van de helmstok (0 = links, 1 = rechts); wisselt pas als hij er voorbij is.
func stuurhand(tip: Vector3) -> int:
	var opzij := tip.z - (heup.z if heup != Vector3.ZERO else kant * 0.4)
	if absf(opzij) > 0.10 or _hand < 0:
		_hand = 1 if opzij > 0.0 else 0
	return _hand


## Waar hij de helmstok vastpakt: bij het eind, of verder naar het roer als dat dichterbij is.
func greep_op(tip: Vector3, kop: Vector3) -> Vector3:
	var langs := (kop - tip)
	var l := langs.length()
	if l < 0.1:
		return tip
	langs /= l
	var schouder := heup + Vector3(-0.10, 0.45, signf(tip.z - heup.z) * 0.14)
	return tip + langs * clampf((schouder - tip).dot(langs), 0.0, minf(0.55, l * 0.65))


## Waar de vrije hand de schoot vasthoudt: voor je buik; bij aantrekken of vieren gaat hij heen en weer.
func schoot_hand(hand: int, lengte: float, dt: float, t: float) -> Vector3:
	var snel := (_schoot - lengte) / maxf(dt, 0.001) if _schoot > 0.0 and dt > 0.0 and dt < 0.1 else 0.0
	_schoot = lengte
	_trek = lerpf(_trek, clampf(absf(snel) * 2.0, 0.0, 1.0), 1.0 - exp(-dt * 5.0))
	var sg := -1.0 if hand == 0 else 1.0
	var p := Vector3(0.36 + 0.13 * _trek * sin(t * 7.0), 0.20 + 0.10 * duik * -1.0 + 0.05 * _trek * cos(t * 7.0), sg * 0.09)
	return heup + Basis(Vector3.UP, _draai) * p


func vorige_t() -> float:
	return _t


func loopt_nu() -> bool:
	return _loopt


## Een beeldje. kant_wil = -1..1 uit de fysica; op = "omhoog" in bootruimte; giek = vector van mast naar nok (nul = geen
## zeil); stok = eind van de
## helmstok (nul = geen); grijp = punten voor de handen {hand: punt}, anders op de knieen. Geeft de Sailor en zijn Mens hun houding.
func werk_bij(s: Sailor, model: ModelData, t: float, kant_wil: float, op: Vector3, giek_van: Vector3, giek: Vector3, stuurman: bool, stok: Vector3, grijp: Dictionary) -> void:
	var dt := t - _t
	_t = t
	var nieuw := dt < 0.0 or dt > 0.6
	dt = clampf(dt, 0.0, 0.1)
	# Pas oversteken als het gewicht echt naar de andere kant wil, en nooit midden in de boot blijven hangen
	if nieuw:
		kant = -1.0 if kant_wil < 0.0 else 1.0
	elif kant_wil * kant < -0.22:
		kant = -kant
	var pl: Dictionary = PLEKKEN[plek]
	var helling := absf(atan2(op.z, op.y))
	var aan_boord_kant := heup.z * kant > float(pl["z"]) * 0.7 - binnen
	var wil_hang := smoothstep(deg_to_rad(7.0), deg_to_rad(15.0), helling) if aan_boord_kant and binnen == 0.0 else 0.0
	if op.z * kant < 0.0:
		wil_hang = 0.0             # hij zit aan de lage kant: niet naar buiten hangen
	hang = wil_hang if nieuw else move_toward(hang, wil_hang, dt * 1.2)
	var doel := Vector3(pl["x"], 0.0, 0.0)
	var z_max: float = float(pl["z"]) - binnen
	doel.z = kant * z_max * (lerpf(0.72, 1.0, clampf(absf(kant_wil) * 2.0, 0.0, 1.0)))
	doel.y = vloer(doel.x, doel.z) + ZIT_HOOGTE
	if stuurman and stok != Vector3.ZERO:      # helmstok ver van je af: een stukje naar binnen schuiven
		doel.z = lerpf(doel.z, clampf(doel.z, stok.z - 0.42, stok.z + 0.42), 0.6)
	var op_boord := hang if plek in [2, 3] else 0.0
	if op_boord > 0.0:             # op het boord, tussen de doften, voeten op de vloer
		var x_b := doel.x + 0.30
		var tt := clampf((x_b - model.xs) / model.hl, 0.04, 0.96)
		var boord := Vector3(x_b, model.hull_ys(tt) + ZIT_HOOGTE - 0.01, kant * (model.hull_hb(tt) - 0.05))
		doel = doel.lerp(boord, op_boord)

	# Heupen: eerst opstaan, dan lopen, dan zitten
	var loopt := false
	if nieuw or heup == Vector3.ZERO:
		heup = doel
	else:
		var weg := doel.x - heup.x
		loopt = absf(weg) > 0.07 and op_boord <= 0.0 or absf(weg) > 0.34
		if loopt:
			var hier := vloer(heup.x + signf(weg) * 0.12, heup.z)
			var y_loop := maxf(0.66, hier + 0.52)
			heup.y = move_toward(heup.y, y_loop, dt * 1.1)
			var vrij := clampf((heup.y - maxf(vloer(heup.x, heup.z), hier) - ZIT_HOOGTE + 0.02) / 0.10, 0.0, 1.0)
			heup.x = move_toward(heup.x, doel.x, dt * LOOP * vrij)
			heup.z = move_toward(heup.z, clampf(heup.z, -0.42, 0.42), dt * 0.6)
		else:
			heup.x = move_toward(heup.x, doel.x, dt * 0.5)
			var opzij := doel.z - heup.z
			heup.z = move_toward(heup.z, doel.z, dt * SCHUIF * (0.35 + 0.65 * minf(1.0, absf(opzij) / 0.25)))
			var bult := 0.035 * (1.0 - duik) * minf(1.0, absf(opzij) / 0.2)      # even van de doft af bij het schuiven
			heup.y = move_toward(heup.y, doel.y + bult, dt * 0.9)

	_loopt = loopt

	# Bukken als de giek boven je hoofd langs komt
	var wil_duik := 0.0
	if giek.length() > 0.1 and heup.x < giek_van.x - 0.15:
		var f := clampf((heup.x - giek_van.x) / minf(giek.x, -0.05), 0.0, 1.05)
		var gp := giek_van + giek * f
		var top := heup.y + 0.88
		if gp.y < top + 0.05 and f <= 1.0:
			wil_duik = (1.0 - smoothstep(0.42, 0.85, absf(gp.z - heup.z))) * clampf((top + 0.12 - gp.y) / 0.22, 0.0, 1.0)
	if loopt:
		wil_duik = maxf(wil_duik, 0.30)
	duik = wil_duik if nieuw else move_toward(duik, wil_duik, dt * 4.0)

	var wil_draai := float(pl["draai"]) * clampf(heup.z / maxf(0.2, z_max), -1.0, 1.0)
	if op_boord > 0.0:
		wil_draai = lerpf(wil_draai, kant * 1.10, op_boord)
	if loopt:
		wil_draai = 0.0 if doel.x > heup.x else kant * 2.4
	_draai = wil_draai if nieuw else lerpf(_draai, wil_draai, 1.0 - exp(-dt * 6.0))
	s.position = Vector3(heup.x, heup.y - Sailor.HIP_H, heup.z)
	s.rotation = Vector3(0.0, _draai, 0.0)
	_om = op if nieuw else _om.lerp(op, 1.0 - exp(-dt * 5.0)).normalized()
	_houding(s, t, dt, nieuw, loopt, stuurman, grijp, float(pl["voet"]))


func _houding(s: Sailor, t: float, dt: float, nieuw: bool, loopt: bool, stuurman: bool, grijp: Dictionary, voet_x: float) -> void:
	var m := s.mens
	var naar_s := s.transform.affine_inverse()
	var recht := Basis(Vector3.UP, _draai)
	# Bovenlijf blijft grotendeels rechtop als de boot helt, en hangt naar buiten bij het uithangen
	var om_sk := (Mens.NAAR_SAILOR.inverse() * (naar_s.basis * _om)).normalized()
	var over := Basis(Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, om_sk), 0.75 * (1.0 - duik)))
	var adem := 0.012 * sin(t * 1.6 + _zaad)
	var rug := 0.10 + adem - hang * (0.42 if not stuurman else 0.0) + duik * 1.30
	if stuurman and hang > 0.0:    # de stuurman blijft bij de helmstok, alleen zijn bovenlijf gaat naar buiten
		var buiten := Mens.NAAR_SAILOR.inverse() * (naar_s.basis * Vector3(0.0, 0.0, kant))
		over = Basis(Vector3.UP.cross(buiten).normalized(), 0.10 * hang) * over
	var kijk := -_draai * 0.75 + 0.16 * sin(t * 0.42 + _zaad) + 0.05 * sin(t * 1.1 + _zaad)
	var zeil := smoothstep(0.7, 1.0, sin(t * 0.57 + _zaad)) * (1.0 - duik)      # af en toe even naar het zeil
	var bekken := Basis(Vector3.RIGHT, -0.10 + 0.50 * duik)
	var plaats := Vector3(0.0, Sailor.HIP_H, 0.0)
	m.begin(plaats, bekken)
	m.romp(rug, over, clampf(kijk, -0.9, 0.9), 0.05 + 0.75 * duik - 0.22 * zeil)
	# Kan de hand niet bij de helmstok, dan leunt het bovenlijf er een stukje naartoe
	if grijp.has(_hand) and stuurman:
		var leun := 0.0
		for poging in 4:
			var v: Vector3 = naar_s * (grijp[_hand] as Vector3) - m.schouder(_hand)
			var te_ver := v.length() - m.arm_lengte() + 0.02
			if te_ver <= 0.0 or leun >= 0.75:
				break
			var r := Mens.NAAR_SAILOR.inverse() * Vector3(v.x, 0.0, v.z).normalized()
			var erbij := minf(0.75 - leun, te_ver / 0.32)
			leun += erbij
			over = Basis(Vector3.UP.cross(r).normalized(), erbij) * over
			m.romp(rug + 0.9 * duik * leun, over, clampf(kijk, -0.9, 0.9), 0.05 + 0.95 * duik - 0.22 * zeil)      # onder de giek dieper voorover

	# Voeten: blijven staan tot ze te ver van hun plek zijn, dan een stap (over de doft heen)
	for i in 2:
		var sg := -1.0 if i == 0 else 1.0
		var voor := voet_x + (0.05 if i == 1 else 0.0)
		if loopt:
			voor = 0.20
		var wil := heup + recht * Vector3(voor, 0.0, sg * (0.13 if not loopt else 0.10))
		wil.z = clampf(wil.z, -0.52, 0.52)
		wil.y = 0.0
		var ver := Vector2(_voet[i].x - wil.x, _voet[i].z - wil.z).length()
		if nieuw:
			_voet[i] = wil
			_stap[i] = 1.0
		elif _stap[i] >= 1.0 and _stap[1 - i] >= 0.75 and ver > (0.26 if loopt else 0.10):
			_van[i] = _voet[i]
			_stap[i] = 0.0
		var p := _voet[i]
		var y := 0.0
		if _stap[i] < 1.0:
			_stap[i] = minf(1.0, _stap[i] + dt / (0.30 if loopt else 0.36))
			var f: float = smoothstep(0.0, 1.0, _stap[i])
			p = _van[i].lerp(wil, f)
			_voet[i] = p
			var hoog := maxf(vloer(_van[i].x, _van[i].z), vloer(wil.x, wil.z))
			for q in 5:
				var tus := _van[i].lerp(wil, q / 4.0)
				hoog = maxf(hoog, vloer(tus.x, tus.z))
			y = lerpf(vloer(_van[i].x, _van[i].z), vloer(wil.x, wil.z), f)
			y = maxf(y, lerpf(y, hoog + 0.06, sin(PI * f)))
			for dx: float in [-0.08, 0.0, 0.13]:      # de hele schoen boven de rand houden
				y = maxf(y, vloer(p.x + dx, p.z))
			y += 0.03 * sin(PI * f)
		else:
			y = vloer(p.x, p.z)
		m.voet(i, naar_s * Vector3(p.x, y + Mens.ENKEL, p.z), Vector3(1.0, 0.0, sg * 0.18))
	# Handen
	for i in 2:
		if grijp.has(i):
			m.hand(i, naar_s * (grijp[i] as Vector3), 1.0)
		else:
			m.hand(i, m.knie(i).lerp(m.heupgewricht(i), 0.28) + Vector3(0.0, 0.075, 0.0), 0.0)
