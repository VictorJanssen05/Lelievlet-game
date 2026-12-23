class_name MensZit
extends RefCounted
## Waar en hoe een bemanningslid in de lelievlet zit, en hoe hij van plek naar plek gaat.
## De fysica rekent met een vloeiende gewichtsplaats (HullHydrostatics.crew_positions). Een mens kan alleen ergens op
## zitten: achterdek, doften, boord of voordek. Hier kiezen we de plek die het dichtst bij dat gewicht ligt.
## Van links naar rechts schuift hij over zijn doft, van voor naar achter stapt hij over de doften heen.
## Regel aan boord (Victor): nooit staan op een doft of een dek. Voeten komen dus alleen op de vloer (VAKKEN); op het
## voordek gaat hij achterstevoren op de rand zitten. Wrikken is de uitzondering, dat staat in BoatBuilder._wrikker.
## Alles in bootruimte (+X boeg, +Y op, +Z stuurboord). Verandert niets aan de fysica.

## Hoogtes gemeten aan het 3D-model van de vlet (data/lelievlet.json).
const DEK_ACHTER := -1.45          # voorrand van het achterdek
const DEK_VOOR := 1.27             # achterrand van het voordek
const DOFTEN := [Vector2(-0.68, -0.47), Vector2(0.31, 0.51)]
const DOFT_Y := 0.38
const ZIT_HOOGTE := 0.113          # heupgewricht boven het hout waar je op zit

## x = heup, z = grootste afstand uit het midden, voet = hoe ver de voeten voor de heup staan, draai = naar binnen gekeerd
const PLEKKEN := [
	{"x": -1.58, "z": 0.46, "voet": 0.44, "draai": 0.62},      # voorrand achterdek: voeten op de vloer
	{"x": -0.60, "z": 0.60, "voet": 0.44, "draai": 0.12},      # middelste doft
	{"x": 0.39, "z": 0.62, "voet": 0.44, "draai": 0.12},       # voorste doft
	{"x": 1.41, "z": 0.36, "voet": 0.44, "draai": 2.75},       # voordek: op de rand, gezicht naar achter; verder gaat niet
]
const DOFT_PLEK := [1, 2]
const VOORDEK := 3
const VAKKEN := [Vector2(-1.36, -0.83), Vector2(-0.38, 0.16), Vector2(0.60, 1.12)]      # enkels: hele schoen op de vloer
const TWEEDE := 0.52                # m verder naar binnen: de tweede op dezelfde doft
const SPRONG := 1.02                # hier draait hij zich om voor hij op het voordek gaat zitten
const LOOP_Y := 0.66               # heupen bij het lopen; hoog genoeg om over een doft te stappen
const LOOP := 0.9                  # m/s over de doften
const SCHUIF := 0.95               # m/s van boord naar boord
const OVERPAK := 0.4               # s om een hand te verplaatsen (andere hand aan de helmstok, schoot loslaten)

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
var anderen: Array = []            # alle MensZit in deze boot
var _wacht := 0.0
var _keert := false
var _blijf := false
var _zaad := randf() * 10.0
var _greep := [0, 0]               # wat deze hand vasthoudt: 0 = niets, 1 = helmstok, 2 = schoot
var _pakt := [1.0, 1.0]            # 0..1 = hand onderweg naar iets anders, 1 = daar
var _palm: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # waar de hand was (bootruimte), en waar hij vandaan kwam
var _palm_van: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _leun := Quaternion.IDENTITY   # hoe hij naar de helmstok leunt
var _leun_van := Quaternion.IDENTITY
var _leun_hand := -1
var _leunt := 1.0                  # 0..1 = onderweg van de ene leunhouding naar de andere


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


## Vak op de vloer (0..2) waar x in ligt of het dichtst bij is.
static func vak(x: float) -> int:
	return 0 if x < -0.605 else (1 if x < 0.38 else 2)


static func op_vloer(x: float) -> float:
	var v: Vector2 = VAKKEN[vak(x)]
	return clampf(x, v.x, v.y)


## Verdeelt de bemanning over de plekken. zitters[0] is de roerganger, die blijft op het achterdek. De anderen houden
## hun volgorde van achter naar voren, dus niemand hoeft een ander voorbij te lopen. xs = waar de fysica ze hebben wil.
static func verdeel(zitters: Array, xs: Array) -> void:
	if zitters.is_empty():
		return
	(zitters[0] as MensZit).plek = 0
	(zitters[0] as MensZit).anderen = zitters
	var rij: Array = []
	var wens: Array = []
	for i in range(1, zitters.size()):
		var z: MensZit = zitters[i]
		z.anderen = zitters
		rij.append([z.heup.x if z.plek >= 0 else float(xs[i]), i])
		wens.append(float(xs[i]))
	rij.sort()
	wens.sort()
	var best: Array = []
	var kost := INF
	for a in range(1, 4):
		for b in range(a, 4):
			for c in range(b, 4):
				var keus: Array = [a, b, c].slice(0, rij.size())
				if keus.count(VOORDEK) > 1 or keus.count(1) > 2 or keus.count(2) > 2:
					continue
				var k := 0.0
				for n in keus.size():
					k += absf(float(PLEKKEN[keus[n]]["x"]) - float(wens[n]))
					if n > 0 and keus[n] == keus[n - 1]:
						k += 0.45
					if keus[n] == (zitters[rij[n][1]] as MensZit).plek:
						k -= 0.12          # niet heen en weer blijven stappen
				if k < kost - 1e-6:
					kost = k
					best = keus
	for n in rij.size():
		(zitters[rij[n][1]] as MensZit).plek = best[n]
	# Met zijn tweeën op een doft: wie het dichtst bij de hoge kant zit, zit buiten. Zo schuiven ze bij een overstag
	# achter elkaar aan naar de andere kant in plaats van door elkaar heen.
	for i in range(1, zitters.size()):
		var z: MensZit = zitters[i]
		var maat: MensZit = null
		for j in range(1, zitters.size()):
			if j != i and (zitters[j] as MensZit).plek == z.plek:
				maat = zitters[j]
				if j < i:
					break
		if maat == null:
			z.binnen = 0.0
		elif zitters.find(maat) > i:
			var voor := (z.heup.z - maat.heup.z) * z.kant
			var z_buiten := voor > 0.0 if absf(voor) > 0.05 or z.binnen == maat.binnen else z.binnen == 0.0
			if z.heup == Vector3.ZERO or maat.heup == Vector3.ZERO:
				z_buiten = true
			z.binnen = 0.0 if z_buiten else TWEEDE
			maat.binnen = TWEEDE if z_buiten else 0.0


## Loopt er iemand vlak voor me (richting = -1 of 1), of gaat er iemand naast me eerst? Dan wachten.
func _bezet_voor(richting: float, opzij: float) -> bool:
	for a: MensZit in anderen:
		if a == self or a.heup == Vector3.ZERO:
			continue
		var d := (a.heup.x - heup.x) * richting
		var weg_a := absf(float(PLEKKEN[a.plek]["x"]) - a.heup.x) > 0.3
		var eerst := d > 0.03 or (absf(d) <= 0.03 and anderen.find(a) < anderen.find(self))
		if eerst and d < 0.85 and absf(a.heup.z - heup.z) < opzij and (a._loopt or weg_a):
			return true
	return false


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
	var op_boord := hang if plek in DOFT_PLEK else 0.0
	if op_boord > 0.0:             # op het boord, tussen de doften, voeten op de vloer
		var x_b := doel.x + 0.30
		var tt := clampf((x_b - model.xs) / model.hl, 0.04, 0.96)
		var boord := Vector3(x_b, model.hull_ys(tt) + ZIT_HOOGTE - 0.01, kant * (model.hull_hb(tt) - 0.05))
		doel = doel.lerp(boord, op_boord)

	# Heupen: eerst opstaan, dan lopen, dan zitten
	var loopt := false
	_blijf = false
	if nieuw or heup == Vector3.ZERO:
		heup = doel
	else:
		var weg := doel.x - heup.x
		var keren := plek == VOORDEK and heup.y > doel.y + 0.12 and absf(_draai) < 2.0      # eerst omdraaien, dan pas zitten
		if plek == VOORDEK and weg > 0.0 and (keren or heup.x < SPRONG - 0.07):
			weg = SPRONG - heup.x
		loopt = keren or (absf(weg) > 0.07 and op_boord <= 0.0 and not (plek == VOORDEK and heup.x >= SPRONG - 0.07)) or absf(weg) > 0.45
		_keert = keren and absf(weg) <= 0.07
		if loopt and not _loopt and absf(weg) > 0.3 and _wacht < 8.0 and _bezet_voor(signf(weg), 0.75):
			loopt = false              # blijf zitten tot de ander voor je weg is
			_blijf = true
			_wacht += dt
			doel = Vector3(heup.x, vloer(heup.x, heup.z) + ZIT_HOOGTE, heup.z)
			op_boord = 0.0
		if loopt:
			heup.y = move_toward(heup.y, LOOP_Y, dt * 1.1)
			var los := clampf((heup.y - vloer(heup.x + signf(weg) * 0.12, heup.z) - ZIT_HOOGTE + 0.02) / 0.10, 0.0, 1.0)
			if signf(weg) * (heup.x - minf(_voet[0].x * signf(weg), _voet[1].x * signf(weg)) * signf(weg)) > 0.34:
				los = 0.0      # wachten tot de achterste voet bij is
			if absf(weg) > 0.07 and _wacht < 8.0 and _bezet_voor(signf(weg), 0.40):
				los = 0.0
				_wacht += dt
			elif los > 0.0:
				_wacht = maxf(0.0, _wacht - dt)
			heup.x = move_toward(heup.x, heup.x + weg, dt * LOOP * los)
			heup.z = move_toward(heup.z, (1.0 if heup.z >= 0.0 else -1.0) * clampf(absf(heup.z), 0.29, 0.42), dt * 0.6)      # naast de zwaardkast
		else:
			_wacht = 0.0 if absf(weg) <= 0.3 else _wacht
			heup.x = move_toward(heup.x, doel.x, dt * 0.5)
			var opzij := doel.z - heup.z
			var achter := maxf(absf(_voet[0].z - heup.z), absf(_voet[1].z - heup.z))      # niet sneller dan je voeten
			heup.z = move_toward(heup.z, doel.z, dt * SCHUIF * (1.0 - 0.7 * smoothstep(0.38, 0.55, achter)) * (0.35 + 0.65 * minf(1.0, absf(opzij) / 0.25)))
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
		wil_duik = maxf(wil_duik, 0.18)
	duik = wil_duik if nieuw else move_toward(duik, wil_duik, dt * 4.0)

	var wil_draai := float(pl["draai"]) * clampf(heup.z / maxf(0.2, z_max), -1.0, 1.0)
	if op_boord > 0.0:
		wil_draai = lerpf(wil_draai, kant * 1.10, op_boord)
	if loopt:
		wil_draai = 0.0 if doel.x > heup.x else kant * 2.4
	if _keert and loopt:
		wil_draai = signf(heup.z) * 2.6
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
		var recht_op := over
		var scheef := Quaternion.IDENTITY
		var leun := 0.0
		for poging in 4:
			var v: Vector3 = naar_s * (grijp[_hand] as Vector3) - m.schouder(_hand)
			var te_ver := v.length() - m.arm_lengte() + 0.02
			if te_ver <= 0.0 or leun >= 0.75:
				break
			var r := Mens.NAAR_SAILOR.inverse() * Vector3(v.x, 0.0, v.z).normalized()
			var erbij := minf(0.75 - leun, te_ver / 0.32)
			leun += erbij
			scheef = Quaternion(Vector3.UP.cross(r).normalized(), erbij) * scheef
			over = Basis(scheef) * recht_op
			m.romp(rug + 0.9 * duik * leun, over, clampf(kijk, -0.9, 0.9), 0.05 + 0.95 * duik - 0.22 * zeil)      # onder de giek dieper voorover
		# Wisselt hij van hand, dan komt zijn bovenlijf rustig mee in plaats van in één beeldje
		if _leun_hand != _hand and not nieuw:
			_leun_van = _leun
			_leunt = 0.0
		_leun_hand = _hand
		_leunt = 1.0 if nieuw else minf(1.0, _leunt + dt / OVERPAK)
		if _leunt < 1.0:
			scheef = _leun_van.slerp(scheef, smoothstep(0.0, 1.0, _leunt))
			m.romp(rug + 0.9 * duik * minf(0.75, scheef.get_angle()), Basis(scheef) * recht_op, clampf(kijk, -0.9, 0.9), 0.05 + 0.95 * duik - 0.22 * zeil)
		_leun = scheef

	# Voeten: blijven staan tot ze te ver van hun plek zijn, dan een stap (over de doft heen)
	for i in 2:
		var sg := -1.0 if i == 0 else 1.0
		var voor := voet_x + (0.05 if i == 1 else 0.0)
		if loopt:
			voor = 0.20
		var wil := heup + recht * Vector3(voor, 0.0, sg * (0.13 if not loopt else 0.10))
		wil.z = clampf(wil.z, -0.52, 0.52)
		# Alleen op de vloer, en niet verder dan het vak waar hij heen gaat
		var eind := vak(float(PLEKKEN[plek]["x"]) + (voet_x if plek != VOORDEK else -voet_x))
		var naar_voor := heup.x < float(PLEKKEN[plek]["x"])
		var v := vak(wil.x)
		if loopt and not _keert and wil.x != op_vloer(wil.x):      # boven een doft of dek: het vak aan de overkant
			v = vak(heup.x)
			var over_v := clampi(v + (1 if naar_voor else -1), 0, 2)
			var rand: float = (VAKKEN[over_v] as Vector2).x if naar_voor else (VAKKEN[over_v] as Vector2).y
			if absf(rand - heup.x) < 0.40:
				v = over_v
		v = mini(v, eind) if loopt and naar_voor else (maxi(v, eind) if loopt else eind)
		wil.x = clampf(wil.x, (VAKKEN[v] as Vector2).x, (VAKKEN[v] as Vector2).y)
		if wil.x > 0.02 and wil.x < 0.97 and absf(wil.z) < 0.17:      # niet op de zwaardkast
			wil.z = 0.17 if (wil.z if absf(wil.z) > 0.03 else sg) >= 0.0 else -0.17
		wil.y = 0.0
		if _blijf:
			wil = _voet[i]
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
	# Handen: pakt hij iets anders vast, dan gaat de hand er in een vloeiende beweging heen
	for i in 2:
		var vast := grijp.has(i)
		var wat := 0 if not vast else (1 if stuurman and i == _hand else 2)
		var p: Vector3 = naar_s * (grijp[i] as Vector3) if vast else m.knie(i).lerp(m.heupgewricht(i), 0.28) + Vector3(0.0, 0.075, 0.0)
		if nieuw:
			_pakt[i] = 1.0
		elif wat != _greep[i]:
			_palm_van[i] = _palm[i]
			_pakt[i] = 0.0
		_greep[i] = wat
		_pakt[i] = minf(1.0, _pakt[i] + dt / OVERPAK)
		var f := smoothstep(0.0, 1.0, _pakt[i])
		if f < 1.0:                # met een boog voor zijn buik langs: vlak langs de schouder zou de elleboog omklappen
			var midden := m.schouder(i) + Vector3(0.50, -0.35, 0.0)
			p = (naar_s * _palm_van[i]).lerp(midden, f).lerp(midden.lerp(p, f), f)
		_palm[i] = s.transform * p
		m.hand(i, p, f if vast else 1.0 - f, 1.0 if nieuw else 1.0 - exp(-dt * 12.0))
