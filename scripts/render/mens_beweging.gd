class_name MensBeweging
extends RefCounted
## Opgenomen bewegingen van echte mensen voor Mens: stilstaan, wandelen, stevig doorstappen, joggen, rennen en borstcrawl.
## data/bewegingen.json is gemaakt met tools/personen/bewegingen/ (bron en licentie: assets/personen/LICENTIES.md).
## Elke klem is een lus: per beeldje de draaiing van elk bot (skelet-assen van Joe, t.o.v. rust) en de plek van de heupen.

const PAD := "res://data/bewegingen.json"
const GANG := ["wandel", "stap", "jog", "ren"]      # van langzaam naar snel; fase 0 = linkervoet voor

static var botten: Array = []
static var _klem := {}


static func laad() -> void:
	if not _klem.is_empty():
		return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PAD))
	var uit := {}
	for naam: String in d["klemmen"]:
		var k: Dictionary = d["klemmen"][naam]
		var q: Array[Quaternion] = []
		var ruw: Array = k["q"]
		for i in range(0, ruw.size(), 4):
			q.append(Quaternion(ruw[i] * 1e-4, ruw[i + 1] * 1e-4, ruw[i + 2] * 1e-4, ruw[i + 3] * 1e-4).normalized())
		var heup := PackedVector3Array()
		for i in range(0, k["heup"].size(), 3):
			heup.append(Vector3(k["heup"][i], k["heup"][i + 1], k["heup"][i + 2]) * 1e-4)
		uit[naam] = {"n": int(k["beelden"]), "duur": float(k["duur"]), "pas": float(k["pas"]), "q": q, "heup": heup}
	botten = d["botten"]
	_klem = uit


static func duur(naam: String) -> float:
	return _klem[naam]["duur"]


## [draaiing per bot (volgorde van botten), heup] op fase 0..1 in de lus.
static func stand(naam: String, fase: float) -> Array:
	var k: Dictionary = _klem[naam]
	var n: int = k["n"]
	var f := fposmod(fase, 1.0) * n
	var a := int(f) % n
	var b := (a + 1) % n
	var w := f - floorf(f)
	var m := botten.size()
	var bron: Array[Quaternion] = k["q"]
	var q: Array[Quaternion] = []
	q.resize(m)
	for i in m:
		q[i] = bron[a * m + i].slerp(bron[b * m + i], w)
	return [q, (k["heup"][a] as Vector3).lerp(k["heup"][b], w)]


static func meng(a: Array, b: Array, w: float) -> Array:
	if w <= 0.001:
		return a
	if w >= 0.999:
		return b
	var q: Array[Quaternion] = []
	q.resize(a[0].size())
	for i in q.size():
		q[i] = (a[0][i] as Quaternion).slerp(b[0][i], w)
	return [q, (a[1] as Vector3).lerp(b[1], w)]


## Welke twee klemmen bij deze snelheid horen: [langzame, snelle, deel van de snelle].
static func _bij(v: float) -> Array:
	for i in GANG.size() - 1:
		var va: float = _klem[GANG[i]]["pas"] / _klem[GANG[i]]["duur"]
		var vb: float = _klem[GANG[i + 1]]["pas"] / _klem[GANG[i + 1]]["duur"]
		if v < vb or i == GANG.size() - 2:
			return [GANG[i], GANG[i + 1], clampf((v - va) / (vb - va), 0.0, 1.0)]
	return []


## Hoeveel van de lus je per meter aflegt bij deze snelheid; zo glijden de voeten niet over de grond.
static func fase_per_m(v: float) -> float:
	var g := _bij(v)
	return 1.0 / lerpf(_klem[g[0]]["pas"], _klem[g[1]]["pas"], g[2])


## Stilstaan, lopen of rennen: alles hangt van de snelheid af, zonder sprongen ertussen.
static func gang(v: float, fase: float, t: float) -> Array:
	var stil := smoothstep(0.7, 0.05, v)
	if stil > 0.999:
		return stand("staan", t / duur("staan"))
	var g := _bij(v)
	var lopen := meng(stand(g[0], fase), stand(g[1], fase), g[2]) if g[2] > 0.001 else stand(g[0], fase)
	return meng(lopen, stand("staan", t / duur("staan")), stil) if stil > 0.001 else lopen


## 0 bij lopen, 1 bij rennen: bij rennen komen beide voeten even los.
static func los(v: float) -> float:
	return smoothstep(2.1, 3.0, v)
