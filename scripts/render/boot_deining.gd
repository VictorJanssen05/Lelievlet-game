class_name BootDeining
extends RefCounted
## Afgemeerde boten en AI-boten schommelen op de golven van langsvarende boten: op en neer, rollen en stampen. Alleen
## beeld: de botsing van een afgemeerde boot verandert er niet van. Boten met echte fysica (jouw vlet, de RIB, de Thor,
## medespelers) voelen dezelfde golven via GolfSporen.
##
## Vijf keer per seconde rekent een andere kern voor de boten in de buurt van een spoor uit hoe hoog het water 0,4 s later staat
## bij boeg, hek, bakboord en stuurboord. Elke boot is een gedempte veer die dat volgt. Daarom rolt hij nog even door als de golven
## voorbij zijn. Ligt er geen spoor in de buurt, dan kost het niets.

const MAX := 24                      # zoveel boten tegelijk
const ZICHT := 160.0                 # m van de camera, verder weg zie je het niet
const ROL_MAX := 0.24                # rad
const STAMP_MAX := 0.12
const RUST := 0.0015                 # m en rad: kleiner is stil
const STIJL := GolfSporen.DRUK_ELKE

## Een boot die mee kan doen. zet(verplaatsing) zet hem in beeld; de verplaatsing is in de assen van de boot
## (+X = boeg), behalve de hoogte: die is recht omhoog.
class Boot extends RefCounted:
	var id := ""
	var p := Vector2.ZERO
	var vaart := Vector2.ZERO
	var yaw := 0.0
	var lengte := 5.7
	var breed := 2.0
	var zet: Callable
	# stand: hoogte, rol, stamp
	var h := Vector3.ZERO
	var hv := Vector3.ZERO
	var van := Vector3.ZERO          # wat het water doet: vorige en volgende waarde
	var naar := Vector3.ZERO
	var actief := false
	var weg := false                 # niet meer gemeld

	func stap(doel: Vector3, dt: float) -> void:
		# eigen slingertijd: een smalle boot rolt sneller dan een brede
		var w := Vector3(TAU / (1.1 + 0.05 * lengte), TAU / (1.1 + 0.45 * breed), TAU / (1.0 + 0.06 * lengte))
		var demp := Vector3(0.35, 0.09, 0.30)
		var over := dt
		while over > 1e-5:
			var s := minf(over, 1.0 / 60.0)
			hv += (w * w * (doel - h) - 2.0 * demp * w * hv) * s
			h += hv * s
			over -= s

	func stil() -> bool:
		return maxf(h.abs()[h.abs().max_axis_index()], hv.abs()[hv.abs().max_axis_index()] * 0.3) < RUST \
			and van == Vector3.ZERO and naar == Vector3.ZERO

	func kantel() -> Basis:
		return Basis(Vector3.BACK, STAMP_MAX * tanh(h.z / STAMP_MAX)) * Basis(Vector3.RIGHT, ROL_MAX * tanh(h.y / ROL_MAX))


## Wat de andere kern nodig heeft van één spoor: een kopie, want het echte spoor schrijft intussen door.
class Kopie extends RefCounted:
	var id := ""
	var nr: PackedInt32Array
	var x: PackedFloat32Array
	var z: PackedFloat32Array
	var v: PackedFloat32Array
	var snel: PackedByteArray
	var kuil := 0.0
	var hier := Vector2.ZERO

	func _init(naam: String, s: GolfSporen.Spoor) -> void:
		id = naam
		nr = s.nr.duplicate(); x = s.x.duplicate(); z = s.z.duplicate(); v = s.buiten.duplicate()
		snel = s.snel.duplicate()
		kuil = s.kuil
		var st := s.stand[posmod(s.laatst, GolfSporen.HOUD)]
		hier = Vector2(st.x, st.y)


var lake: LakeData = null
var vast: Array[Boot] = []            # boten op een vaste plek
var los := {}                        # id -> Boot die kan bewegen of verdwijnen
var _bezig: Array[Boot] = []         # schommelt nu
var _taak := -1
var _uit := {}                       # Boot -> Vector3, van de andere kern
var _slag := -1
var _t := 0.0                        # tijd sinds de laatste slag


## Meld een boot aan die blijft liggen.
func meld_vast(id: String, xf: Transform3D, lengte: float, breed: float, zet: Callable) -> void:
	var b := _nieuw(id, lengte, breed, zet)
	_plek(b, xf, Vector2.ZERO)
	vast.append(b)


## Elk beeldje voor een boot die kan bewegen. Wie niet meer gemeld wordt, valt af.
func meld(id: String, xf: Transform3D, vaart: Vector2, lengte: float, breed: float, zet: Callable) -> void:
	var b: Boot = los.get(id)
	if b == null:
		b = _nieuw(id, lengte, breed, zet)
		los[id] = b
	b.zet = zet
	_plek(b, xf, vaart)
	b.set_meta("gezien", true)


func _nieuw(id: String, lengte: float, breed: float, zet: Callable) -> Boot:
	var b := Boot.new()
	b.id = id
	b.lengte = lengte
	b.breed = breed
	b.zet = zet
	return b


func _plek(b: Boot, xf: Transform3D, vaart: Vector2) -> void:
	b.p = Vector2(xf.origin.x, xf.origin.z)
	b.yaw = atan2(-xf.basis.x.z, xf.basis.x.x)
	b.vaart = vaart


## Elk beeldje, nadat de boten op hun gewone plek staan en voordat het water getekend wordt.
func update(dt: float, golven: GolfSporen, tik: int, oog: Vector3) -> void:
	for id: String in los.keys():
		var b: Boot = los[id]
		if b.has_meta("gezien"):
			b.remove_meta("gezien")
		else:
			b.weg = true
			los.erase(id)
			_bezig.erase(b)
	_t += dt
	var slag := tik / STIJL
	if slag != _slag:
		if _taak >= 0 and not WorkerThreadPool.is_task_completed(_taak):
			pass      # nog niet af: de boten volgen zolang de laatste waarde
		else:
			_haal_op()
			_slag = slag
			_begin(golven, slag, Vector2(oog.x, oog.z))
	var f := clampf(_t / GolfSporen.DT, 0.0, 1.0)
	for i in range(_bezig.size() - 1, -1, -1):
		var b := _bezig[i]
		b.stap(b.van.lerp(b.naar, f), dt)
		if b.stil():
			b.h = Vector3.ZERO
			b.hv = Vector3.ZERO
			b.actief = false
			_bezig.remove_at(i)
		b.zet.call(b.h.x, b.kantel() if b.actief else Basis.IDENTITY)


func _haal_op() -> void:
	if _taak >= 0:
		WorkerThreadPool.wait_for_task_completion(_taak)
		_taak = -1
	_t = 0.0
	for b in _bezig:
		b.van = b.naar
		b.naar = Vector3.ZERO
	for b: Boot in _uit:
		b.naar = _uit[b]
		if not b.actief and not b.weg:
			b.actief = true
			_bezig.append(b)
	_uit = {}


func _begin(golven: GolfSporen, slag: int, oog: Vector2) -> void:
	var sporen: Array[Kopie] = []
	for id: String in golven.sporen:
		var s: GolfSporen.Spoor = golven.sporen[id]
		if slag - s.laatst < 50:
			var k := Kopie.new(id, s)
			if k.hier.distance_to(oog) < ZICHT + GolfSporen.VER:
				sporen.append(k)
	if sporen.is_empty():
		return
	var boten: Array = vast + los.values()
	var plek := PackedVector3Array()      # stand van nu: de losse boten bewegen terwijl er gerekend wordt
	for b: Boot in boten:
		var q := b.p + b.vaart * (2.0 * GolfSporen.DT)
		plek.append(Vector3(q.x, q.y, b.yaw))
	if DisplayServer.get_name() == "headless":
		_reken(boten, plek, sporen, slag, oog)
	else:
		_taak = WorkerThreadPool.add_task(_reken.bind(boten, plek, sporen, slag, oog), false, "Schommelende boten")


## Op een andere kern: kies de boten bij een spoor en reken uit wat het water daar doet.
func _reken(boten: Array, plek: PackedVector3Array, sporen: Array[Kopie], slag: int, oog: Vector2) -> void:
	var kies: Array = []
	for i in boten.size():
		var p := Vector2(plek[i].x, plek[i].y)
		if p.distance_squared_to(oog) > ZICHT * ZICHT:
			continue
		var d := INF
		for s in sporen:
			if s.id != (boten[i] as Boot).id:
				d = minf(d, _afstand(s, slag, p))
		if d < GolfSporen.VER:
			kies.append([d, i])
	if kies.size() > MAX:
		kies.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		kies.resize(MAX)
	var uit := {}
	for k: Array in kies:
		var b: Boot = boten[k[1]]
		var w := _water(b, plek[k[1]], sporen, slag + 2)
		if w.abs()[w.abs().max_axis_index()] > 0.0004:
			uit[b] = w
	_uit = uit


## Afstand tot het spoor, op zo'n tien plekken langs de laatste 20 s.
func _afstand(s: Kopie, slag: int, p: Vector2) -> float:
	var d := INF
	for k in range(0, GolfSporen.HOUD, 8):
		var vak := posmod(slag - k, GolfSporen.HOUD)
		if s.nr[vak] == slag - k:
			var o := vak * GolfSporen.BRONNEN + 3
			d = minf(d, p.distance_squared_to(Vector2(s.x[o], s.z[o])))
	return sqrt(d)


## Hoogte, dwarshelling en langshelling van het water onder een boot, op klokslag n.
func _water(b: Boot, plek: Vector3, sporen: Array[Kopie], n: int) -> Vector3:
	var voor := Vector2(cos(plek.z), -sin(plek.z))
	var rechts := Vector2(-voor.y, voor.x)
	var p := Vector2(plek.x, plek.y)
	var a := b.lengte * 0.34
	var c := b.breed * 0.42
	var px := PackedVector2Array([p + voor * a, p - voor * a, p + rechts * c, p - rechts * c])
	var som := Vector4.ZERO
	for s in sporen:
		if s.id == b.id or (lake != null and _achter_land(s.hier, p)):
			continue
		var h := GolfSporen.hoogtes(s.nr, s.x, s.z, s.v, s.snel, n, p, px)
		if s.kuil > 0.0:
			for i in 4:
				if h[i] < 0.0:
					h[i] = -s.kuil * tanh(-h[i] / s.kuil)
		som += h
	return Vector3((som.x + som.y + som.z + som.w) * 0.25, (som.w - som.z) / (2.0 * c), (som.x - som.y) / (2.0 * a))


## Ligt er land tussen? Dan komen de golven er niet.
func _achter_land(van: Vector2, naar: Vector2) -> bool:
	for f: float in [0.25, 0.4, 0.55, 0.7]:
		var q := van.lerp(naar, f)
		if lake.land_sdf(q.x, q.y) > 2.5:
			return true
	return false


## Zet een los model: vanuit zijn gewone stand, die elk beeldje opnieuw bekend is of nooit verandert.
static func op_node(n: Node3D, gewoon: Transform3D) -> Callable:
	return func(hoog: float, kantel: Basis) -> void:
		if is_instance_valid(n):
			n.transform = Transform3D(gewoon.basis * kantel, gewoon.origin + Vector3(0.0, hoog, 0.0))


## Na een reset of een sprong in de tijd: alles weer stil.
func leeg() -> void:
	if _taak >= 0:
		WorkerThreadPool.wait_for_task_completion(_taak)
		_taak = -1
	_uit = {}
	_slag = -1
	for b in _bezig:
		b.h = Vector3.ZERO; b.hv = Vector3.ZERO; b.van = Vector3.ZERO; b.naar = Vector3.ZERO
		b.actief = false
		b.zet.call(0.0, Basis.IDENTITY)
	_bezig.clear()
