class_name BinnenCamera
extends RefCounted
## Houdt de camera aan dezelfde kant van de muur als de zeiler: loop je de groene loods of de botenloods in,
## dan komt de camera mee naar binnen; sta je buiten, dan zakt hij niet door de wand. Alleen door de open deur mag hij naar de andere kant.

const MARGE := 0.25        # afstand tot de wand (m)
const DICHTBIJ := 0.9      # dichterbij dan dit: zeiler verbergen, anders kijk je in zijn hoofd

var site: MaasgroepSite
var _vrij := INF           # hoe ver de camera nu van de zeiler af mag


func _init(s: MaasgroepSite) -> void:
	site = s


## Camerapositie voor een zeiler met kijkpunt `van` als de camera eigenlijk op `naar` zou staan.
func klem(van: Vector3, naar: Vector3, dt: float) -> Vector3:
	var lang := van.distance_to(naar)
	var mag := maxf(lang * _deel(van, naar), minf(lang, 0.15))      # nooit precies in het kijkpunt
	_vrij = mag if mag < _vrij else lerpf(minf(_vrij, lang), mag, minf(1.0, dt * 5.0))   # snel erbij, rustig terug
	return van + (naar - van).normalized() * _vrij if _vrij < lang else naar


## Deel (0..1) van de lijn van -> naar tot de eerste wand, vloer of dak van de loods.
func _deel(van: Vector3, naar: Vector3) -> float:
	if not site.heeft_loods:
		return 1.0
	return minf(_deel_in(MaasgroepSite.SHED, van, naar), _deel_in(MaasgroepSite.LOODS, van, naar))


func _deel_in(s: Dictionary, van: Vector3, naar: Vector3) -> float:
	var groen := s.has("door_d")      # de groene loods; de andere is de botenloods
	var p := _lokaal(van)
	var q := _lokaal(naar)
	var binnen := site.in_shed(van.x, van.z) if groen else site.in_loods(van.x, van.z)
	var kant := -1.0 if groen else 1.0      # aan welke kant (a) de deur zit
	var m := MARGE if binnen else -MARGE      # van buiten stopt hij vóór de wand
	var lo := Vector3(float(s["a0"]) + m, -1.0, float(s["d0"]) + m)
	var hi := Vector3(float(s["a1"]) - m, float(s["h"]) - m, float(s["d1"]) - m)
	var r := q - p
	var t0 := 0.0
	var t1 := 1.0
	var as0 := -1
	var as1 := -1
	for i in 3:
		if absf(r[i]) < 0.0001:
			if not binnen and (p[i] < lo[i] or p[i] > hi[i]):
				return 1.0
			continue
		var a := (lo[i] - p[i]) / r[i]
		var b := (hi[i] - p[i]) / r[i]
		if maxf(a, b) < t1:
			t1 = maxf(a, b)
			as1 = i
		if minf(a, b) > t0:
			t0 = minf(a, b)
			as0 = i
	if binnen:
		return 1.0 if as1 < 0 or (as1 == 0 and r.x * kant > 0.0 and _door_deur(p + r * t1, groen)) else maxf(t1, 0.0)
	if t0 >= t1 or as0 < 0 or (as0 == 0 and r.x * kant < 0.0 and _door_deur(p + r * t0, groen)):
		return 1.0
	return t0


func _lokaal(w: Vector3) -> Vector3:      # (a, hoogte boven de vloer, d)
	var l := site.to_local(w.x, w.z)
	return Vector3(l.x, w.y - MaasgroepSite.QUAY_H, l.y)


func _door_deur(p: Vector3, groen: bool) -> bool:
	if not groen:
		var d: Array = MaasgroepSite.LOODS["deur"]
		return site.loods_open and p.z > float(d[0]) + 0.2 and p.z < float(d[1]) - 0.2 and p.y < 2.6
	return site.shed_door_open and absf(p.z - float(MaasgroepSite.SHED["door_d"])) < float(MaasgroepSite.SHED["door_w"]) * 0.5 - 0.2 and p.y < 2.1
