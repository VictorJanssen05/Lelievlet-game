class_name Hoofdgebouw
extends RefCounted
## Hoofdgebouw van Maasgroep 18 (ingang in de binnenhoek, dak, zonnepanelen) en het Ravennest, volgens de
## goedgekeurde 3D-schets en de foto's. Assen: X = richting water, Z = richting Aeolus, y = 0 op de tegels.
## De waterkant staat in gevel_water.gd, de kleine gebouwen in bijgebouwen.gd.

const D0 := -26.2
const DI := -20.7
const D1 := -9.5
const A0 := -9.7
const A1 := 1.3
const AM := -4.2
const YE := 2.9
const YR := 8.0
const LN := 5.5
const G0 := 3.4
const K := (YR - YE) / LN

var b := TerreinBouwer.new()
var m := {}

static func top(t: float) -> float:
	return YE + K * t

func maak(ouder: Node3D, mats: TerreinMaterialen) -> void:
	m = mats.m
	b.facet = mats.facetten()
	for kant in 2:
		_hoekmuur(kant)
	_rest_hoofdgebouw()
	_dak()
	_ravennest()
	GevelWater.new().maak(b, m)
	_naambord(ouder)
	b.klaar(ouder)

func _naambord(ouder: Node3D) -> void:
	var l := Label3D.new()
	l.text = "Ravennest"
	l.font_size = 96
	l.pixel_size = 0.0019
	l.modulate = Color(0.80, 0.76, 0.68)
	l.outline_size = 0
	l.shaded = true
	l.position = Vector3(-27.925, 2.49, -4.855)
	ouder.add_child(l)

func _p(kant: int, t: float, y: float, f: float) -> Vector3:
	return Vector3(D0 + t, y, AM + f) if kant == 0 else Vector3(DI - f, y, A1 - t)

func _paneel(kant: int, t0: float, t1: float, y0: float, y1: float, f: float, mat: Material, marge := 0.0) -> void:
	var n := Vector3(0, 0, 1) if kant == 0 else Vector3(-1, 0, 0)
	var p := [_p(kant, t0, y0, f), _p(kant, t1, y0, f)]
	var bov := [t1]
	var knik := (y1 + marge - YE) / K
	if knik > t0 and knik < t1:
		bov.append(knik)
	bov.append(t0)
	for t in bov:
		p.append(_p(kant, t, maxf(y0, minf(y1, top(t) - marge)), f))
	b.vlak(p, n, mat)

func _lat(kant: int, t0: float, y0: float, t1: float, y1: float, br: float, di: float, f: float, mat: Material) -> void:
	var n := Vector3(0, 0, 1) if kant == 0 else Vector3(-1, 0, 0)
	b.balk(_p(kant, t0, y0, f), _p(kant, t1, y1, f), br, di, mat, n)

func _hoekmuur(k: int) -> void:
	# betonplaten met echte naden
	var nd := 0.012
	for v in [[0.0, G0 / 2 - nd], [G0 / 2 + nd, G0]]:
		_paneel(k, v[0], v[1], 0.16, 2.42 - nd, 0.0, m.kiezel)
		_paneel(k, v[0], v[1], 2.42 + nd, 99, 0.0, m.kiezel)
	_paneel(k, 0.0, G0, 0.0, 99, -0.03, m.naad)
	_paneel(k, 0.0, G0, 0.0, 0.16, 0.015, m.plint)
	# rood deel: stijlen en regels van hout, platen en deur liggen daar diep tussen
	var h := (G0 + LN) / 2
	_paneel(k, G0, LN, 0.0, 99, -0.06, m.donker)
	for t in [G0 + 0.045, h, LN - 0.055]:
		_lat(k, t, 0.0, t, top(t) - 0.12, 0.09, 0.14, 0.03, m.kozijn)
	for y in [2.08, 2.42, 3.90, 5.45, 6.65]:
		var t0 := maxf(G0, (y + 0.12 - YE) / K)
		for v in [[maxf(t0, G0 + 0.09), h - 0.045], [maxf(t0, h + 0.045), LN - 0.10]]:
			if v[1] > v[0]:
				_lat(k, v[0], y, v[1], y, 0.085, 0.125, 0.030, m.kozijn)
	_lat(k, G0 + 0.09, 0.035, h - 0.045, 0.035, 0.07, 0.15, 0.035, m.plint)
	_lat(k, h + 0.045, 0.035, LN - 0.10, 0.035, 0.07, 0.125, 0.030, m.kozijn)
	_lat(k, G0, top(G0) - 0.16, LN, top(LN) - 0.16, 0.12, 0.14, 0.032, m.kozijn)
	var a := G0 + 0.09
	var e := LN - 0.10
	# deur: los blad met kier rondom, opgebouwd uit delen
	var d0 := a + 0.006
	var d1 := h - 0.051
	b.nerf = Vector3.UP
	_blad(k, d0, d1, 0.08, 2.03, 0.052, 0.04, m.deurdeel)
	_lat(k, d0 + 0.02, 0.21, d1 - 0.02, 0.21, 0.24, 0.004, 0.054, m.rvs)
	b.buis(_p(k, d1 - 0.07, 1.04, 0.05), _p(k, d1 - 0.07, 1.04, 0.10), 0.012, 0.012, m.rvs)
	b.buis(_p(k, d1 - 0.07, 1.04, 0.10), _p(k, d1 - 0.20, 1.04, 0.10), 0.011, 0.011, m.rvs)
	_lat(k, d1 - 0.07, 0.93, d1 - 0.07, 1.12, 0.04, 0.006, 0.055, m.rvs)
	for y in [0.3, 1.1, 1.85]:
		b.buis(_p(k, a + 0.002, y - 0.05, 0.058), _p(k, a + 0.002, y + 0.05, 0.058), 0.010, 0.010, m.rvs)
	_ruit(k, a, h - 0.045, 2.1225, 2.3775)
	_plaat(k, h + 0.045, e, 0.07, 0.72)
	_lat(k, h + 0.045, 0.76, e, 0.76, 0.07, 0.15, 0.040, m.kozijn)
	_ruit(k, h + 0.045, e, 0.795, 2.0375)
	_ruit(k, h + 0.045, e, 2.1225, 2.3775)
	_paneel(k, h + 0.045, e, 0.80, 2.04, -0.05, m.gordijn)
	for v in [[a, h - 0.045], [h + 0.045, e]]:
		_plaat(k, v[0], v[1], 2.4625, 3.8575)
		for y in [2.54, 3.16, 3.78]:
			for t in [v[0] + 0.055, v[1] - 0.055]:
				b.buis(_p(k, t, y, -0.005), _p(k, t, y, 0.001), 0.008, 0.006, m.kop, 8)
		for y in [[3.9425, 5.4075], [5.4925, 6.6075], [6.6925, 9.0]]:
			_paneel(k, v[0], v[1], y[0], y[1], -0.025, m.glas, 0.2)
		_lijst(k, v[0], v[1], 3.9425, 5.40)
	# ronde houten paal onder de dakvoet
	b.buis(_p(k, 0, 0, 0.02), _p(k, 0, YE, 0.02), 0.085, 0.085, m.kozijn, 20)

## massief deurblad
func _blad(k: int, t0: float, t1: float, y0: float, y1: float, f: float, dik: float, mat: Material) -> void:
	_paneel(k, t0, t1, y0, y1, f, mat)
	var n := Vector3(0, 0, 1) if k == 0 else Vector3(-1, 0, 0)
	for q in [[t0, y0, t0, y1], [t1, y0, t1, y1], [t0, y0, t1, y0], [t0, y1, t1, y1]]:
		var p := [_p(k, q[0], q[1], f), _p(k, q[2], q[3], f), _p(k, q[2], q[3], f - dik), _p(k, q[0], q[1], f - dik)]
		var uit: Vector3 = (p[1] - p[0]).cross(n).normalized()
		if uit.dot(p[0] - _p(k, (t0 + t1) / 2, (y0 + y1) / 2, f)) < 0.0:
			uit = -uit
		b.vlak(p, uit, mat)

## glaslatjes rondom een vak
func _lijst(k: int, t0: float, t1: float, y0: float, y1: float) -> void:
	var l := 0.018
	for y in [y0 + l / 2, y1 - l / 2]:
		_lat(k, t0, y, t1, y, l, 0.028, -0.004, m.kozijn)
	for t in [t0 + l / 2, t1 - l / 2]:
		_lat(k, t, y0 + l, t, y1 - l, l, 0.028, -0.004, m.kozijn)

func _ruit(k: int, t0: float, t1: float, y0: float, y1: float) -> void:
	_paneel(k, t0, t1, y0, y1, -0.022, m.glas)
	_lijst(k, t0, t1, y0, y1)

func _plaat(k: int, t0: float, t1: float, y0: float, y1: float) -> void:
	b.nerf = Vector3.UP
	_paneel(k, t0, t1, y0, y1, -0.005, m.rood)
	_lijst(k, t0, t1, y0, y1)

func _rest_hoofdgebouw() -> void:
	# binnen: vloeren en achterwand, zichtbaar door het glas
	b.doos(DI, D1, 0.0, 0.04, A0, A1, m.vloer)
	b.doos(D0, DI, 0.0, 0.04, A0, AM, m.vloer)
	b.doos(D0 + 0.1, D1, 2.8, 2.95, A0 + 0.1, AM - 0.1, m.vloer)
	b.doos(DI + 0.1, D1, 2.8, 2.95, AM - 0.2, A1 - 0.1, m.vloer)
	b.vlak([Vector3(D0, 0, A0), Vector3(D1, 0, A0), Vector3(D1, YE, A0), Vector3(D0, YE, A0)], Vector3(0, 0, -1), m.kiezel)
	b.vlak([Vector3(-15, 0, A0), Vector3(-15, 0, A1), Vector3(-15, YE, A1), Vector3(-15, YR, AM), Vector3(-15, YE, A0)], Vector3(-1, 0, 0), m.binnen)
	b.vlak([Vector3(D0, 0, A0), Vector3(D0, 0, AM), Vector3(D0, YE, AM), Vector3(D0, YE, A0)], Vector3(-1, 0, 0), m.kiezel)
	# erfkant: beton, schuifdeuren van donkere planken, rode balk
	for v in [[DI, DI + 1.0, m.kiezel], [DI + 1.0, -17.6, m.planken], [-13.8, D1 - 1.4, m.planken], [D1 - 1.4, D1, m.kiezel], [-17.6, -13.8, m.donker]]:
		var z: float = A1 - 1.2 if v[2] == m.donker else A1
		b.vlak([Vector3(v[0], 0, z), Vector3(v[1], 0, z), Vector3(v[1], YE, z), Vector3(v[0], YE, z)], Vector3(0, 0, 1), v[2])
	b.doos(DI - 0.1, D1 + 0.3, YE - 0.14, YE + 0.10, A1, A1 + 0.12, m.roodlat)
	b.doos(-15.85, -15.6, 0, YE, A1 - 0.3, A1 - 0.05, m.roodlat)

func _dak() -> void:
	var o := 0.35
	var ey := YE - K * o + 0.1
	var ap := YR + 0.1
	var kk := (ap - ey) / (LN + o)
	var av := ap - kk * 0.45
	var nz := Vector3(0, 1, K).normalized()
	var nx := Vector3(-K, 1, 0).normalized()
	var zuid := [Vector3(DI - 0.45, ey, A1 + o), Vector3(DI - 0.45, av, AM + 0.45), Vector3(DI, ap, AM), Vector3(D1 + 0.7, ap, AM), Vector3(D1 + 0.7, ey, A1 + o)]
	var west := [Vector3(D0 - o, ey, A0 - o), Vector3(D0 - o, ey, AM + 0.45), Vector3(DI - 0.45, av, AM + 0.45), Vector3(DI, ap, AM)]
	var noord := [Vector3(D0 - o, ey, A0 - o), Vector3(D1 + 0.7, ey, A0 - o), Vector3(D1 + 0.7, ap, AM), Vector3(DI, ap, AM)]
	for q in [[zuid, nz], [west, nx], [noord, Vector3(0, 1, -K).normalized()]]:
		var hoog := []
		for p in q[0]:
			hoog.append(p + Vector3(0, 0.16, 0))
		b.vlak(hoog, q[1], m.dak)
		b.vlak(q[0], -q[1], m.dakonder)
	# felsnaden van de dakplaten
	var x := DI - 0.45
	while x < D1 + 0.7:
		var z_top := AM if x > DI else AM + (DI - x)
		b.balk(Vector3(x, ey + 0.18, A1 + o), Vector3(x, ap - kk * (z_top - AM) + 0.18, z_top), 0.035, 0.045, m.dak, nz)
		x += 0.28
	var z := A0 - o + 0.05
	while z < AM + 0.45:
		var xe: float = D0 - o + (z - (A0 - o)) * (DI - D0 + o) / (AM - A0 + o) if z < AM else DI - (z - AM)
		b.balk(Vector3(D0 - o, ey + 0.18, z), Vector3(xe, ey + kk * (xe - D0 + o) + 0.18, z), 0.035, 0.045, m.dak, nx)
		z += 0.28
	b.balk(Vector3(D0 - o, ey + 0.2, A0 - o), Vector3(DI, ap + 0.2, AM), 0.22, 0.05, m.dak)
	b.balk(Vector3(DI, ap + 0.2, AM), Vector3(D1 + 0.7, ap + 0.2, AM), 0.26, 0.05, m.dak)
	# windveren langs de binnenhoek
	for q in [[Vector3(D0 - o, ey, AM + 0.46), Vector3(DI - 0.46, av, AM + 0.46), Vector3(0, 0, 1)], [Vector3(DI - 0.46, ey, A1 + o), Vector3(DI - 0.46, av, AM + 0.46), Vector3(-1, 0, 0)]]:
		var op := Vector3(0, 1, 0)
		b.vlak([q[0] - op * 0.22, q[1] - op * 0.22, q[1] + op * 0.24, q[0] + op * 0.24], q[2], m.dak)
		b.vlak([q[0] - op * 0.22, q[1] - op * 0.22, q[1] - op * 0.22 - q[2] * 0.4, q[0] - op * 0.22 - q[2] * 0.4], Vector3(0, -1, 0), m.dakonder)
	# goot en regenpijp
	b.balk(Vector3(D0 - o - 0.06, ey + 0.02, A0 - o), Vector3(D0 - o - 0.06, ey + 0.02, AM + 0.5), 0.14, 0.11, m.zink)
	b.buis(Vector3(D0 - 0.16, 0.12, AM - 0.42), Vector3(D0 - 0.16, 2.2, AM - 0.42), 0.045, 0.045, m.zink)
	b.buis(Vector3(D0 - 0.16, 2.2, AM - 0.42), Vector3(D0 - o - 0.04, ey, AM - 0.42), 0.045, 0.045, m.zink)
	for y in [0.6, 1.6]:
		b.buis(Vector3(D0 - 0.16, y, AM - 0.42), Vector3(D0 - 0.16, y + 0.035, AM - 0.42), 0.054, 0.054, m.zink)
	# bouwlamp in de hoek
	b.doos(DI - 0.46, DI - 0.16, 6.42, 6.64, AM + 0.16, AM + 0.46, m.wit)
	b.doos(DI - 0.44, DI - 0.18, 6.405, 6.425, AM + 0.18, AM + 0.44, m.lampglas)
	b.balk(Vector3(DI - 0.2, 6.66, AM + 0.2), Vector3(DI, 6.8, AM), 0.03, 0.03, m.donker)
	# zonnepanelen en dakkapel
	for r in 3:
		for i in 6:
			if r > 0 and i > 0 and i < 4:
				continue
			var x0 := -20.5 + i * 1.75
			var za := AM + 0.45 + r * 1.35
			var y0 := ap - kk * (za - AM) + 0.26
			var y1 := ap - kk * (za + 1.27 - AM) + 0.26
			b.vlak([Vector3(x0, y0, za), Vector3(x0 + 1.7, y0, za), Vector3(x0 + 1.7, y1, za + 1.27), Vector3(x0, y1, za + 1.27)], nz, m.zonnepaneel)
			for j in 2:
				var xj := x0 + 1.7 * j
				b.balk(Vector3(xj, y0, za), Vector3(xj, y1, za + 1.27), 0.03, 0.04, m.rvs, nz)
	b.doos(-18.7, -13.5, 4.4, 6.5, AM + 1.6, -0.15, m.kozijn)
	b.doos(-18.95, -13.25, 6.5, 6.7, AM + 1.4, 0.1, m.roodlat)
	for i in 4:
		var xk := -18.6 + i * 1.27
		b.doos(xk, xk + 1.17, 4.75, 6.4, -0.15, -0.13, m.glasdicht)

func _raam(x0: float, x1: float, y0: float, y1: float, z: float, mat: Material, br := 0.075, gordijn := 0.0) -> void:
	for v in [[x0, x1, y0, y0 + br], [x0, x1, y1 - br, y1], [x0, x0 + br, y0, y1], [x1 - br, x1, y0, y1]]:
		b.doos(v[0], v[1], v[2], v[3], z - 0.06, z + 0.035, mat)
	b.doos(x0 - 0.04, x1 + 0.04, y0 - 0.05, y0, z - 0.02, z + 0.08, m.zink)
	b.vlak([Vector3(x0, y0, z - 0.02), Vector3(x1, y0, z - 0.02), Vector3(x1, y1, z - 0.02), Vector3(x0, y1, z - 0.02)], Vector3(0, 0, 1), m.glas)
	if gordijn > 0.0:
		b.vlak([Vector3(x0, y1 - gordijn, z - 0.08), Vector3(x1, y1 - gordijn, z - 0.08), Vector3(x1, y1, z - 0.08), Vector3(x0, y1, z - 0.08)], Vector3(0, 0, 1), m.gordijn)

## muur in het vlak z met gaten voor ramen: [[x0, x1, y0, y1], ...] oplopend in x
func _muur_z(x0: float, x1: float, z: float, h: float, gaten: Array) -> void:
	var x := x0
	for g in gaten:
		_stuk(x, g[0], 0, h, z)
		_stuk(g[0], g[1], 0, g[2], z)
		_stuk(g[0], g[1], g[3], h, z)
		x = g[1]
	_stuk(x, x1, 0, h, z)

func _stuk(x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	if x1 - x0 < 0.001 or y1 - y0 < 0.001:
		return
	b.doos(x0, x1, y0, y1, z - 0.14, z, m.kiezel)

## Rode buitendeur met een ruit boven en liggende delen onder.
func _erfdeur(x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	for v in [[x0, x0 + 0.11, y0, y1], [x1 - 0.11, x1, y0, y1], [x0, x1, y1 - 0.13, y1]]:
		b.doos(v[0], v[1], v[2], v[3], z - 0.08, z + 0.02, m.deurrood)
	var half := y0 + 0.98
	for i in 7:
		b.doos(x0 + 0.11, x1 - 0.11, y0 + i * 0.14 + 0.004, y0 + (i + 1) * 0.14 - 0.004, z - 0.06, z - 0.02, m.deurrood)
	b.vlak([Vector3(x0 + 0.1, half, z - 0.05), Vector3(x1 - 0.1, half, z - 0.05), Vector3(x1 - 0.1, y1 - 0.12, z - 0.05), Vector3(x0 + 0.1, y1 - 0.12, z - 0.05)], Vector3(0, 0, 1), m.glasdicht)
	b.doos(x0 - 0.02, x1 + 0.02, y0 - 0.04, y0, z - 0.1, z + 0.06, m.plint)
	b.doos(x0 + 0.035, x0 + 0.075, half - 0.08, half + 0.12, z + 0.02, z + 0.027, m.rvs)
	b.buis(Vector3(x0 + 0.055, half + 0.05, z + 0.06), Vector3(x0 + 0.18, half + 0.05, z + 0.06), 0.011, 0.011, m.rvs, 8)


func _ravennest() -> void:
	# lang deel met golfplatendak
	var z := -3.3
	# van de hoek met het welpenlokaal af: raam, deur boven aan de helling, raam, deur, drie ramen
	var gaten := [[-39.1, -38.25, 0.95, 2.35], [-38.0, -37.1, 0.28, 2.42], [-36.5, -34.95, 0.95, 2.35], [-34.7, -33.8, 0.12, 2.26],
		[-33.6, -32.9, 0.95, 2.35], [-32.7, -31.65, 0.95, 2.35], [-31.55, -30.6, 0.95, 2.35]]
	_muur_z(-39.2, -30.4, z, 2.72, gaten)
	for g in gaten:
		if g[2] < 0.5:
			_erfdeur(g[0], g[1], g[2], g[3], z)
			continue
		_raam(g[0], g[1], g[2], g[3], z, m.wit, 0.08, 0.35)
		if g[1] - g[0] > 1.3:
			b.doos(g[0] + 0.75, g[0] + 0.81, g[2], g[3], z - 0.05, z + 0.03, m.wit)
	for x in [-38.13, -36.98, -34.83, -33.7, -32.8, -31.6]:
		b.doos(x - 0.01, x + 0.01, 0.16, 2.6, z - 0.005, z + 0.004, m.naad)
	b.buis(Vector3(-36.8, 0.02, z + 0.06), Vector3(-36.8, 2.5, z + 0.06), 0.04, 0.04, m.pijp)
	b.doos(-39.2, -30.4, 0, 0.16, z - 0.02, z + 0.02, m.plint)
	b.doos(-30.54, -30.4, 0, 2.72, -9.4, z, m.kiezel)
	b.doos(-39.2, -39.06, 0, 2.72, -9.4, z, m.kiezel)
	b.doos(-39.2, -26.2, 0, 2.72, -9.4, -9.26, m.kiezel)
	b.vlak([Vector3(-30.4, 2.72, -9.4), Vector3(-30.4, 3.62, -6.35), Vector3(-30.4, 2.72, -3.3)], Vector3(1, 0, 0), m.kiezel)
	b.doos(-39, -26.3, 0.0, 0.04, -9.3, -5.0, m.vloer)
	b.doos(-39, -30.6, 0.0, 0.04, -5.0, z - 0.1, m.vloer)
	b.doos(-39, -30.6, 2.66, 2.7, -9.2, z - 0.16, m.binnen)
	b.doos(-39, -30.6, 0, 2.7, -7.3, -7.25, m.binnen)
	for k in [-1.0, 1.0]:
		b.golf(Vector3(-39.5, 3.68, -6.35), Vector3(9.48, 0, 0), Vector3(0, -1.02, 3.49 * k), m.eterniet)
	for x in [-30.04, -39.48]:
		for zz in [-2.86, -9.84]:
			b.balk(Vector3(x, 3.66, -6.35), Vector3(x, 2.64, zz), 0.03, 0.17, m.wit)
	b.doos(-39.5, -30.02, 2.50, 2.64, -2.90, -2.86, m.wit)
	b.doos(-39.5, -30.02, 2.52, 2.62, -2.86, -2.74, m.zink)
	b.doos(-39.5, -30.1, 2.60, 2.62, z, -2.88, m.wit)
	b.buis(Vector3(-30.12, 0.02, -3.2), Vector3(-30.12, 2.2, -3.2), 0.05, 0.05, m.pijp)
	b.buis(Vector3(-30.12, 2.2, -3.2), Vector3(-30.12, 2.55, -2.8), 0.05, 0.05, m.pijp)
	# inham met plat dak, raam en de rode dubbele deur
	z = -4.9
	_muur_z(-30.4, D0, z, 2.95, [[-30.25, -29.25, 0.9, 2.32], [-28.9, -26.95, 0.0, 2.2]])
	_raam(-30.25, -29.25, 0.9, 2.32, z, m.wit)
	b.doos(-30.4, D0, 0, 0.12, z - 0.02, z + 0.012, m.plint)
	b.doos(-30.45, D0, 2.95, 3.09, -9.4, z + 0.05, m.dak)
	b.doos(-30.45, D0, 3.07, 3.11, z + 0.0, z + 0.07, m.zink)
	for x in [-29.1, -26.8]:
		b.doos(x - 0.008, x + 0.008, 0.12, 2.95, z - 0.001, z + 0.003, m.naad)
	for x in [-28.9, -27.02]:
		b.doos(x, x + 0.07, 0, 2.2, z - 0.10, z + 0.02, m.deurrood)
	b.doos(-28.9, -26.95, 2.12, 2.2, z - 0.10, z + 0.02, m.deurrood)
	for d in 2:
		var x0 := -28.83 + d * 0.91
		var x1 := x0 + 0.90
		for v in [[x0, x0 + 0.11, 0.03, 2.12], [x1 - 0.11, x1, 0.03, 2.12], [x0, x1, 2.0, 2.12]]:
			b.doos(v[0], v[1], v[2], v[3], z - 0.09, z - 0.045, m.deurrood)
		for i in 9:
			b.doos(x0 + 0.11, x1 - 0.11, 0.04 + i * 0.108, 0.04 + i * 0.108 + 0.101, z - 0.085, z - 0.055, m.deurrood)
		b.vlak([Vector3(x0 + 0.1, 1.0, z - 0.07), Vector3(x1 - 0.1, 1.0, z - 0.07), Vector3(x1 - 0.1, 2.02, z - 0.07), Vector3(x0 + 0.1, 2.02, z - 0.07)], Vector3(0, 0, 1), m.glas)
		var xk := x1 - 0.055 if d == 0 else x0 + 0.055
		b.doos(xk - 0.02, xk + 0.02, 0.95, 1.15, z - 0.045, z - 0.038, m.rvs)
		b.buis(Vector3(xk, 1.07, z - 0.04), Vector3(xk, 1.07, z + 0.01), 0.011, 0.011, m.rvs, 8)
		b.buis(Vector3(xk, 1.07, z + 0.01), Vector3(xk + (-0.12 if d == 0 else 0.12), 1.07, z + 0.01), 0.011, 0.011, m.rvs, 8)
	b.doos(-29.0, -26.85, 0.0, 0.07, z - 0.1, z + 0.28, m.plint)
	b.doos(-28.75, -27.1, 2.36, 2.62, z, z + 0.035, m.bord)
	b.doos(-28.1, -27.75, 2.68, 2.80, z, z + 0.09, m.wit)
