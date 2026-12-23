class_name Kielzog
extends RefCounted
## De golf achter een varende boot. Voor elke boot is het golfpatroon bij elke vaart vooraf uitgerekend (data/kielzog.bin,
## tools/kielzog, uit eigengolf.m van Victor): de golven nemen de energie mee die de boot aan golfweerstand kwijt is, en breken
## als ze te steil worden. Zo'n patroon geldt voor een rechte koers. Hier ligt het langs de echte baan van de boot: elk stuk
## baan onthoudt richting en vaart van toen. In een bocht buigt het kielzog dus mee, en het loopt door als de boot stopt.
##
## Dezelfde som staat in shaders/kielzog.gdshader. Wat je ziet (BoatWaves) is wat andere boten voelen (GolfSporen) en waar de
## boten in de haven op schommelen (BootDeining).

const BIN := "res://data/kielzog.bin"
const JSON_ := "res://data/kielzog.json"
const VEEG := 4.0                 # 1/m: stukken baan die bijna even dichtbij liggen, tellen allemaal mee
const RAND_X := Vector2(-49.0, -38.0)      # m achter de boot: hier houdt het patroon op
const RAND_Y := Vector2(14.0, 19.5)        # m opzij
const G := 9.81

static var _slot := Mutex.new()
static var _data := PackedByteArray()
static var _kop := {}
static var _nx := 0
static var _ny := 0
static var _x0 := 0.0
static var _dx := 0.125
static var _lr := 0.0


## De baan van één boot op één moment, nieuwste punt eerst. Wordt na het maken niet meer veranderd, dus elke kern mag erin lezen.
class Baan extends RefCounted:
	var soort := "vlet"
	var p := PackedVector2Array()       # plek
	var r := PackedVector2Array()       # vaarrichting toen
	var v := PackedFloat32Array()       # vaart toen (m/s)
	var oud := PackedFloat32Array()     # s geleden
	var k := PackedFloat32Array()       # sterkte, 0 = van het water af

	func punt(plek: Vector2, richting: Vector2, vaart: float, leeftijd: float, sterkte := 1.0) -> void:
		p.append(plek); r.append(richting); v.append(vaart); oud.append(leeftijd); k.append(sterkte)


static func laad() -> void:
	_slot.lock()
	if _kop.is_empty():
		var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(JSON_))
		_nx = int(j["nx"]); _ny = int(j["ny"]); _x0 = j["x0"]; _dx = j["dx"]
		_lr = log(float(j["stap"]))
		_data = FileAccess.get_file_as_bytes(BIN)
		_kop = j
	_slot.unlock()


## Alle patronen voor de shader, elke laag een vaart.
static func textuur() -> Texture2DArray:
	laad()
	var lagen: Array[Image] = []
	var lang := _nx * _ny * 2
	for i in int(_kop["lagen"]):
		lagen.append(Image.create_from_data(_nx, _ny, false, Image.FORMAT_RH, _data.slice(i * lang, (i + 1) * lang)))
	var t := Texture2DArray.new()
	t.create_from_images(lagen)
	return t


## Voor de shader: eerste laag, aantal lagen, vaart van de eerste laag.
static func maat(soort: String) -> Vector3:
	laad()
	var b: Dictionary = _boot(soort)
	return Vector3(b["laag"], b["lagen"], b["v0"])


## Eerste x (m), vakje (m), log(stap in vaart).
static func rooster() -> Vector3:
	laad()
	return Vector3(_x0, _dx, _lr)


static func _boot(soort: String) -> Dictionary:
	return _kop["boten"].get(soort, _kop["boten"]["vlet"])


## Hoogte van het water (m) in het patroon: x m voor en y m opzij van een boot die met vaart v rechtuit vaart.
static func patroon(soort: String, x: float, y: float, v: float) -> float:
	var b := _boot(soort)
	var v0: float = b["v0"]
	if v <= 0.65 * v0 or x <= RAND_X.x or y >= RAND_Y.y:
		return 0.0
	var l := clampf(log(v / v0) / _lr, 0.0, float(b["lagen"]) - 1.001)
	var i := int(l)
	var rand := smoothstep(RAND_X.x, RAND_X.y, x) * (1.0 - smoothstep(RAND_Y.x, RAND_Y.y, y)) * smoothstep(0.65 * v0, 1.1 * v0, v)
	var eerste := int(b["laag"]) + i
	return rand * lerpf(_laag(eerste, x, y, v0 * exp(_lr * i) / v), _laag(eerste + 1, x, y, v0 * exp(_lr * (i + 1)) / v), l - i)


## Golflengtes gaan met het kwadraat van de vaart: rek de laag uit tot precies deze vaart.
static func _laag(i: int, x: float, y: float, verhouding: float) -> float:
	var s := verhouding * verhouding
	var fx := (x * s - _x0) / _dx
	var fy := y * s / _dx
	if fx < 0.0 or fx >= _nx - 1 or fy >= _ny - 1:
		return 0.0
	var ix := int(fx)
	var iy := int(fy)
	var o := ((i * _ny + iy) * _nx + ix) * 2
	fx -= ix
	return lerpf(lerpf(_data.decode_half(o), _data.decode_half(o + 2), fx),
		lerpf(_data.decode_half(o + _nx * 2), _data.decode_half(o + _nx * 2 + 2), fx), fy - iy)


## Welke stukken baan ertoe doen voor punten binnen straal m van midden. Leeg: er is daar geen golf.
static func stukken(b: Baan, midden: Vector2, straal: float) -> PackedInt32Array:
	var uit := PackedInt32Array()
	var d := PackedFloat32Array()
	var dicht := INF
	for i in b.p.size() - 1:
		var a := midden.distance_to(Geometry2D.get_closest_point_to_segment(midden, b.p[i], b.p[i + 1]))
		d.append(a)
		dicht = minf(dicht, a)
	if dicht > RAND_Y.y + straal:
		return uit
	for i in d.size():
		if d[i] < dicht + 2.0 * straal + 1.2:
			uit.append(i)
	return uit


## Hoogte van het water op q door deze boot (m). diep: zoveel m onder water, daar is een golf zwakker (Smith).
static func hoogte(b: Baan, welke: PackedInt32Array, q: Vector2, diep := 0.0) -> float:
	var n := welke.size()
	if n == 0:
		return 0.0
	var d := PackedFloat32Array()
	var dicht := INF
	for i in welke:
		var a := q.distance_to(Geometry2D.get_closest_point_to_segment(q, b.p[i], b.p[i + 1]))
		d.append(a)
		dicht = minf(dicht, a)
	var h := 0.0
	var som := 1e-6
	for j in n:
		if d[j] > dicht + 1.15:
			continue
		var i := welke[j]
		var ab := b.p[i + 1] - b.p[i]
		var lang := ab.length()
		# naar lengte: een nieuw stuk begint bij nul en groeit, anders verspringt het patroon bij elk nieuw punt
		var w := exp(-VEEG * (d[j] - dicht)) * (lang + 1e-4)
		var f := clampf((q - b.p[i]).dot(ab) / maxf(lang * lang, 1e-6), 0.0, 1.0)
		var r := b.r[i].lerp(b.r[i + 1], f).normalized()
		var v := lerpf(b.v[i], b.v[i + 1], f)
		var uit := q - b.p[i] - ab * f
		var a := patroon(b.soort, uit.dot(r) - v * lerpf(b.oud[i], b.oud[i + 1], f), absf(r.cross(uit)), v)
		if diep > 0.0:      # golfgetal aan de rand van de V, waar de golven het hoogst zijn
			a *= exp(-1.5 * G / maxf(v * v, 0.1) * diep)
		h += w * a * lerpf(b.k[i], b.k[i + 1], f)
		som += w
	return h / som


## Zoveel keer moet data/bootgolf_ver.bin (vletten in de verte) bij vaart v omhoog om de echte hoogte te geven. Die getallen
## drukt tools/kielzog/maak_ver.gd af.
const VER_SCHAAL := [0.041, 0.229, 0.104, 0.234, 0.746, 0.746, 0.871, 1.216, 1.972, 2.671, 3.028, 3.091, 3.154, 3.195, 3.176, 3.196]

static func ver_schaal(v: float) -> float:
	var f := clampf((v - 0.75) * 4.0, 0.0, VER_SCHAAL.size() - 1.001)
	return lerpf(VER_SCHAAL[int(f)], VER_SCHAAL[int(f) + 1], f - int(f))
