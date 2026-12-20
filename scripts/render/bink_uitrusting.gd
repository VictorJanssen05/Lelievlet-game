class_name BinkUitrusting
extends RefCounted
## Alles wat op, in en onder de MS Bink zit: stuurstand, kuip met banken, dekzeil, mastje, bolders, anker, bokken en letters.
## Hoort bij BinkBuilder (die maakt romp, kajuit en stuurhut).

const X0: float = BinkBuilder.KUIP[0]
const X1: float = BinkBuilder.KUIP[1]
const VLOER := BinkBuilder.VLOER

var o: BinkBuilder
var b: TerreinBouwer
var t: Dictionary          # terreinmaterialen
var m: Dictionary          # eigen materialen van de boot


func _init(boot: BinkBuilder) -> void:
	o = boot
	b = boot.b
	t = boot.tm.m
	m = boot.m


func bouw() -> void:
	_stuurstand()
	_op_de_hut()
	_kuip()
	_dekzeil()
	_dekspullen()
	_onderwater()
	_bokken()
	_letters()


static func _rand(x: float) -> float:
	return BinkBuilder.zeeg(BinkBuilder.s_van(x))


func _ring(c: Vector3, as_: Vector3, r: float, dik: float, mat: Material, n := 24) -> void:
	var u := as_.cross(Vector3.UP if absf(as_.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := as_.cross(u)
	for i in n:
		var p := c + (u * cos(TAU * i / n) + v * sin(TAU * i / n)) * r
		var q := c + (u * cos(TAU * (i + 1) / n) + v * sin(TAU * (i + 1) / n)) * r
		b.buis(p, q, dik, dik, mat, 8)


func _stuurstand() -> void:
	var voor := BinkBuilder.HUT_VOOR - 0.07
	b.doos(0.72, voor, 1.16, 1.22, 0.02, 0.95, t.bord)
	b.doos(0.78, voor, VLOER, 1.16, 0.10, 0.92, m.binnen)
	for k in 3:
		b.buis(Vector3(0.95, 1.29, 0.32 + 0.16 * k), Vector3(0.90, 1.30, 0.32 + 0.16 * k), 0.055, 0.055, t.rubber, 14)
		b.buis(Vector3(0.95, 1.20, 0.32 + 0.16 * k), Vector3(0.95, 1.28, 0.32 + 0.16 * k), 0.02, 0.02, t.rubber, 8)
	b.buis(Vector3(0.74, 1.22, 0.14), Vector3(0.69, 1.38, 0.14), 0.010, 0.010, t.rvs, 6)
	b.buis(Vector3(0.69, 1.38, 0.14), Vector3(0.682, 1.41, 0.14), 0.022, 0.022, m.rood, 8)
	# stuurwiel
	var as_ := Vector3(-0.93, 0.36, 0.0).normalized()
	var mid := Vector3(0.60, 1.16, 0.48)
	_ring(mid, as_, 0.20, 0.016, t.bord)
	b.buis(Vector3(0.78, 1.09, 0.48), mid + as_ * 0.02, 0.025, 0.035, t.rvs, 10)
	var dw := as_.cross(Vector3.BACK).normalized()
	for k in 3:
		var h := TAU * k / 3.0 + 0.5
		b.buis(mid, mid + (Vector3.BACK * cos(h) + dw * sin(h)) * 0.20, 0.010, 0.010, t.bord, 6)
	# stuurstoel
	b.buis(Vector3(0.12, VLOER, 0.48), Vector3(0.12, 0.90, 0.48), 0.04, 0.04, t.rvs, 10)
	b.doos(-0.08, 0.32, 0.90, 1.00, 0.27, 0.69, m.leer)
	b.doos(-0.14, -0.07, 1.00, 1.34, 0.27, 0.69, m.leer)


func _op_de_hut() -> void:
	# zwarte kast, zoeklicht, hoorn en antenne
	b.doos(0.02, 0.36, 2.25, 2.46, -0.40, 0.40, t.rubber)
	b.buis(Vector3(0.36, 2.36, -0.25), Vector3(0.37, 2.36, -0.25), 0.06, 0.06, m.rood, 14)
	b.buis(Vector3(0.85, 2.22, 0.55), Vector3(0.85, 2.32, 0.55), 0.02, 0.02, t.rvs, 8)
	b.buis(Vector3(0.78, 2.36, 0.55), Vector3(0.94, 2.36, 0.55), 0.05, 0.085, t.rvs, 16)
	b.buis(Vector3(0.80, 2.28, -0.60), Vector3(1.06, 2.28, -0.60), 0.015, 0.045, t.rvs, 12)
	b.buis(Vector3(-0.10, 2.20, -0.78), Vector3(-0.22, 3.55, -0.78), 0.012, 0.005, m.wit, 6)
	for zij: float in [-1.0, 1.0]:
		b.doos(0.40, 0.56, 2.03, 2.13, zij * 1.0, zij * 1.09, t.rubber)
		b.buis(Vector3(0.50, 2.045, zij * 1.10), Vector3(0.50, 2.115, zij * 1.10), 0.03, 0.03, m.groen if zij > 0.0 else m.rood, 10)
	# luik en handrailing op het kajuitdak
	b.doos(2.15, 2.70, 1.54, 1.60, -0.28, 0.28, m.wit)
	b.doos(2.20, 2.65, 1.60, 1.612, -0.23, 0.23, t.glasdicht)
	for zij: float in [-1.0, 1.0]:
		var p := Vector3(1.45, 1.61, zij * 0.80)
		var q := Vector3(2.75, 1.61, zij * 0.55)
		b.buis(p, q, 0.014, 0.014, t.bord, 8)
		for f: float in [0.03, 0.5, 0.97]:
			b.buis(p.lerp(q, f) - Vector3(0, 0.10, 0), p.lerp(q, f), 0.016, 0.014, t.bord, 6)


func _kuip() -> void:
	# vloer (loopt door in de stuurhut): planken met smalle naden
	const BR := 0.118
	for k in 18:
		var z := BR * (k - 8.5)
		b.doos(X0, BinkBuilder.HUT_VOOR - 0.06, VLOER - 0.03, VLOER, z - BR * 0.5 + 0.004, z + BR * 0.5 - 0.004, t.bord)
	b.doos(X0, BinkBuilder.HUT_VOOR - 0.06, VLOER - 0.05, VLOER - 0.031, -1.25, 1.25, t.rubber)
	for zij: float in [-1.0, 1.0]:
		for i in 10:
			var a0 := lerpf(X0, X1, float(i) / 10.0)
			var a1 := lerpf(X0, X1, float(i + 1) / 10.0)
			var z0 := zij * BinkBuilder.kuip_z(a0)
			var z1 := zij * BinkBuilder.kuip_z(a1)
			var r0 := _rand(a0) + 0.20
			var r1 := _rand(a1) + 0.20
			var d := Vector3(0, 0, zij * 0.035)
			b._vlak([Vector3(a0, VLOER, z0), Vector3(a1, VLOER, z1), Vector3(a1, r1, z1), Vector3(a0, r0, z0)], Vector3(0, 0, -zij), m.binnen)
			b._vlak([Vector3(a0, r0 - 0.25, z0) + d, Vector3(a1, r1 - 0.25, z1) + d, Vector3(a1, r1, z1) + d, Vector3(a0, r0, z0) + d], Vector3(0, 0, zij), m.wit)
			b.balk(Vector3(a0, r0 + 0.012, z0) + d * 0.5, Vector3(a1, r1 + 0.012, z1) + d * 0.5, 0.085, 0.028, t.bord)
		# bank: kist, latten en een kussen
		var zb := zij * (BinkBuilder.kuip_z(-2.0) - 0.23)
		b.doos(-3.45, -0.75, VLOER, 0.70, zb - zij * 0.18, zb + zij * 0.16, m.wit)
		for k in 4:
			var zl := zb + zij * (-0.18 + 0.115 * k)
			b.doos(-3.50, -0.72, 0.70, 0.725, zl - 0.052, zl + 0.052, t.bord)
		b.doos(-2.30, -0.80, 0.725, 0.79, zb - 0.17, zb + 0.15, m.leer)
	# achterschot met bank ervoor
	var za := BinkBuilder.kuip_z(X0)
	var ya := _rand(X0) + 0.20
	b.doos(X0 - 0.035, X0, VLOER, ya, -za, za, m.wit)
	b.doos(X0 - 0.06, X0 + 0.025, ya, ya + 0.028, -za - 0.03, za + 0.03, t.bord)
	b.doos(-3.94, -3.56, VLOER, 0.66, -0.70, 0.70, m.wit)
	b.doos(-3.94, -3.52, 0.66, 0.69, -0.72, 0.72, t.bord)
	# motorkist
	b.doos(-2.30, -1.35, VLOER, 0.72, -0.30, 0.30, m.wit)
	b.doos(-2.34, -1.31, 0.72, 0.75, -0.34, 0.34, t.bord)


## Punt op het dekzeil: l = 0 (stuurhut) .. 1 (achter de spiegel), u = -1 (bakboord) .. 1 (stuurboord).
## Het zeil ligt over de nok, valt over het gangboord en hangt tot onder de bies; achter zakt het voor de spiegel langs.
func _zeil_pt(l: float, u: float) -> Vector3:
	var x := lerpf(-0.12, -4.90, minf(l / 0.88, 1.0))
	var s := BinkBuilder.s_van(x)
	var rand := BinkBuilder.zeeg(s)
	var br := BinkBuilder.breed(s)
	var au := absf(u)
	var nok := lerpf(2.25, 2.02, minf(l / 0.75, 1.0)) - 0.35 * smoothstep(0.62, 0.88, l)
	var laag := rand - lerpf(0.10, 0.42, smoothstep(0.0, 0.8, l)) + 0.05 * sin(l * 31.0)
	var y: float
	var z: float
	if au < 0.45:        # dak
		var f := au / 0.45
		z = f * lerpf(1.03, br * 0.80, minf(l * 1.6, 1.0))
		y = nok - 0.17 * f * f
	elif au < 0.82:      # schuin naar het gangboord
		var f := (au - 0.45) / 0.37
		z = lerpf(lerpf(1.03, br * 0.80, minf(l * 1.6, 1.0)), br + 0.05, f)
		y = lerpf(nok - 0.17, rand + 0.07, f) - 0.10 * sin(PI * f) * minf(l * 4.0, 1.0)
	else:                # rand over de romp
		var f := (au - 0.82) / 0.18
		z = br + 0.05 + 0.02 * sin(f * PI)
		y = lerpf(rand + 0.07, laag, f)
	var val := smoothstep(0.86, 1.0, l)      # achterkant: recht omlaag voor de spiegel
	y = lerpf(y, minf(y, laag), val)
	# plooien: fijne kreukels, en grote vouwen die schuin naar de rand lopen
	var k := 0.016 * sin(x * 13.0 + u * 5.0) * sin(u * 17.0 + x * 3.0) + 0.011 * sin(x * 37.0 - u * 21.0) + 0.028 * sin(x * 5.2 + au * 6.0) * minf(au * 1.6, 1.0)
	k *= minf(l * 8.0, 1.0)
	return Vector3(x - 0.02 * val - k * val, y + k * (1.0 - au) * (1.0 - val), signf(u) * (z + k * au) * lerpf(1.0, 0.97, val))


## Blauw dekzeil over de hele kuip, zoals de Bink op de kant staat.
func _dekzeil() -> void:
	var nl := 70 if o.fijn else 26
	var nu := 64 if o.fijn else 26
	var net := []
	for i in nl + 1:
		var rij := PackedVector3Array()
		for j in nu + 1:
			rij.append(_zeil_pt(float(i) / nl, -1.0 + 2.0 * j / nu))
		net.append(rij)
	var norm := func(i: int, j: int) -> Vector3:
		var dl: Vector3 = net[mini(i + 1, nl)][j] - net[maxi(i - 1, 0)][j]
		var du: Vector3 = net[i][mini(j + 1, nu)] - net[i][maxi(j - 1, 0)]
		var n := du.cross(dl).normalized()
		var uit := Vector3(-0.8 if i > nl * 0.86 else 0.0, 0.5, -1.0 + 2.0 * j / nu)
		return n if n.dot(uit) >= 0.0 else -n
	for i in nl:
		for j in nu:
			var p := [net[i][j], net[i + 1][j], net[i + 1][j + 1], net[i][j + 1]]
			var nn := [norm.call(i, j), norm.call(i + 1, j), norm.call(i + 1, j + 1), norm.call(i, j + 1)]
			b._vlak(p, (nn[0] + nn[1] + nn[2] + nn[3]).normalized(), m.zeil, nn)
	# lijntjes van de zeilrand onder de romp door
	for l: float in [0.16, 0.34, 0.52, 0.70]:
		for zij: float in [-1.0, 1.0]:
			var p := _zeil_pt(l, zij)
			var s := BinkBuilder.s_van(p.x)
			b.buis(p, BinkBuilder.huid(s, -0.05, zij) + Vector3(0, 0, zij * 0.012), 0.006, 0.006, m.bies, 5)
			_ring(p + Vector3(0, 0.02, zij * 0.004), Vector3(0, 0, 1), 0.016, 0.005, t.rvs, 8)


## Waar de boot op staat: stapels balken onder de kiel en schuine stutten met een klos tegen de kim.
func _bokken() -> void:
	const GROND := -BinkBuilder.OP_DE_KANT
	for x: float in [-3.1, -0.6, 1.9]:
		var kiel := BinkBuilder.kiel(BinkBuilder.s_van(x))
		var h := (kiel - GROND) / 3.0
		for k in 3:
			var y := GROND + h * (k + 0.5)
			if k % 2 == 0:
				for dx: float in [-0.14, 0.14]:
					b.doos(x + dx - 0.07, x + dx + 0.07, y - h * 0.5, y + h * 0.5, -0.55, 0.55, t.paal)
			else:
				for dz: float in [-0.35, 0.35]:
					b.doos(x - 0.30, x + 0.30, y - h * 0.5, y + h * 0.5, dz - 0.08, dz + 0.08, t.paal)
	for x: float in [-3.4, -1.2, 1.3]:
		for zij: float in [-1.0, 1.0]:
			var s := BinkBuilder.s_van(x)
			var raak := BinkBuilder.huid(s, -0.22, zij)
			var voet := Vector3(x, GROND + 0.04, raak.z + zij * 0.42)
			b.balk(voet, raak + Vector3(0, -0.02, zij * 0.05), 0.09, 0.09, t.paal)
			b.balk_as(raak + Vector3(0, 0, zij * 0.03), Vector3(0.14, 0, 0), BinkBuilder.huid_n(s, -0.22, zij).cross(Vector3.RIGHT) * 0.10, BinkBuilder.huid_n(s, -0.22, zij) * 0.03, t.bord)
			b.doos(x - 0.16, x + 0.16, GROND, GROND + 0.04, voet.z - 0.16, voet.z + 0.16, t.paal)


func _bolder(x: float, z: float) -> void:
	var y := _rand(x) - 0.015
	b.doos(x - 0.12, x + 0.12, y, y + 0.015, z - 0.06, z + 0.06, t.rvs)
	for dx: float in [-0.065, 0.065]:
		b.buis(Vector3(x + dx, y, z), Vector3(x + dx, y + 0.13, z), 0.026, 0.026, t.rvs, 12)
		b.buis(Vector3(x + dx, y + 0.13, z), Vector3(x + dx, y + 0.145, z), 0.036, 0.036, t.rvs, 12)


func _dekspullen() -> void:
	for zij: float in [-1.0, 1.0]:
		_bolder(-4.35, zij * 0.85)
		_bolder(-0.55, zij * 1.40)
	_bolder(4.02, 0.0)
	# anker op de boegrol
	var yb := _rand(4.6)
	b.doos(4.35, 4.82, yb + 0.03, yb + 0.06, -0.06, 0.06, t.zink)
	b.buis(Vector3(4.80, yb + 0.07, -0.05), Vector3(4.80, yb + 0.07, 0.05), 0.035, 0.035, t.rubber, 10)
	b.buis(Vector3(4.25, yb + 0.09, 0.0), Vector3(4.84, yb + 0.09, 0.0), 0.018, 0.018, t.zink, 8)
	for zij: float in [-1.0, 1.0]:
		b._vlak([Vector3(4.84, yb + 0.10, 0.0), Vector3(4.92, yb - 0.10, zij * 0.02), Vector3(4.82, yb - 0.16, zij * 0.15), Vector3(4.80, yb - 0.02, zij * 0.10)], Vector3(0.8, 0.1, zij * 0.5).normalized(), t.zink)
	# gestreken mastje: bokje voor op de kajuit, mast schuin naar achteren
	for zij: float in [-1.0, 1.0]:
		b.buis(Vector3(2.80, 1.50, zij * 0.26), Vector3(2.95, 1.92, 0.0), 0.022, 0.022, m.wit, 8)
	b.buis(Vector3(3.12, 1.97, 0.0), Vector3(1.32, 1.62, 0.0), 0.030, 0.038, m.wit, 12)
	b.buis(Vector3(3.12, 1.97, 0.0), Vector3(3.18, 1.98, 0.0), 0.034, 0.034, t.lampglas, 10)
	# opgeschoten landvast op het voordek en pikhaak langs de kajuit
	for k in 4:
		_ring(Vector3(3.92, _rand(3.92) + 0.005 + 0.022 * k, 0.26), Vector3.UP, 0.12 - 0.008 * k, 0.011, m.bies, 18)
	b.buis(Vector3(1.35, 1.10, -1.27), Vector3(2.90, 1.24, -1.03), 0.014, 0.014, t.bord, 8)
	b.buis(Vector3(-4.74, 0.22, -0.7), Vector3(-4.80, 0.22, -0.7), 0.04, 0.04, t.rubber, 12)   # uitlaat


func _onderwater() -> void:
	b.doos(-4.60, -4.20, -0.72, -0.10, -0.02, 0.02, m.onder)
	b.buis(Vector3(-3.3, -0.40, 0), Vector3(-4.02, -0.45, 0), 0.03, 0.025, t.staal, 8)
	for k in 3:
		var r := Vector3(0, cos(TAU * k / 3.0), sin(TAU * k / 3.0))
		var q := r.cross(Vector3.RIGHT)
		var c := Vector3(-4.0, -0.45, 0)
		b._vlak([c - q * 0.03, c + r * 0.13 - q * 0.08 + Vector3(0.04, 0, 0), c + r * 0.19, c + r * 0.13 + q * 0.08 - Vector3(0.04, 0, 0), c + q * 0.03], Vector3.LEFT, t.kop)


# ================================================================ letters
func _letter(tekst: String, hoog: float, pos: Vector3, rechts: Vector3, n: Vector3) -> void:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Cambria", "DejaVu Serif", "Liberation Serif", "serif"])
	f.font_weight = 700
	f.generate_mipmaps = true
	var l := Label3D.new()
	l.font = f
	l.text = tekst
	l.font_size = 96
	l.pixel_size = hoog / 67.0       # hoofdletters zijn ongeveer 0,7 x de lettergrootte
	l.modulate = Color(0.86, 0.86, 0.84)
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var op := n.cross(rechts).normalized()
	l.transform = Transform3D(Basis(op.cross(n).normalized(), op, n), pos)
	o.g.add_child(l)


func _letters() -> void:
	const TEKST := "ARM-24"
	const STAP := [0.0, 0.145, 0.30, 0.425, 0.53, 0.65]
	for zij: float in [-1.0, 1.0]:
		# registratie: elke letter volgt de bolling van de boeg
		for i in TEKST.length():
			var x := 4.05 - float(STAP[i]) if zij < 0.0 else 4.05 - 0.65 + float(STAP[i])
			var s := BinkBuilder.s_van(x) + 0.012
			var y := BinkBuilder.zeeg(s) - 0.27
			var n := BinkBuilder.huid_n(s, y, zij)
			var rechts := (BinkBuilder.huid(s + 0.01, y, zij) - BinkBuilder.huid(s - 0.01, y, zij)) * zij
			_letter(TEKST[i], 0.155, BinkBuilder.huid(s, y, zij) + n * 0.006, rechts, n)
		# naambord op de stuurhut
		var nb := BinkBuilder.hut_n(zij)
		var mid := Vector3(0.40, 1.27, zij * o.hut_z(1.27))
		for laag: Array in [[0.80, 0.225, 0.010, m.bies], [0.775, 0.20, 0.016, m.bord]]:
			b.balk_as(mid + nb * float(laag[2]) * 0.5, Vector3(float(laag[0]) * 0.5, 0, 0), nb.cross(Vector3.RIGHT) * float(laag[1]) * 0.5, nb * float(laag[2]) * 0.5, laag[3])
		_letter("MS BINK", 0.105, mid + nb * 0.021, Vector3.RIGHT * zij, nb)
