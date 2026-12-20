class_name GevelWater
extends RefCounted
## Kopgevel van het hoofdgebouw aan de waterkant: terugliggende rode houten pui onder het dak, balkon over de
## volle breedte, wenteltrap en bouwlamp. Zelfde assen als Hoofdgebouw (schets).

const DG := -11.0      # de rode pui ligt hier, de betonnen randen op D1
const ZL := -7.4       # binnenkant betonnen randen
const ZR := -1.0

var b: TerreinBouwer
var m := {}


static func dak_y(z: float) -> float:
	return Hoofdgebouw.YE + (Hoofdgebouw.YR - Hoofdgebouw.YE) * (1.0 - absf(z - Hoofdgebouw.AM) / Hoofdgebouw.LN)


## gevelstuk in het vlak x, van z0 tot z1, onder het dak afgesneden
func _gevel(x: float, z0: float, z1: float, y0: float, y1: float, mat: Material, marge := 0.0) -> void:
	var p := [Vector3(x, y0, z0), Vector3(x, y0, z1), Vector3(x, minf(y1, dak_y(z1) - marge), z1)]
	for q in _knikken(z0, z1, y1 + marge):
		p.append(Vector3(x, minf(y1, dak_y(q) - marge), q))
	p.append(Vector3(x, minf(y1, dak_y(z0) - marge), z0))
	b.vlak(p, Vector3(1, 0, 0), mat)


func _knikken(z0: float, z1: float, y: float) -> Array:
	var uit := []
	var dz := (Hoofdgebouw.YR - y) / Hoofdgebouw.K
	for q in ([Hoofdgebouw.AM + dz, Hoofdgebouw.AM - dz] if dz > 0.0 else [Hoofdgebouw.AM]):
		if q > z0 and q < z1:
			uit.append(q)
	return uit


func _raam(z0: float, z1: float, y0: float, y1: float, mat: Material) -> void:
	var x := DG + 0.03
	for v in [[z0, z1, y0, y0 + 0.09], [z0, z1, y1 - 0.09, y1], [z0, z0 + 0.09, y0 + 0.09, y1 - 0.09], [z1 - 0.09, z1, y0 + 0.09, y1 - 0.09]]:
		b.doos(x - 0.03, x + 0.07, v[2], v[3], v[0], v[1], mat)
	b.vlak([Vector3(x, y0, z0), Vector3(x, y0, z1), Vector3(x, y1, z1), Vector3(x, y1, z0)], Vector3(1, 0, 0), m.glasdicht)


func maak(bouwer: TerreinBouwer, mats: Dictionary) -> void:
	b = bouwer
	m = mats
	var d1 := Hoofdgebouw.D1
	var ye := Hoofdgebouw.YE
	# betonnen randen met naden
	for v in [[Hoofdgebouw.A0, ZL], [ZR, Hoofdgebouw.A1]]:
		_gevel(d1, v[0], v[1], 0.16, 2.41, m.kiezel)
		_gevel(d1, v[0], v[1], 2.43, 99.0, m.kiezel)
		_gevel(d1 - 0.03, v[0], v[1], 0.0, 99.0, m.naad)
		_gevel(d1 + 0.012, v[0], v[1], 0.0, 0.16, m.plint)
	# wangen van de nis
	for z in [ZL, ZR]:
		b.nerf = Vector3.UP
		b.vlak([Vector3(DG, 0, z), Vector3(d1, 0, z), Vector3(d1, dak_y(z), z), Vector3(DG, dak_y(z), z)], Vector3(0, 0, 1 if z == ZL else -1), m.bruinplaat)
	# de rode pui
	b.nerf = Vector3.UP
	_gevel(DG, ZL, ZR, ye + 0.12, 99.0, m.rood)
	_gevel(DG, ZL, ZR, 0.0, ye - 0.2, m.rood)
	for z in [-6.2, Hoofdgebouw.AM, -2.2]:
		b.doos(DG, DG + 0.10, ye + 0.12, dak_y(z) - 0.15, z - 0.05, z + 0.05, m.kozijn)
	b.doos(DG, DG + 0.10, 5.24, 5.34, -6.2, -2.2, m.kozijn)
	for z in [[-6.1, -4.3], [-4.1, -2.3]]:
		_raam(z[0], z[1], 3.15, 5.2, m.kozijn)
		_gevel(DG + 0.02, z[0] + 0.05, z[1] - 0.05, 5.38, 99.0, m.glasdicht, 0.34)
	for z in [[-7.25, -6.3], [-2.1, -1.15]]:
		_raam(z[0], z[1], 3.1, 4.6, m.wit)
	for i in 4:
		_raam(-7.2 + i * 1.55, -5.75 + i * 1.55, 0.75 if i != 1 else 0.05, 2.45, m.kozijn)
	# balkon met spijlen
	b.doos(DG, d1 + 0.9, ye - 0.2, ye + 0.06, -7.9, -0.5, m.roodlat)
	b.doos(DG, d1 + 0.88, ye + 0.06, ye + 0.10, -7.88, -0.52, m.dek)
	b.doos(d1 + 0.45, d1 + 0.6, 0, ye - 0.2, -4.4, -4.25, m.zink)
	for i in 50:
		var z := -7.88 + i * 7.36 / 49.0
		b.doos(d1 + 0.84, d1 + 0.86, ye + 0.1, ye + 1.1, z - 0.01, z + 0.01, m.zink)
	for s in [[-7.88, d1, d1 + 0.85], [-0.52, d1, d1 + 0.85]]:
		for i in 6:
			var x: float = lerpf(s[1], s[2], i / 6.0)
			b.doos(x - 0.01, x + 0.01, ye + 0.1, ye + 1.1, s[0] - 0.01, s[0] + 0.01, m.zink)
		b.buis(Vector3(s[1], ye + 1.12, s[0]), Vector3(s[2], ye + 1.12, s[0]), 0.022, 0.022, m.zink, 8)
	b.buis(Vector3(d1 + 0.85, ye + 1.12, -7.9), Vector3(d1 + 0.85, ye + 1.12, -0.5), 0.024, 0.024, m.zink, 8)
	# wenteltrap naast het balkon
	var c := Vector3(d1 + 0.95, 0, 0.45)
	b.buis(c, c + Vector3(0, 4.0, 0), 0.06, 0.06, m.zink, 12)
	var vorig := Vector3.ZERO
	for i in 14:
		var t := i * 0.42 + PI * 0.6
		var r := Vector3(cos(t), 0, sin(t))
		var y := 0.2 + i * 0.205
		b.balk(c + r * 0.05 + Vector3(0, y, 0), c + r * 0.95 + Vector3(0, y, 0), 0.27, 0.03, m.zink)
		var lv := c + r * 0.93 + Vector3(0, y + 1.0, 0)
		b.buis(c + r * 0.93 + Vector3(0, y, 0), lv, 0.012, 0.012, m.zink, 6)
		if i > 0:
			b.buis(vorig, lv, 0.02, 0.02, m.zink, 8)
		vorig = lv
	b.doos(DG + 0.12, DG + 0.36, 6.1, 6.4, -4.45, -3.95, m.pijp)
