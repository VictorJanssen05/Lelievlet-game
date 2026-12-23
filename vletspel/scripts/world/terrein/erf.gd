class_name Erf
extends RefCounted
## Het erf tussen de groene loods en het welpenlokaal, naar Caspers foto's (december 2026): overkapping met het
## pionierpalenrek en de aanhanger, betonnen 18, houten welpenvlaggenmast, helling met paaltjes, fietsen en losse spullen.
## Assen als in de schets: X = richting water, Z = richting Aeolus, y = 0 op de tegels.
## Verplaats je iets, pas dan ook de botsvakken in MaasgroepSite aan.

const DAK := {"x0": -36.45, "x1": -31.45, "z0": 11.2, "z1": 17.1, "y0": 3.12, "y1": 2.72}   # overkapping

var b := TerreinBouwer.new()
var m := {}


func maak(ouder: Node3D, mats: TerreinMaterialen, grond: Material, wereld: Transform3D) -> void:
	m = mats.m
	b.facet = mats.facetten()
	_overkapping()
	_palenrek()
	_aanhanger(Vector3(-33.3, 0, 14.0))
	_losse_spullen()
	_fietsen()
	_achttien(Vector3(-29.2, 0, 10.3))
	_welpenmast(Vector3(-32.1, 0, 8.55))
	_helling(grond)
	b.klaar(ouder)
	_blaadjes(ouder, mats.ruis, wereld)


# ================================================================ overkapping
func _dak_y(x: float) -> float:
	return lerpf(DAK.y0, DAK.y1, (x - DAK.x0) / (DAK.x1 - DAK.x0))


func _overkapping() -> void:
	var x0: float = DAK.x0; var x1: float = DAK.x1; var z0: float = DAK.z0; var z1: float = DAK.z1
	b.golf(Vector3(x0, DAK.y0, z0), Vector3(0, 0, z1 - z0), Vector3(x1 - x0, DAK.y1 - DAK.y0, 0), m.dak_mos)
	# stalen randliggers en gordingen onder de platen
	for z in [z0 + 0.06, (z0 + z1) * 0.5, z1 - 0.06]:
		b.balk(Vector3(x0, _dak_y(x0) - 0.10, z), Vector3(x1 - 0.1, _dak_y(x1 - 0.1) - 0.10, z), 0.06, 0.12, m.staal)
	for x in [x1 - 0.12, -33.8, -35.2]:
		b.doos(x - 0.03, x + 0.03, _dak_y(x) - 0.11, _dak_y(x) - 0.03, z0, z1, m.staal)
	for q in [[x1 - 0.12, z0 + 0.1], [x1 - 0.12, z0 + 2.1], [x1 - 0.12, z1 - 1.9], [x1 - 0.12, z1 - 0.1], [-35.05, z0 + 0.1], [-35.05, z1 - 0.1]]:
		b.doos(q[0] - 0.03, q[0] + 0.03, 0, _dak_y(q[0]) - 0.08, q[1] - 0.03, q[1] + 0.03, m.staal)
	# hangrek voor fietsen langs de voorkant
	b.buis(Vector3(x1 - 0.2, 1.18, z0 + 1.9), Vector3(x1 - 0.2, 1.18, z1 - 0.1), 0.024, 0.024, m.zink, 10)
	for i in 8:
		var z := z0 + 2.2 + i * 0.44
		b.buis(Vector3(x1 - 0.2, 1.18, z), Vector3(x1 - 0.55, 1.24, z), 0.012, 0.012, m.zink, 6)
		b.buis(Vector3(x1 - 0.55, 1.24, z), Vector3(x1 - 0.62, 1.10, z), 0.012, 0.012, m.zink, 6)


## Pionierpalen op stalen armen tegen de zijwand van de loods; de koppen steken onder het dak uit.
func _palenrek() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 18
	var lagen := [[0.10, 6, 3], [0.68, 6, 2], [1.16, 6, 2], [1.62, 6, 2], [2.06, 5, 2], [2.48, 5, 1]]   # [hoogte, naast elkaar, lagen]
	for z in [11.9, 14.0, 16.2]:
		b.doos(-36.44, -36.36, 0, 2.75, z - 0.04, z + 0.04, m.staal)
		for l in lagen:
			b.doos(-36.4, -35.25, l[0] - 0.05, l[0], z - 0.03, z + 0.03, m.staal)
	for l in lagen:
		for r in int(l[2]):
			for i in int(l[1]) - r:
				var d := rng.randf_range(0.055, 0.085)
				var x := -36.26 + i * 0.185 + r * 0.09
				var y: float = l[0] + 0.08 + r * 0.15
				var kop := 10.75 + rng.randf_range(-0.55, 0.5)
				var staart := 16.75 - rng.randf_range(0.0, 1.3)
				var hout: Material = [m.rondhout, m.rondhout, m.paal, m.vers_hout][rng.randi() % 4]
				b.buis(Vector3(x, y, staart), Vector3(x + rng.randf_range(-0.04, 0.04), y, kop), d, d * 0.85, hout, 10)
				b.buis(Vector3(x, y, kop + 0.02), Vector3(x, y, kop - 0.004), d * 0.8, d * 0.8, m.vers_hout, 10)
	# witte plaat achter de onderste palen en grijze pijpen in de hoek
	b.doos(-36.52, -36.46, 0.05, 1.0, 10.15, 11.6, m.wit)
	for i in 3:
		b.buis(Vector3(-35.0 + i * 0.2, 0, 16.85), Vector3(-35.0 + i * 0.2, 2.6, 16.85), 0.08, 0.08, m.zink, 14)


# ================================================================ aanhanger
## Bak van betonplex op een verzinkt onderstel, dissel naar -z (de poort).
func _aanhanger(p: Vector3) -> void:
	var hb := 0.74
	var v := p.z - 1.35      # voorkant bak
	var a := p.z + 1.40
	b.doos(p.x - hb, p.x + hb, 0.50, 0.54, v, a, m.betonplex)
	for x in [-hb, hb]:
		b.doos(p.x + x - 0.012, p.x + x + 0.012, 0.54, 0.88, v, a, m.betonplex)
		for y in [0.52, 0.88]:
			b.doos(p.x + x - 0.025, p.x + x + 0.025, y - 0.025, y + 0.025, v, a, m.zink)
		for z in [v, v + 0.92, v + 1.84, a]:
			b.doos(p.x + x - 0.028, p.x + x + 0.028, 0.48, 0.90, z - 0.025, z + 0.025, m.zink)
	for z in [v, a]:
		b.doos(p.x - hb, p.x + hb, 0.54, 0.88, z - 0.012, z + 0.012, m.betonplex)
		for y in [0.52, 0.88]:
			b.doos(p.x - hb, p.x + hb, y - 0.025, y + 0.025, z - 0.022, z + 0.022, m.zink)
	# voorrek
	for x in [-hb, hb]:
		b.doos(p.x + x - 0.02, p.x + x + 0.02, 0.88, 1.32, v - 0.02, v + 0.02, m.zink)
		b.doos(p.x + x - 0.02, p.x + x + 0.02, 0.88, 1.32, v + 0.90, v + 0.94, m.zink)
		b.doos(p.x + x - 0.02, p.x + x + 0.02, 1.08, 1.12, v, v + 0.92, m.zink)
	for y in [1.10, 1.32]:
		b.doos(p.x - hb, p.x + hb, y - 0.02, y + 0.02, v - 0.02, v + 0.02, m.zink)
	# as, wielen, spatborden
	b.buis(Vector3(p.x - 0.95, 0.32, p.z + 0.15), Vector3(p.x + 0.95, 0.32, p.z + 0.15), 0.035, 0.035, m.staal, 10)
	for k in [-1.0, 1.0]:
		var c := Vector3(p.x + 0.89 * k, 0.32, p.z + 0.15)
		var u := Vector3(0.085 * k, 0, 0)
		b.buis(c - u, c + u, 0.32, 0.32, m.rubber, 28)
		b.buis(c, c + u * 1.06, 0.20, 0.20, m.zink, 20)
		b.buis(c, c + u * 1.12, 0.06, 0.06, m.staal, 12)
		for i in 5:
			var h := TAU * i / 5.0
			var o := Vector3(0, cos(h), sin(h)) * 0.13
			b.buis(c + o, c + o + u * 1.09, 0.028, 0.028, m.staal, 8)
		for i in 9:      # gebogen spatbord
			var h0 := lerpf(-1.45, 1.45, i / 9.0)
			var h1 := lerpf(-1.45, 1.45, (i + 1) / 9.0)
			var q0 := c + Vector3(0, cos(h0), sin(h0)) * 0.39
			var q1 := c + Vector3(0, cos(h1), sin(h1)) * 0.39
			b.vlak([q0 - u * 1.3, q0 + u * 1.3, q1 + u * 1.3, q1 - u * 1.3], Vector3(0, cos((h0 + h1) / 2), sin((h0 + h1) / 2)), m.zink)
	# dissel, kogelkoppeling en neuswiel
	var kop := Vector3(p.x, 0.46, 11.15)
	b.balk(Vector3(p.x, 0.46, p.z), kop, 0.07, 0.07, m.zink)
	for k in [-1.0, 1.0]:
		b.balk(Vector3(p.x + 0.5 * k, 0.46, v), Vector3(p.x, 0.46, v - 0.75), 0.05, 0.06, m.zink)
	b.doos(p.x - 0.05, p.x + 0.05, 0.44, 0.54, 11.0, 11.28, m.staal)
	b.balk(Vector3(p.x, 0.55, 11.3), Vector3(p.x, 0.68, 11.08), 0.025, 0.025, m.staal)
	b.buis(Vector3(p.x + 0.10, 0.16, 11.62), Vector3(p.x + 0.10, 0.80, 11.62), 0.025, 0.025, m.zink, 10)
	b.buis(Vector3(p.x + 0.07, 0.11, 11.62), Vector3(p.x + 0.13, 0.11, 11.62), 0.11, 0.11, m.rubber, 18)
	b.buis(Vector3(p.x + 0.10, 0.80, 11.62), Vector3(p.x + 0.24, 0.83, 11.62), 0.012, 0.012, m.staal, 8)
	# lading: verhuisdoos, blauwe ton op zijn kant, donkere zakken
	b.doos(p.x - 0.05, p.x + 0.42, 0.54, 1.06, v + 0.12, v + 0.62, m.karton)
	b.vlak([Vector3(p.x - 0.05, 1.06, v + 0.12), Vector3(p.x - 0.05, 1.06, v + 0.62), Vector3(p.x - 0.24, 1.18, v + 0.62), Vector3(p.x - 0.24, 1.18, v + 0.12)], Vector3(0.5, 0.8, 0).normalized(), m.karton)
	b.buis(Vector3(p.x - 0.5, 0.80, p.z + 0.15), Vector3(p.x + 0.3, 0.80, p.z + 0.15), 0.25, 0.25, m.tonblauw, 24)
	for q in [[-0.35, 0.75, 0.24], [0.15, 0.80, 0.27], [-0.1, 1.10, 0.2]]:
		_bol(Vector3(p.x + q[0], 0.62, p.z + q[1]), Vector3(q[2] * 1.2, q[2], q[2]), m.donker)


func _bol(c: Vector3, r: Vector3, mat: Material) -> void:
	for j in 4:
		for i in 10:
			var p := []
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var h: float = TAU * q[0] / 10.0
				var y: float = PI * 0.5 * q[1] / 4.0
				p.append(c + Vector3(cos(h) * cos(y), sin(y), sin(h) * cos(y)) * r)
			b.vlak(p, ((p[0] + p[2]) / 2 - c).normalized(), mat)


# ================================================================ losse spullen bij de loods
func _losse_spullen() -> void:
	# pallets naast de aanhanger: een stapel plat, twee rechtop ervoor
	for i in 7:
		_pallet(Transform3D(Basis.IDENTITY, Vector3(-33.0, i * 0.145, 16.25)), m.oud_hout if i % 3 else m.vers_hout)
	for i in 2:
		_pallet(Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(-32.1 + i * 0.16, 0.42, 16.3)), m.vers_hout)
	# pallet in het gras bij de welpenmast
	_pallet(Transform3D(Basis(Vector3.UP, 0.35), Vector3(-31.5, 0.0, 9.95)), m.vers_hout)
	# blauwe ton, zinken emmer, roestige ton
	_ton(Vector3(-34.6, 0, 11.8), 0.29, 0.92, m.tonblauw)
	b.buis(Vector3(-32.75, 0, 11.0), Vector3(-32.75, 0.36, 11.0), 0.13, 0.17, m.zink, 20)
	_ton(Vector3(-35.35, 0, 10.45), 0.23, 0.58, m.roest)
	_kruiwagen(Vector3(-35.95, 0, 10.25))
	# twee bruine banken en een pion
	_bank(Vector3(-35.3, 0, 8.55))
	b.doos(-34.2, -33.86, 0, 0.03, 8.4, 8.74, m.oranje)
	b.buis(Vector3(-34.03, 0.03, 8.57), Vector3(-34.03, 0.30, 8.57), 0.12, 0.065, m.oranje, 16)
	b.buis(Vector3(-34.03, 0.30, 8.57), Vector3(-34.03, 0.38, 8.57), 0.065, 0.05, m.wit, 16)
	b.buis(Vector3(-34.03, 0.38, 8.57), Vector3(-34.03, 0.50, 8.57), 0.05, 0.02, m.oranje, 16)
	# boomstronk bij het fietsenrek
	b.buis(Vector3(-30.9, 0, 11.15), Vector3(-30.88, 0.42, 11.17), 0.24, 0.19, m.paal, 13)
	b.buis(Vector3(-30.88, 0.42, 11.17), Vector3(-30.88, 0.43, 11.17), 0.17, 0.165, m.vers_hout, 13)
	# rode kopstukken van oude vletjes op het dak van de loods, met een grijze plank ernaast
	var dak := MaasgroepSite.SHED
	var y: float = float(dak["h"]) + 0.46
	for q in [[-37.6, 10.7, 0.25], [-38.3, 11.9, -0.3], [-37.7, 13.2, 0.1]]:
		_kopstuk(Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], y - 0.03 * (-37.0 - q[0]), q[1])))
	b.balk(Vector3(-36.9, y - 0.05, 14.3), Vector3(-37.0, y + 0.75, 14.35), 0.2, 0.05, m.zink, Vector3.RIGHT)
	# prullenbak naast de deur van het welpenlokaal
	_ton(Vector3(-38.75, MaasgroepSite.HELLING_H, -2.95), 0.18, 0.5, m.zink)


func _ton(p: Vector3, r: float, h: float, mat: Material) -> void:
	b.buis(p, p + Vector3(0, h, 0), r, r, mat, 26)
	for f in [0.02, 0.35, 0.66, 0.97]:
		b.buis(p + Vector3(0, h * f - 0.015, 0), p + Vector3(0, h * f + 0.015, 0), r * 1.035, r * 1.035, mat, 26)


## Europallet: 1,2 m langs x, 0,8 m langs z, in de assen van t.
func _pallet(t: Transform3D, hout: Material) -> void:
	for z in [-0.35, 0.0, 0.35]:
		_plank(t, Vector3(0, 0.011, z), Vector3(0.6, 0.011, 0.05), hout)
		for x in [-0.53, 0.0, 0.53]:
			_plank(t, Vector3(x, 0.061, z), Vector3(0.07, 0.039, 0.05), hout)
	for x in [-0.53, 0.0, 0.53]:
		_plank(t, Vector3(x, 0.111, 0), Vector3(0.07, 0.011, 0.4), hout)
	for z in [-0.345, -0.172, 0.0, 0.172, 0.345]:
		_plank(t, Vector3(0, 0.133, z), Vector3(0.6, 0.011, 0.055), hout)


func _plank(t: Transform3D, c: Vector3, h: Vector3, mat: Material) -> void:
	b.balk_as(t * c, t.basis.x * h.x, t.basis.y * h.y, t.basis.z * h.z, mat)


## Roestige kruiwagen, rechtop tegen het palenrek gezet (wiel op de grond, handvatten omhoog).
func _kruiwagen(p: Vector3) -> void:
	for k in [-1.0, 1.0]:
		b.buis(p + Vector3(0.10 * k, 0.18, -0.30), p + Vector3(0.27 * k, 1.42, 0.10), 0.018, 0.018, m.roest, 8)
	b.buis(p + Vector3(-0.045, 0.19, -0.33), p + Vector3(0.045, 0.19, -0.33), 0.19, 0.19, m.rubber, 22)
	b.buis(p + Vector3(-0.05, 0.19, -0.33), p + Vector3(0.05, 0.19, -0.33), 0.10, 0.10, m.roest, 14)
	# bak: open naar het rek, dus je ziet de bolle onderkant
	var rand_ := [Vector3(-0.32, 0.30, 0.16), Vector3(0.32, 0.30, 0.16), Vector3(0.32, 1.10, 0.34), Vector3(-0.32, 1.10, 0.34)]
	var bodem := [Vector3(-0.2, 0.45, -0.12), Vector3(0.2, 0.45, -0.12), Vector3(0.2, 0.92, 0.0), Vector3(-0.2, 0.92, 0.0)]
	b.vlak(bodem.map(func(q: Vector3) -> Vector3: return p + q), Vector3(0, 0.2, -1).normalized(), m.roest)
	for i in 4:
		var j := (i + 1) % 4
		var v := [p + rand_[i], p + rand_[j], p + bodem[j], p + bodem[i]]
		var n: Vector3 = (v[1] - v[0]).cross(v[2] - v[0]).normalized()
		b.vlak(v, n if n.dot(v[0] - (p + Vector3(0, 0.68, 0.1))) > 0.0 else -n, m.roest)


## Zware bruine bank: twee schuine wangen met zitting en rugleuning, je kijkt naar het gras (-z).
func _bank(p: Vector3) -> void:
	for k in [-0.72, 0.72]:
		b.balk(p + Vector3(k, 0.0, -0.30), p + Vector3(k, 0.86, 0.36), 0.06, 0.24, m.bruinplaat)
		b.balk(p + Vector3(k, 0.0, 0.34), p + Vector3(k, 0.44, -0.16), 0.06, 0.20, m.bruinplaat)
	b.doos(p.x - 0.88, p.x + 0.88, 0.42, 0.46, p.z - 0.28, p.z + 0.10, m.bruinplaat)
	b.balk(p + Vector3(-0.88, 0.70, 0.17), p + Vector3(0.88, 0.70, 0.17), 0.035, 0.30, m.bruinplaat, Vector3(0, 0.8, 0.6))


## Kopstuk (boeg) van een oud vletje: donkerrood met een gele bies.
func _kopstuk(t: Transform3D) -> void:
	var o := [Vector3(-0.45, 0, -0.42), Vector3(-0.45, 0, 0.42), Vector3(0.55, 0, 0.16), Vector3(0.55, 0, -0.16)]
	var w := [Vector3(-0.5, 0.52, -0.52), Vector3(-0.5, 0.52, 0.52), Vector3(0.75, 0.66, 0.2), Vector3(0.75, 0.66, -0.2)]
	for i in 4:
		var j := (i + 1) % 4
		var n: Vector3 = ((o[i] + o[j]) * Vector3(0.5, 0, 0.5)).normalized()
		b.vlak([t * o[i], t * o[j], t * w[j], t * w[i]], t.basis * n, m.kop)
		var l0: Vector3 = o[i].lerp(w[i], 0.74) + n * 0.012
		var l1: Vector3 = o[j].lerp(w[j], 0.74) + n * 0.012
		var h0: Vector3 = o[i].lerp(w[i], 0.84) + n * 0.012
		var h1: Vector3 = o[j].lerp(w[j], 0.84) + n * 0.012
		b.vlak([t * l0, t * l1, t * h1, t * h0], t.basis * n, m.geel)


# ================================================================ fietsen
func _fietsen() -> void:
	var kl := [Color(0.80, 0.80, 0.80), Color(0.12, 0.12, 0.12), Color(0.16, 0.37, 0.66), Color(0.45, 0.45, 0.45), Color(0.55, 0.12, 0.12), Color(0.15, 0.40, 0.24)]
	_fiets(-30.95, 15.75, Color(0.45, 0.85, 0.05))      # de felgroene mountainbike naast de pallets
	for i in 6:
		_fiets(-30.1 + i * 0.58, 15.9, kl[i])
	# verzinkt fietsenrek op de rand van de tegels en het gras
	var x0 := -30.4
	for z in [11.86, 12.16]:
		b.buis(Vector3(x0, 0.04, z), Vector3(x0 + 3.1, 0.04, z), 0.018, 0.018, m.zink, 8)
	for i in 8:
		var hoog := 0.62 if i % 2 == 0 else 0.42
		for dx in [0.0, 0.09]:
			var x: float = x0 + 0.15 + i * 0.38 + dx
			b.buis(Vector3(x, 0.04, 12.16), Vector3(x, hoog, 12.10), 0.013, 0.013, m.zink, 7)
			b.buis(Vector3(x, hoog, 12.10), Vector3(x, hoog, 11.80), 0.013, 0.013, m.zink, 7)
			b.buis(Vector3(x, hoog, 11.80), Vector3(x, 0.04, 11.86), 0.013, 0.013, m.zink, 7)
		b.buis(Vector3(x0 + 0.15 + i * 0.38, hoog, 11.80), Vector3(x0 + 0.24 + i * 0.38, hoog, 11.80), 0.013, 0.013, m.zink, 7)


func _fiets(x: float, z: float, kleur: Color) -> void:
	var lak := TerreinMaterialen.std(kleur, 0.35, 0.3)
	for q in [-0.52, 0.52]:
		var c := Vector3(x, 0.35, z + q)
		for i in 18:
			var a := TAU * i / 18.0
			var e := TAU * (i + 1) / 18.0
			b.buis(c + Vector3(0, cos(a), sin(a)) * 0.335, c + Vector3(0, cos(e), sin(e)) * 0.335, 0.018, 0.018, m.rubber, 5)
			if i % 3 == 0:
				b.buis(c, c + Vector3(0, cos(a), sin(a)) * 0.32, 0.003, 0.003, m.rvs, 3)
	var v := {"a": Vector3(x, 0.35, z - 0.52), "v": Vector3(x, 0.35, z + 0.52), "t": Vector3(x, 0.30, z - 0.06), "z": Vector3(x, 0.92, z - 0.24), "b": Vector3(x, 0.92, z + 0.33)}
	for q in [["a", "t"], ["t", "z"], ["t", "b"], ["z", "b"], ["a", "z"], ["b", "v"]]:
		b.buis(v[q[0]], v[q[1]], 0.016, 0.016, lak, 7)
	b.buis(v.b, v.b + Vector3(0, 0.16, -0.04), 0.013, 0.013, m.rvs, 6)
	b.buis(v.b + Vector3(-0.28, 0.15, -0.12), v.b + Vector3(0, 0.16, -0.04), 0.012, 0.012, m.rvs, 6)
	b.buis(v.b + Vector3(0.28, 0.15, -0.12), v.b + Vector3(0, 0.16, -0.04), 0.012, 0.012, m.rvs, 6)
	b.doos(x - 0.07, x + 0.07, 1.0, 1.05, z - 0.40, z - 0.14, m.rubber)
	b.doos(x - 0.06, x + 0.06, 0.72, 0.74, z - 0.80, z - 0.36, m.rvs)


# ================================================================ betonnen 18
## De betonnen 18: een lage plaat als "1" en twee hogere ronde schijven als "8". Leesbaar vanaf het gras, met de bovenkant naar de fietsen.
func _achttien(p: Vector3) -> void:
	var groot := p + Vector3(-0.17, 0, -0.30)
	var klein := p + Vector3(-0.14, 0, 0.36)
	b.buis(groot - Vector3(0, 0.05, 0), groot + Vector3(0, 0.34, 0), 0.43, 0.42, m.grijsbeton, 48)
	b.buis(klein - Vector3(0, 0.05, 0), klein + Vector3(0, 0.335, 0), 0.355, 0.345, m.grijsbeton, 44)
	# de 1: recht blok met een vlaggetje linksboven
	b.doos(p.x + 0.12, p.x + 0.50, -0.05, 0.19, p.z - 0.72, p.z + 0.68, m.grijsbeton)
	var v := [Vector2(0.50, 0.68), Vector2(0.64, 0.50), Vector2(0.60, 0.40), Vector2(0.50, 0.42)]
	b.vlak(v.map(func(q: Vector2) -> Vector3: return p + Vector3(q.x, 0.19, q.y)), Vector3.UP, m.grijsbeton)
	for i in 3:
		var n := Vector3(v[i + 1].y - v[i].y, 0, v[i].x - v[i + 1].x).normalized()
		b.vlak([p + Vector3(v[i].x, -0.05, v[i].y), p + Vector3(v[i + 1].x, -0.05, v[i + 1].y), p + Vector3(v[i + 1].x, 0.19, v[i + 1].y), p + Vector3(v[i].x, 0.19, v[i].y)], n if n.x > 0.0 or i == 2 else -n, m.grijsbeton)


# ================================================================ welpenvlaggenmast
## Gelakte houten mast met zwarte voet en groene top; twee schuine armen houden de vlaggenlijnen vrij.
func _welpenmast(p: Vector3) -> void:
	b.buis(p, p + Vector3(0, 0.95, 0), 0.115, 0.112, m.mastzwart, 18)
	b.buis(p + Vector3(0, 0.95, 0), p + Vector3(0, 6.5, 0), 0.105, 0.075, m.mastlak, 18)
	b.buis(p + Vector3(0, 6.5, 0), p + Vector3(0, 8.6, 0), 0.077, 0.06, m.mastgroen, 16)
	for k in [-1.0, 1.0]:      # stalen strippen van de mastvoet
		b.doos(p.x + 0.125 * k - 0.012, p.x + 0.125 * k + 0.012, -0.05, 0.62, p.z - 0.09, p.z + 0.09, m.zink)
	b.buis(p + Vector3(-0.16, 0.42, 0), p + Vector3(0.16, 0.42, 0), 0.014, 0.014, m.staal, 8)
	b.doos(p.x - 0.17, p.x + 0.17, -0.05, 0.03, p.z - 0.17, p.z + 0.17, m.grijsbeton)
	var r := Vector3(0.80, 0, 0.60)
	var top := p + Vector3(0, 8.55, 0)
	for k in [-1.0, 1.0]:
		var arm: Vector3 = p + r * (1.05 * k) + Vector3(0, 8.35, 0)
		b.buis(p + Vector3(0, 7.25, 0), arm, 0.03, 0.022, m.mastgroen, 9)
		b.buis(top, arm, 0.006, 0.006, m.staal, 5)
		# vlaggenlijn heen en terug naar de kikker onder aan de mast, de buitenste hangt slap
		var kikker: Vector3 = p + r * (0.13 * k) + Vector3(0, 1.15, 0)
		b.balk(kikker - Vector3(0, 0.09, 0), kikker + Vector3(0, 0.09, 0), 0.025, 0.03, m.staal)
		_touw(arm, kikker, 0.05)
		_touw(arm + Vector3(0, 0, 0.05), p + r * (0.24 * k) + Vector3(0, 0.35, 0), 0.16)
		_touw(p + r * (0.24 * k) + Vector3(0, 0.35, 0), kikker, 0.12)


func _touw(a: Vector3, c: Vector3, bocht: float) -> void:
	var uit := (a - c) * Vector3(1, 0, 1)
	uit = uit.normalized() * bocht if uit.length() > 0.01 else Vector3.ZERO
	var v := a
	for i in range(1, 11):
		var t := i / 10.0
		var q := a.lerp(c, t) + (uit - Vector3(0, bocht * 0.5, 0)) * 4.0 * t * (1.0 - t)
		b.buis(v, q, 0.008, 0.008, m.touw, 5)
		v = q


# ================================================================ helling naar het welpenlokaal
## Het tegelpaadje loopt langs het welpenlokaal op naar de deur; ronde houten paaltjes houden de rand tegen.
func _helling(grond: Material) -> void:
	var z0 := MaasgroepSite.HELLING_Z0
	var z1 := MaasgroepSite.HELLING_Z1
	var n := 26
	for i in n:
		var za := lerpf(z0, z1, float(i) / n)
		var zb := lerpf(z0, z1, float(i + 1) / n)
		var ya := MaasgroepSite.helling_h(-40.0, za) + 0.006
		var yb := MaasgroepSite.helling_h(-40.0, zb) + 0.006
		var xa := MaasgroepSite.helling_rand(za)
		var xb := MaasgroepSite.helling_rand(zb)
		b.vlak([Vector3(-40.6, ya, za), Vector3(xa, ya, za), Vector3(xb, yb, zb), Vector3(-40.6, yb, zb)], Vector3.UP, grond)
		b.vlak([Vector3(xa, 0, za), Vector3(xb, 0, zb), Vector3(xb, yb, zb), Vector3(xa, ya, za)], Vector3.RIGHT, m.plint)
	# drie hoge paaltjes, een gat, twee hoge, en dan een lage rand die meebuigt naar de gevel
	var p0 := MaasgroepSite.HELLING_PAAL
	for q in [[p0, 0.60], [p0 - 0.25, 0.63], [p0 - 0.50, 0.61], [p0 - 1.10, 0.66], [p0 - 1.35, 0.70]]:
		_paaltje(q[0], q[1], 0.12)
	var i := 0
	var z := p0 - 1.62
	while z > z1 + 0.12:
		_paaltje(z, MaasgroepSite.helling_h(-40.0, z) + 0.05 + 0.025 * float(i % 3), 0.095)
		z -= 0.2
		i += 1
	# planken om het klimopbed
	var c := MaasgroepSite.WELPENBOOM
	for k in [-1.0, 1.0]:
		b.doos(c.x - 1.1, c.x + 1.1, 0, 0.16, c.y + 1.1 * k - 0.02, c.y + 1.1 * k + 0.02, m.oud_hout)
		b.doos(c.x + 1.1 * k - 0.02, c.x + 1.1 * k + 0.02, 0, 0.16, c.y - 1.1, c.y + 1.1, m.oud_hout)
	b.doos(c.x - 1.08, c.x + 1.08, 0.0, 0.10, c.y - 1.08, c.y + 1.08, m.donker)


func _paaltje(z: float, h: float, r: float) -> void:
	var p := Vector3(MaasgroepSite.helling_rand(z) + 0.12, 0, z)
	b.buis(p, p + Vector3(0, h - 0.02, 0), r, r, m.oud_hout, 14)
	b.buis(p + Vector3(0, h - 0.02, 0), p + Vector3(0, h, 0), r, r * 0.86, m.paal, 14)


# ================================================================ klimop en dood blad
func _blaadjes(ouder: Node3D, ruis: Texture2D, wereld: Transform3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1812
	var deel: float = Grafisch.wil("bladeren")
	var c := MaasgroepSite.WELPENBOOM
	var tr := []
	var cu := []
	for i in int(2600 * deel):      # klimop: bolletje van blad rond de stam
		var q := Vector2(rng.randf_range(-1.15, 1.15), rng.randf_range(-1.15, 1.15))
		var d := minf(q.length() / 1.35, 1.0)
		tr.append(_blad(Vector3(c.x + q.x, 0.10 + 0.40 * (1.0 - d * d) * rng.randf_range(0.6, 1.0), c.y + q.y), 0.6, rng.randf_range(0.10, 0.17), rng))
		cu.append(Color(rng.randf(), rng.randf(), 0, 0))
	var bm := TerreinGroen.bladmat(ruis)
	bm.set_shader_parameter("kroon", wereld * Vector3(c.x, -2.0, c.y))
	bm.set_shader_parameter("tint", Vector3(0.36, 0.60, 0.30))
	bm.set_shader_parameter("door", 0.7)
	TerreinGroen.blad_lod(TerreinGroen.veel(ouder, TerreinGroen._blad_simpel(), bm, tr, cu), tr, cu, {})
	# bruin blad: langs de paaltjes, in de hoek bij de deur en op het dak van de overkapping
	tr = []
	cu = []
	for i in int(900 * deel):
		var p := Vector3.ZERO
		match i % 4:
			0:
				var z := rng.randf_range(-3.1, 2.4)
				p = Vector3(MaasgroepSite.helling_rand(z) - absf(rng.randfn(0, 0.5)) - 0.05, 0, z)
			1:
				p = Vector3(rng.randf_range(-40.5, -37.0), 0, -3.2 + absf(rng.randfn(0, 0.3)))
			2:
				p = Vector3(rng.randf_range(-37.5, -34.0), 0, c.y + 1.25 + absf(rng.randfn(0, 0.4)))
			3:
				p = Vector3(rng.randf_range(DAK.x0, DAK.x1), 0, rng.randf_range(DAK.z0, DAK.z1))
				p.y = _dak_y(p.x) + 0.02
		if i % 4 != 3:
			p.y = MaasgroepSite.helling_h(p.x, p.z) + 0.014
		tr.append(_blad(p, 0.10, rng.randf_range(0.07, 0.12), rng))
		cu.append(Color(rng.randf(), rng.randf(), 0, 0))
	var dood: ShaderMaterial = bm.duplicate()
	dood.set_shader_parameter("tint", Vector3(1.05, 0.42, 0.22))
	dood.set_shader_parameter("door", 0.15)
	var mi := TerreinGroen.veel(ouder, TerreinGroen._blad_simpel(), dood, tr, cu, false)
	mi.layers = TerreinGroen.LAAG_KLEIN
	mi.visibility_range_end = 45.0


static func _blad(p: Vector3, wild: float, maat: float, rng: RandomNumberGenerator) -> Transform3D:
	var ba := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randfn(0, wild)) * Basis(Vector3.BACK, rng.randfn(0, wild))
	return Transform3D(ba.scaled(Vector3.ONE * maat), p)
