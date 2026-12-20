class_name AvontuurUitrusting
extends RefCounted
## Alles wat op en aan de Avontuur zit: mast, uitlaten, reddingsboeien, relingen, ankers, lier, bolders, roer,
## houten wrijfpalen, vlag en de gele naam. Hoort bij AvontuurBuilder (die maakt romp en opbouw).

var o: AvontuurBuilder
var b: TerreinBouwer
var t: Dictionary          # terreinmaterialen
var m: Dictionary          # eigen materialen van het schip


func _init(schip: AvontuurBuilder) -> void:
	o = schip
	b = schip.b
	t = schip.tm.m
	m = schip.m


func bouw() -> void:
	_mast()
	_bij_de_hut()
	_achterschip()
	_voordek()
	_ankers()
	_op_het_dak()
	_wrijfpalen()
	_vlag()
	_naam()


static func _dek(x: float) -> float:
	return AvontuurBuilder.dek(AvontuurBuilder.s_van(x))


func _mast() -> void:
	const X := 7.28
	const TOP := 7.9
	b.buis(Vector3(X, 0.8, 0), Vector3(X, TOP, 0), 0.085, 0.05, m.bruin, 14)
	b.buis(Vector3(X, TOP, 0), Vector3(X, TOP + 0.08, 0), 0.06, 0.03, m.bruin, 10)
	b.buis(Vector3(X, 7.05, -0.62), Vector3(X, 7.05, 0.62), 0.018, 0.018, m.wit, 8)
	for zij: float in [-1.0, 1.0]:
		var voet := Vector3(6.3, 2.0, zij * 1.70)
		b.buis(Vector3(X, 7.75, 0), Vector3(X, 7.05, zij * 0.62), 0.006, 0.006, t.rvs, 5)
		b.buis(Vector3(X, 7.05, zij * 0.62), voet, 0.006, 0.006, t.rvs, 5)
	b.buis(Vector3(X, 7.75, 0), Vector3(11.9, AvontuurBuilder.reling(0.975) + 0.05, 0), 0.007, 0.007, t.rvs, 5)
	# toplicht en schijnwerper voor de mast
	for y: float in [5.75, 6.35]:
		b.doos(X + 0.06, X + 0.28, y - 0.10, y - 0.08, -0.10, 0.10, t.staal)
		b.buis(Vector3(X + 0.18, y - 0.08, 0), Vector3(X + 0.18, y + 0.10, 0), 0.075, 0.075, t.lampglas, 14)
		b.buis(Vector3(X + 0.18, y + 0.10, 0), Vector3(X + 0.18, y + 0.16, 0), 0.095, 0.03, t.staal, 14)


func _boei(c: Vector3, n: Vector3) -> void:
	o.v.ring(c, n, 0.27, 0.058, m.oranje, 24 if o.fijn else 12)
	var u := n.cross(Vector3.UP).normalized()
	for k in 4:
		var h := PI * 0.25 + PI * 0.5 * k
		var r := u * cos(h) + Vector3.UP * sin(h)
		var d := u * -sin(h) + Vector3.UP * cos(h)
		b.buis(c + r * 0.27 - d * 0.045, c + r * 0.27 + d * 0.045, 0.063, 0.063, m.wit, 10)


func _bij_de_hut() -> void:
	var x: float = AvontuurBuilder.HUT[1]
	var top := AvontuurBuilder.HUT_TOP
	# twee uitlaten aan stuurboord, voor de hut
	for pijp: Array in [[1.36, 0.10, 3.62], [1.60, 0.055, 3.50]]:
		var z: float = pijp[0]
		var r: float = pijp[1]
		var h: float = pijp[2]
		b.buis(Vector3(x + 0.34, 0.9, z), Vector3(x + 0.34, h, z), r, r, m.rood, 16)
		b.buis(Vector3(x + 0.34, 2.02, z), Vector3(x + 0.34, 2.09, z), r + 0.004, r + 0.004, m.geel if r > 0.08 else m.rood, 16)
		b.buis(Vector3(x + 0.34, h, z), Vector3(x + 0.34, h + 0.10, z), r * 0.75, r * 0.65, t.staal, 12)
		b.balk(Vector3(x + 0.34 - r, h + 0.12, z), Vector3(x + 0.34 + r * 1.3, h + 0.22, z), r * 1.8, 0.015, t.staal)
	# rode beugel voor de hut, met reddingsboei
	var y := 2.36
	b.buis(Vector3(x + 0.42, y, -1.45), Vector3(x + 0.42, y, 1.18), 0.03, 0.03, m.rood, 10)
	for z: float in [-1.45, -0.15, 1.18]:
		b.buis(Vector3(x + 0.42, 0.9, z), Vector3(x + 0.42, y, z), 0.03, 0.03, m.rood, 10)
	_boei(Vector3(x + 0.50, 2.18, -0.72), Vector3(1, 0.12, 0).normalized())
	# dak: twee gele zwaailichten, antennes, navigatielichten
	for z: float in [-0.12, 0.12]:
		b.buis(Vector3(-7.0, top + 0.12, z), Vector3(-7.0, top + 0.22, z), 0.035, 0.03, t.rubber, 10)
		b.buis(Vector3(-7.0, top + 0.22, z), Vector3(-7.0, top + 0.32, z), 0.045, 0.04, m.geel, 12)
	b.buis(Vector3(-7.3, top + 0.1, -1.1), Vector3(-7.3, top + 2.0, -1.1), 0.012, 0.005, m.wit, 6)
	b.buis(Vector3(-7.6, top + 0.1, 0.8), Vector3(-7.6, top + 1.5, 0.8), 0.010, 0.005, m.wit, 6)
	for zij: float in [-1.0, 1.0]:
		b.doos(-5.75, -5.50, 3.05, 3.20, zij * 1.30, zij * 1.43, t.rubber)
		var licht := BinkBuilder._lak(Color(0.0, 0.35, 0.10) if zij > 0.0 else Color(0.65, 0.02, 0.02), 0.2, 0.5)
		b.buis(Vector3(-5.56, 3.07, zij * 1.44), Vector3(-5.56, 3.18, zij * 1.44), 0.045, 0.045, licht, 12)


func _bolder(x: float, z: float) -> void:
	var y := _dek(x)
	b.doos(x - 0.24, x + 0.24, y, y + 0.03, z - 0.09, z + 0.09, m.zwart)
	for dx: float in [-0.14, 0.14]:
		b.buis(Vector3(x + dx, y, z), Vector3(x + dx, y + 0.30, z), 0.06, 0.06, m.zwart, 14)
		b.buis(Vector3(x + dx, y + 0.30, z), Vector3(x + dx, y + 0.33, z), 0.078, 0.078, m.zwart, 14)


func _achterschip() -> void:
	# reling rond de roef achter
	var n := 14
	for zij: float in [-1.0, 1.0]:
		var vorig := Vector3.ZERO
		for i in n + 1:
			var p := o._achter_pt(lerpf(0.10, 1.0, float(i) / n), zij)
			var q := Vector3(p.x, AvontuurBuilder.ACHTER_TOP + 0.48, p.y * 0.95)
			if i > 0:
				b.buis(vorig, q, 0.018, 0.018, t.zink, 8)
			if i % 3 == 0:
				b.buis(q - Vector3(0, 0.48, 0), q, 0.015, 0.015, t.zink, 8)
			vorig = q
		_bolder(-10.9, zij * 1.60 * 0.86)
	b.doos(-9.6, -8.7, AvontuurBuilder.ACHTER_TOP + 0.04, AvontuurBuilder.ACHTER_TOP + 0.20, -0.45, 0.45, m.bruin)
	_boei(Vector3(-11.40, 1.98, 1.02), Vector3(-0.85, 0.1, 0.5).normalized())
	# groot roer: hoge plaat achter de steven, met het gele halfrond dat doorloopt vanaf de romp
	var x1 := -AvontuurBuilder.LEN * 0.5 - 0.13
	var geel_y := AvontuurBuilder.lijn(0.0) + 0.045
	b.buis(Vector3(x1, -0.85, 0), Vector3(x1, 2.15, 0), 0.065, 0.065, m.rood, 12)
	var omtrek := [Vector2(0.0, -0.85), Vector2(1.30, -0.85), Vector2(1.16, 1.30), Vector2(1.05, 1.72), Vector2(0.78, 2.0), Vector2(0.40, 2.12), Vector2(0.0, 2.15)]
	var boog := []
	for i in 17:
		var h := PI * 0.5 * i / 16.0
		boog.append(Vector2(0.98 * cos(h), geel_y - 0.66 * sin(h)))
	boog.append(Vector2(0.0, geel_y))
	for zij: float in [-1.0, 1.0]:
		for laag: Array in [[omtrek, 0.045, m.rood], [boog, 0.049, m.geel]]:
			var p := []
			for q: Vector2 in laag[0]:
				p.append(Vector3(x1 - q.x, q.y, zij * float(laag[1])))
			b._vlak(p, Vector3(0, 0, zij), laag[2])
		for y: float in [0.25, 1.62]:      # roerbeslag
			b.doos(x1 - 1.12, x1 + 0.02, y - 0.03, y + 0.03, zij * 0.045, zij * 0.065, m.rood)
	for i in omtrek.size() - 1:
		var p: Vector2 = omtrek[i]
		var q: Vector2 = omtrek[i + 1]
		var kant := Vector3(-(q - p).y, -(q - p).x, 0.0).normalized()
		if kant.dot(Vector3(-(p + q).x * 0.5 + 0.6, (p + q).y * 0.5 - 0.6, 0)) < 0.0:
			kant = -kant
		b._vlak([Vector3(x1 - p.x, p.y, -0.045), Vector3(x1 - p.x, p.y, 0.045), Vector3(x1 - q.x, q.y, 0.045), Vector3(x1 - q.x, q.y, -0.045)], kant, m.rood)
	b.balk(Vector3(x1 - 0.35, 2.17, 0), Vector3(-11.3, 2.28, 0), 0.10, 0.08, m.zwart)


func _voordek() -> void:
	for zij: float in [-1.0, 1.0]:
		_bolder(8.5, zij * 1.62)
		_bolder(10.7, zij * 1.25)
	# luik
	var y := _dek(8.6)
	b.doos(8.05, 9.25, y - 0.1, y + 0.22, -0.60, 0.60, m.zwart)
	b.doos(8.0, 9.3, y + 0.22, y + 0.27, -0.65, 0.65, m.dek)
	# ankerlier: twee zijstukken, trommel, tandwiel en een slinger
	y = _dek(10.1)
	for zij: float in [-1.0, 1.0]:
		b._vlak([Vector3(9.85, y, zij * 0.40), Vector3(10.45, y, zij * 0.40), Vector3(10.28, y + 0.62, zij * 0.40), Vector3(10.02, y + 0.62, zij * 0.40)], Vector3(0, 0, zij), m.zwart)
		b._vlak([Vector3(9.85, y, zij * 0.35), Vector3(10.45, y, zij * 0.35), Vector3(10.28, y + 0.62, zij * 0.35), Vector3(10.02, y + 0.62, zij * 0.35)], Vector3(0, 0, -zij), m.zwart)
		b.buis(Vector3(10.15, y + 0.46, zij * 0.42), Vector3(10.15, y + 0.46, zij * 0.66), 0.10, 0.12, t.staal, 16)
	b.buis(Vector3(10.15, y + 0.46, -0.36), Vector3(10.15, y + 0.46, 0.36), 0.12, 0.12, t.staal, 16)
	b.buis(Vector3(10.15, y + 0.46, 0.26), Vector3(10.15, y + 0.46, 0.31), 0.24, 0.24, m.zwart, 20)
	b.buis(Vector3(10.10, y + 0.56, -0.44), Vector3(10.35, y + 0.80, -0.44), 0.015, 0.015, t.staal, 8)
	for zij: float in [-1.0, 1.0]:
		b.buis(Vector3(10.2, y + 0.56, zij * 0.18), Vector3(11.75, _dek(11.75) + 0.30, zij * 0.16), 0.022, 0.022, t.staal, 8)
		b.buis(Vector3(11.75, _dek(11.75), zij * 0.16), Vector3(11.75, _dek(11.75) + 0.32, zij * 0.16), 0.05, 0.05, m.zwart, 10)
	# tros op dek en twee balken
	for k in 5:
		o.v.ring(Vector3(9.5, _dek(9.5) + 0.02 + 0.03 * k, 1.12), Vector3.UP, 0.22 - 0.012 * k, 0.018, m.touw, 18)
	b.balk(Vector3(7.5, _dek(7.5) + 0.07, 1.55), Vector3(7.9, _dek(7.9) + 0.07, -0.2), 0.14, 0.13, t.paal)


## Grijs stokanker dat aan beide kanten tegen de boeg hangt.
func _ankers() -> void:
	for zij: float in [-1.0, 1.0]:
		var s := AvontuurBuilder.s_bij(1.12, true)
		var n := AvontuurBuilder.huid_n(s, 1.0, zij)
		var langs := n.cross(Vector3.UP).normalized()
		var top := AvontuurBuilder.huid(s, 1.48, zij) + n * 0.09
		var kroon := AvontuurBuilder.huid(s, 0.86, zij) + n * 0.10
		b.buis(top, kroon, 0.035, 0.045, t.zink, 12)
		b.buis(top + Vector3(0, 0.03, 0) - n * 0.14, top + Vector3(0, 0.03, 0) + n * 0.02, 0.07, 0.07, t.staal, 14)
		b.balk(kroon - langs * 0.26, kroon + langs * 0.26, 0.10, 0.10, t.zink)
		for r: float in [-1.0, 1.0]:
			var c := kroon + langs * r * 0.21
			var punt := c + Vector3(0, 0.50, 0) + langs * r * 0.13 + n * 0.05
			b._vlak([c - langs * 0.10 + n * 0.05, c + langs * 0.10 + n * 0.05, punt], (n + Vector3(0, 0.1, 0)).normalized(), t.zink)
			b._vlak([c - langs * 0.10, c + langs * 0.10, punt - n * 0.03], -n, t.zink)
			for k: float in [-1.0, 1.0]:
				b._vlak([c + langs * 0.10 * k, c + langs * 0.10 * k + n * 0.05, punt, punt - n * 0.03], langs * k, t.zink)


func _op_het_dak() -> void:
	var y := AvontuurBuilder.ROEF_TOP + 0.08
	# gangway en rondhout op het dak
	b.buis(Vector3(-3.8, y + 0.10, 1.15), Vector3(1.4, y + 0.10, 1.25), 0.06, 0.045, t.bord, 12)
	for x: float in [-3.2, 0.8]:
		b.doos(x - 0.05, x + 0.05, y - 0.04, y + 0.05, 1.0, 1.4, t.paal)
	for zij: float in [-1.0, 1.0]:
		b.balk(Vector3(-3.9, y + 0.05, -1.15 + zij * 0.21), Vector3(0.4, y + 0.05, -1.15 + zij * 0.21), 0.035, 0.07, t.zink)
	for k in 15:
		b.doos(-3.75 + 0.29 * k, -3.62 + 0.29 * k, y + 0.02, y + 0.045, -1.35, -0.95, t.zink)
	# opgeschoten touw en een paddenstoelventilator
	for k in 4:
		o.v.ring(Vector3(4.6, y + 0.03 + 0.025 * k, 0.7), Vector3.UP, 0.20 - 0.015 * k, 0.014, m.touw, 18)
	for x: float in [1.2, 4.9]:
		b.buis(Vector3(x, y - 0.02, -0.2), Vector3(x, y + 0.16, -0.2), 0.06, 0.06, m.creme, 12)
		b.buis(Vector3(x, y + 0.16, -0.2), Vector3(x, y + 0.24, -0.2), 0.14, 0.05, m.bruin, 16)
	# boei tegen de voorkant van de roef
	_boei(Vector3(AvontuurBuilder.ROEF[1] + 0.09, 1.62, 1.38), Vector3.RIGHT)


## Houten palen aan een touw langs de romp.
func _wrijfpalen() -> void:
	for zij: float in [-1.0, 1.0]:
		for x: float in [-4.1, 2.2, 6.6]:
			var s := AvontuurBuilder.s_van(x)
			var r := AvontuurBuilder.rand(s, 0.0, zij)
			var uit := Vector3(0, 0, zij * 0.14)
			var top := Vector3(x, r.y - 0.16, r.z) + uit
			b.balk(top + Vector3(-0.05, 0, 0), top + Vector3(0.08, -0.80, 0), 0.13, 0.13, t.paal)
			b.buis(Vector3(x, r.y + 0.04, r.z - zij * 0.08), Vector3(x, r.y + 0.05, r.z + zij * 0.05), 0.016, 0.016, m.touw, 8)
			b.buis(Vector3(x, r.y + 0.05, r.z + zij * 0.05), top + Vector3(-0.04, -0.06, zij * 0.05), 0.016, 0.016, m.touw, 8)
			for k in 3:
				o.v.ring(top + Vector3(-0.03, -0.08 - 0.035 * k, 0), Vector3.UP, 0.085, 0.017, m.touw, 12)


func _vlag() -> void:
	var voet := Vector3(-11.75, 1.55, 0.0)
	var top := voet + Vector3(-0.85, 2.1, 0.0)
	b.buis(voet, top, 0.026, 0.016, t.bord, 10)
	b.buis(top, top + Vector3(-0.02, 0.05, 0), 0.03, 0.03, m.geel, 10)
	var kleuren := []
	for c: Color in [Color(0.62, 0.05, 0.06), Color(0.84, 0.84, 0.82), Color(0.03, 0.11, 0.38)]:
		var k := BinkBuilder._lak(c, 0.85)
		k.cull_mode = BaseMaterial3D.CULL_DISABLED
		kleuren.append(k)
	var langs := (voet - top).normalized()
	var pt := func(u: float, h: float) -> Vector3:      # u = van de stok af, h = langs de stok omlaag (m)
		return top + langs * (0.06 + h) + Vector3(-0.72 * u, -0.62 * u * u - 0.18 * u, 0.10 * sin(u * 7.0 + h * 2.0) * minf(u * 3.0, 1.0))
	for band in 3:
		for i in 14:
			for j in 3:
				var h0 := (band + j / 3.0) * 0.28
				var h1 := (band + (j + 1) / 3.0) * 0.28
				var p := [pt.call(i / 14.0, h0), pt.call((i + 1) / 14.0, h0), pt.call((i + 1) / 14.0, h1), pt.call(i / 14.0, h1)]
				var n: Vector3 = (p[1] - p[0]).cross(p[3] - p[0]).normalized()
				b._vlak(p, n if n.z > 0.0 else -n, kleuren[band])


## AVONTUUR in geel op beide boegen; elke letter volgt de bolling.
func _naam() -> void:
	const TEKST := "AVONTUUR"
	const BREED := [0.26, 0.26, 0.29, 0.30, 0.24, 0.29, 0.29, 0.26]
	const LANG := 2.19
	for zij: float in [-1.0, 1.0]:
		var ver := 0.0
		for i in TEKST.length():
			ver += float(BREED[i]) * 0.5
			var x := 7.35 + ver if zij > 0.0 else 7.35 + LANG - ver
			ver += float(BREED[i]) * 0.5
			var s := AvontuurBuilder.s_van(x)
			var y := (AvontuurBuilder.reling(s) - 0.07 + AvontuurBuilder.lijn(s)) * 0.5
			var n := AvontuurBuilder.huid_n(s, y, zij)
			var rechts := (AvontuurBuilder.huid(s + 0.005, y, zij) - AvontuurBuilder.huid(s - 0.005, y, zij)) * zij
			o.v.letter(o.g, TEKST[i], 0.27, AvontuurBuilder.huid(s, y, zij) + n * 0.02, rechts, n, Color(0.92, 0.72, 0.08))
