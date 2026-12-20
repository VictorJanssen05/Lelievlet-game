class_name BinkBuilder
extends RefCounted
## MS Bink, de motorkruiser van Maasgroep 18, naar de foto's: donkerblauwe ronde romp met witte biezen, "ARM-24" op
## de boeg, witte kajuit met afgeronde ramen in zwart rubber, stuurhut met zonneklep en naambord, gestreken mastje,
## kuip met houten banken onder een blauw dekzeil. Hij staat op de kant, op bokken. Assen: +X = boeg, +Y = omhoog (0 = waterlijn), +Z = stuurboord.
## De romplijnen staan hier; dekspullen, kuip en letters in BinkUitrusting.

const LEN := 9.5
const BEAM := 3.1
const VLOER := 0.32          # kuipvloer, ruim boven het water
const KUIP := [-3.95, -0.30]
const HUT_VOOR := 1.22       # voorkant stuurhut onderaan
const HUT_TOP := 2.15
const OP_DE_KANT := 1.02     # waterlijn boven de grond als hij op de bokken staat

var g := Node3D.new()
var b := TerreinBouwer.new()
var tm: TerreinMaterialen
var fijn := true
var m := {}


func build(mat: TerreinMaterialen) -> Node3D:
	g.name = "MSBink"
	tm = mat
	fijn = Grafisch.wil("detail")
	b.facet = tm.facetten()
	_materialen()
	_romp()
	_dek()
	_kajuit()
	_stuurhut()
	BinkUitrusting.new(self).bouw()
	b.klaar(g)
	return g


static func _lak(c: Color, ruw: float, glans := 0.0) -> StandardMaterial3D:
	var s := TerreinMaterialen.std(c, ruw)
	if glans > 0.0:
		s.clearcoat_enabled = true
		s.clearcoat = glans
		s.clearcoat_roughness = 0.12
	return s


func _materialen() -> void:
	m.blauw = _lak(Color(0.040, 0.085, 0.27), 0.34, 0.6)
	m.wit = _lak(Color(0.80, 0.80, 0.76), 0.42, 0.25)
	m.bies = _lak(Color(0.82, 0.82, 0.80), 0.5)
	m.onder = _lak(Color(0.20, 0.045, 0.035), 0.85)
	m.dek = _lak(Color(0.50, 0.54, 0.56), 0.92)
	m.binnen = _lak(Color(0.70, 0.69, 0.64), 0.65)
	m.zeil = _lak(Color(0.07, 0.25, 0.66), 0.7)
	m.zeil.backlight_enabled = true      # de zon schijnt door het doek
	m.zeil.backlight = Color(0.06, 0.16, 0.36)
	m.gordijn = _lak(Color(0.27, 0.29, 0.29), 0.10)
	m.leer = _lak(Color(0.05, 0.08, 0.16), 0.6)
	m.bord = _lak(Color(0.05, 0.07, 0.085), 0.5)
	m.rood = _lak(Color(0.65, 0.02, 0.02), 0.2, 0.5)
	m.groen = _lak(Color(0.0, 0.35, 0.10), 0.2, 0.5)
	var r := _lak(Color(0.10, 0.14, 0.15, 0.38), 0.04)
	r.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	r.metallic_specular = 0.8
	m.ruit = r


# ================================================================ lijnen van de romp (s: 0 = spiegel, 1 = boeg)
static func s_van(x: float) -> float:
	return clampf((x + LEN * 0.5) / LEN, 0.0, 1.0)


## Halve breedte op dekhoogte.
static func breed(s: float) -> float:
	var f := 1.0 - 0.17 * pow((0.45 - s) / 0.45, 2.0) if s < 0.45 else 1.0 - pow((s - 0.45) / 0.55, 2.4)
	return maxf(BEAM * 0.5 * f, 0.025)


## Hoogte van de dekrand.
static func zeeg(s: float) -> float:
	return 0.80 + 0.55 * pow(maxf(s - 0.15, 0.0) / 0.85, 1.6) + 0.05 * pow(maxf(0.15 - s, 0.0) / 0.15, 2.0)


static func kiel(s: float) -> float:
	return -0.62 + 0.34 * pow(maxf(0.35 - s, 0.0) / 0.35, 1.6)


## Halve binnenmaat van de kuip (binnen het gangboord).
static func kuip_z(x: float) -> float:
	return breed(s_van(x)) - 0.30


## Punt op de romp op hoogte y, zijkant `zij` (+1 = stuurboord).
static func huid(s: float, y: float, zij: float) -> Vector3:
	var ys := zeeg(s)
	var val := clampf((ys - y) / (ys - kiel(s)), 0.0, 1.0)
	var n := lerpf(3.2, 1.32, smoothstep(0.42, 1.0, s))
	var z := breed(s) * pow(maxf(1.0 - pow(val, n), 0.0), 1.0 / n)
	var x := -LEN * 0.5 + LEN * s - 1.3 * pow(val, 1.7) * smoothstep(0.5, 1.0, s)
	return Vector3(x, y, z * zij)


static func huid_n(s: float, y: float, zij: float) -> Vector3:
	var s0 := maxf(s - 0.01, 0.0)
	var s1 := minf(s + 0.01, 1.0)
	var y0 := clampf(y - 0.015, kiel(s) + 0.002, zeeg(s) - 0.03)
	var n := (huid(s1, y, zij) - huid(s0, y, zij)).cross(huid(s, y0 + 0.028, zij) - huid(s, y0, zij)).normalized()
	return -n if n.z * zij < 0.0 else n


static func _lijn(s: float) -> float:
	return zeeg(s) - lerpf(0.34, 0.50, s)


## Grenzen tussen de kleurbanen, van boven naar onder.
static func _grens(k: int, s: float) -> float:
	match k:
		0: return zeeg(s)
		1: return _lijn(s)
		2: return _lijn(s) - 0.035
		3: return 0.13
		4: return 0.085
	return kiel(s)


func _romp() -> void:
	var kleur := [m.blauw, m.bies, m.blauw, m.bies, m.onder]
	var rijen := [4, 1, 4, 1, 7]
	var nx := 44 if fijn else 18
	for k in 5:
		for j: int in rijen[k]:
			var f0: float = float(j) / rijen[k]
			var f1: float = float(j + 1) / rijen[k]
			if k == 4:      # dichter bij de kiel meer rijen
				f0 = sin(f0 * PI * 0.5)
				f1 = sin(f1 * PI * 0.5)
			for zij: float in [-1.0, 1.0]:
				for i in nx:
					var s0 := 1.0 - pow(1.0 - float(i) / nx, 1.35)
					var s1 := 1.0 - pow(1.0 - float(i + 1) / nx, 1.35)
					var p := []
					var nn := []
					for q: Vector2 in [Vector2(s0, f0), Vector2(s1, f0), Vector2(s1, f1), Vector2(s0, f1)]:
						var y := lerpf(_grens(k, q.x), _grens(k + 1, q.x), q.y)
						p.append(huid(q.x, y, zij))
						nn.append(huid_n(q.x, y, zij))
					b._vlak(p, (nn[0] + nn[2]).normalized(), kleur[k], nn)
			var ya := lerpf(_grens(k, 0.0), _grens(k + 1, 0.0), f0)
			var yb := lerpf(_grens(k, 0.0), _grens(k + 1, 0.0), f1)
			b._vlak([huid(0, ya, -1), huid(0, ya, 1), huid(0, yb, 1), huid(0, yb, -1)], Vector3.LEFT, kleur[k])
	for zij: float in [-1.0, 1.0]:
		_langs(zij, -0.055, 0.030, m.bies)      # witte stootrand
		_langs(zij, 0.045, 0.026, m.blauw)      # blauwe voetrail
	for r: Array in [[-0.055, 0.030, m.bies], [0.045, 0.026, m.blauw]]:
		b.buis(Vector3(-LEN * 0.5, zeeg(0.0) + r[0], -breed(0.0)), Vector3(-LEN * 0.5, zeeg(0.0) + r[0], breed(0.0)), r[1], r[1], r[2], 8)


## Buis langs de dekrand, `op` meter boven de zeeg.
func _langs(zij: float, op: float, r: float, mat: Material) -> void:
	var n := 36 if fijn else 14
	var vorig := Vector3.ZERO
	for i in n + 1:
		var s := float(i) / n
		var p := huid(s, zeeg(s), zij) + Vector3(0, op, 0)
		if i > 0:
			b.buis(vorig, p, r, r, mat, 8 if fijn else 5)
		vorig = p


func _dek() -> void:
	var xs := []
	for i in 41:
		xs.append(-LEN * 0.5 + LEN * float(i) / 40.0)
	xs.append_array(KUIP)
	xs.append(HUT_VOOR)
	xs.sort()
	for i in xs.size() - 1:
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		if x1 - x0 < 1e-4:
			continue
		var open := x0 >= KUIP[0] - 0.001 and x1 <= HUT_VOOR + 0.001
		var y0 := zeeg(s_van(x0)) - 0.015
		var y1 := zeeg(s_van(x1)) - 0.015
		for zij: float in [-1.0, 1.0]:
			var i0 := kuip_z(x0) if open else 0.0
			var i1 := kuip_z(x1) if open else 0.0
			b._vlak([Vector3(x0, y0, zij * i0), Vector3(x0, y0, zij * breed(s_van(x0))), Vector3(x1, y1, zij * breed(s_van(x1))), Vector3(x1, y1, zij * i1)], Vector3.UP, m.dek)


# ================================================================ kajuit
const KAJ_VOOR := 3.74


func _kaj_w(x: float) -> float:
	return maxf(breed(s_van(x)) - 0.30, 0.12) * (1.0 - 0.45 * pow(clampf((x - 3.1) / 0.64, 0.0, 1.0), 2.2))


## (voet, hoogte) van de kajuitwand; vooraan loopt hij rond af.
func _kaj(x: float) -> Vector2:
	var voet := zeeg(s_van(x)) - 0.03
	var f := clampf((KAJ_VOOR - x) / 0.48, 0.0, 1.0)
	return Vector2(voet, maxf((1.50 + 0.02 * (x - HUT_VOOR) - voet) * sqrt(f * (2.0 - f)), 0.004))


func _kaj_pt(x: float, th: float) -> Vector3:
	var w := _kaj_w(x)
	var k := _kaj(x)
	var z := w * signf(cos(th)) * pow(absf(cos(th)), 0.24)
	return Vector3(x, k.x + k.y * pow(maxf(sin(th), 0.0), 0.24) + 0.05 * (1.0 - pow(z / w, 2.0)) * minf(k.y * 3.0, 1.0), z)


func _kaj_n(x: float, th: float) -> Vector3:
	var xa := minf(x + 0.01, KAJ_VOOR - 0.001)
	var ta := clampf(th, 0.03, PI - 0.03)
	if absf(ta - PI * 0.5) < 0.03:
		ta = PI * 0.5 + 0.03
	var n := (_kaj_pt(xa, ta) - _kaj_pt(xa - 0.02, ta)).cross(_kaj_pt(x, ta + 0.02) - _kaj_pt(x, ta - 0.02)).normalized()
	return n if n.dot(Vector3(0.0, 0.7, cos(th))) >= 0.0 else -n


func _kajuit() -> void:
	var nx := 30 if fijn else 12
	var nt := 28 if fijn else 12
	var hoek := func(j: int) -> float:
		var f := 1.0 - 2.0 * j / nt
		return PI * 0.5 - PI * 0.5 * signf(f) * pow(absf(f), 0.8)
	for i in nx:
		var x0 := lerpf(KAJ_VOOR, HUT_VOOR - 0.06, pow(float(i) / nx, 1.5))
		var x1 := lerpf(KAJ_VOOR, HUT_VOOR - 0.06, pow(float(i + 1) / nx, 1.5))
		for j in nt:
			var t0: float = hoek.call(j)
			var t1: float = hoek.call(j + 1)
			var nn := [_kaj_n(x0, t0), _kaj_n(x1, t0), _kaj_n(x1, t1), _kaj_n(x0, t1)]
			b._vlak([_kaj_pt(x0, t0), _kaj_pt(x1, t0), _kaj_pt(x1, t1), _kaj_pt(x0, t1)], (nn[0] + nn[1] + nn[2] + nn[3]).normalized(), m.wit, nn)
	# ramen: rubber lijst en glas, gebogen mee met de wand
	for raam: Array in [[2.72, 0.70, 0.215], [1.72, 0.74, 0.27]]:
		for zij: float in [-1.0, 1.0]:
			var k := _kaj(raam[0])
			var mid := Vector2(raam[0], k.x + k.y * 0.52)
			var h := Vector2(raam[1], raam[2]) * 0.5
			var vorm := _rond([mid + Vector2(-h.x, -h.y), mid + Vector2(h.x, -h.y), mid + Vector2(h.x, h.y), mid + Vector2(-h.x, h.y)], h.y * 0.85)
			var op := func(p: Vector2, uit: float) -> Vector3:
				var kk := _kaj(p.x)
				var f := clampf((p.y - kk.x) / kk.y, 0.0, 0.97)
				return Vector3(p.x, p.y, zij * (_kaj_w(p.x) * pow(1.0 - pow(f, 8.33), 0.12) + uit))
			_lijst(vorm, op, Vector3(0, 0, zij), 0.030, 0.016)
			_schijf(vorm, op, Vector3(0, 0, zij), 0.008, m.gordijn)


# ================================================================ vormen met een raam erin
## Veelhoek met afgeronde hoeken.
func _rond(h: Array, r: float) -> Array:
	var uit := []
	var n := h.size()
	var stap := 6 if fijn else 3
	for i in n:
		var p: Vector2 = h[i]
		var a: Vector2 = p + ((h[(i + n - 1) % n] as Vector2) - p).limit_length(r)
		var c: Vector2 = p + ((h[(i + 1) % n] as Vector2) - p).limit_length(r)
		for k in stap + 1:
			var t := float(k) / stap
			uit.append(a.lerp(p, t).lerp(p.lerp(c, t), t))
	return uit


static func _mid(v: Array) -> Vector2:
	var c := Vector2.ZERO
	for p: Vector2 in v:
		c += p
	return c / v.size()


## Waar de straal uit c onder `hoek` de veelhoek raakt.
static func _straal(v: Array, c: Vector2, hoek: float) -> Vector2:
	var ver := c + Vector2(cos(hoek), sin(hoek)) * 20.0
	var beste := c
	for i in v.size():
		var q: Variant = Geometry2D.segment_intersects_segment(c, ver, v[i], v[(i + 1) % v.size()])
		if q != null and c.distance_to(q) > c.distance_to(beste):
			beste = q
	return beste


func _schijf(vorm: Array, op: Callable, n: Vector3, uit: float, mat: Material) -> void:
	var c := _mid(vorm)
	for i in vorm.size():
		b._vlak([op.call(c, uit), op.call(vorm[i], uit), op.call(vorm[(i + 1) % vorm.size()], uit)], n, mat)


## Rubber raamlijst van `br` breed die `dik` uitsteekt.
func _lijst(vorm: Array, op: Callable, n: Vector3, br: float, dik: float) -> void:
	var c := _mid(vorm)
	for i in vorm.size():
		var p: Vector2 = vorm[i]
		var q: Vector2 = vorm[(i + 1) % vorm.size()]
		if p.distance_to(q) < 1e-5:
			continue
		var pb := p + (p - c).normalized() * br
		var qb := q + (q - c).normalized() * br
		var pm := p.lerp(pb, 0.5)
		var qm := q.lerp(qb, 0.5)
		var zij: Vector3 = (op.call(pb, 0.0) - op.call(p, 0.0)).normalized()
		b._vlak([op.call(p, 0.0), op.call(q, 0.0), op.call(qm, dik), op.call(pm, dik)], (n - zij).normalized(), tm.m.rubber)
		b._vlak([op.call(pm, dik), op.call(qm, dik), op.call(qb, -0.002), op.call(pb, -0.002)], (n + zij).normalized(), tm.m.rubber)


## Vlakke wand met raamopening: buitenkant, binnenkant, dagkant, rubber en glas.
func _wand(buiten: Array, raam: Array, op: Callable, n: Vector3) -> void:
	const D := 0.035
	var c := _mid(raam)
	var hoeken := []
	for p: Vector2 in buiten + raam:
		hoeken.append(fposmod((p - c).angle(), TAU))
	hoeken.sort()
	for i in hoeken.size():
		var h0: float = hoeken[i]
		var h1: float = hoeken[(i + 1) % hoeken.size()]
		if absf(h1 - h0) < 1e-4:
			continue
		var r0 := _straal(raam, c, h0)
		var r1 := _straal(raam, c, h1)
		var w0 := _straal(buiten, c, h0)
		var w1 := _straal(buiten, c, h1)
		b._vlak([op.call(r0, 0.0), op.call(r1, 0.0), op.call(w1, 0.0), op.call(w0, 0.0)], n, m.wit)
		b._vlak([op.call(r0, -D), op.call(r1, -D), op.call(w1, -D), op.call(w0, -D)], -n, m.binnen)
		b._vlak([op.call(r0, 0.0), op.call(r1, 0.0), op.call(r1, -D), op.call(r0, -D)], (op.call(c, 0.0) - op.call(r0, 0.0)).normalized(), tm.m.rubber)
	_lijst(raam, op, n, 0.032, 0.016)
	_schijf(raam, op, n, -0.018, m.ruit)


# ================================================================ stuurhut
func hut_z(y: float) -> float:
	return lerpf(_kaj_w(HUT_VOOR), 1.00, clampf((y - 0.95) / 1.2, 0.0, 1.0))


static func hut_n(zij: float) -> Vector3:
	return Vector3(0, 0.117, zij).normalized()


func _stuurhut() -> void:
	const TOP := HUT_TOP
	const RUIT := 1.48           # onderkant voorruit
	var ax := float(KUIP[1]) - 0.02
	var lang := Vector2(HUT_VOOR - 0.80, TOP - RUIT).length()
	var nv := Vector3(TOP - RUIT, HUT_VOOR - 0.80, 0.0).normalized()
	for zij: float in [-1.0, 1.0]:
		var n := hut_n(zij)
		var op := func(p: Vector2, uit: float) -> Vector3: return Vector3(p.x, p.y, zij * hut_z(p.y)) + n * uit
		_wand([Vector2(ax, 0.82), Vector2(HUT_VOOR, 0.95), Vector2(HUT_VOOR, RUIT), Vector2(0.80, TOP), Vector2(ax, TOP)],
			_rond([Vector2(-0.20, 1.50), Vector2(0.92, 1.55), Vector2(0.64, 2.04), Vector2(-0.18, 2.04)], 0.13), op, n)
		# ronde hoekstijlen
		b.buis(Vector3(HUT_VOOR - 0.02, RUIT - 0.02, zij * (hut_z(RUIT) - 0.02)), Vector3(0.78, TOP, zij * (hut_z(TOP) - 0.02)), 0.035, 0.035, m.wit, 12)
		b.buis(Vector3(HUT_VOOR - 0.03, 0.95, zij * (hut_z(0.95) - 0.03)), Vector3(HUT_VOOR - 0.02, RUIT, zij * (hut_z(RUIT) - 0.02)), 0.035, 0.035, m.wit, 12)
		# voorruit, in twee helften
		var opv := func(p: Vector2, uit: float) -> Vector3:
			return Vector3(lerpf(HUT_VOOR, 0.80, p.y / lang), lerpf(RUIT, TOP, p.y / lang), zij * p.x) + nv * uit
		_wand([Vector2(0.0, 0.0), Vector2(hut_z(RUIT) - 0.02, 0.0), Vector2(hut_z(TOP) - 0.02, lang), Vector2(0.0, lang)],
			_rond([Vector2(0.07, 0.13), Vector2(hut_z(RUIT) - 0.13, 0.13), Vector2(hut_z(TOP) - 0.12, lang - 0.10), Vector2(0.07, lang - 0.10)], 0.10), opv, nv)
		b.buis(opv.call(Vector2(0.45, lang - 0.07), 0.03), opv.call(Vector2(0.62, 0.22), 0.025), 0.008, 0.006, tm.m.rubber, 6)
		# wang onder de zonneklep
		for dz: float in [0.005, 0.03]:
			var w := zij * (hut_z(1.95) - dz)
			b._vlak([Vector3(0.80, TOP, w), Vector3(1.20, TOP, w), Vector3(1.19, 2.04, w), Vector3(1.08, 1.88, w), Vector3(0.98, 1.86, w)], Vector3(0, 0, zij if dz < 0.01 else -zij), m.wit)
		# achterschot met doorgang
		b.doos(ax - 0.02, ax + 0.02, 0.82, TOP, zij * 0.42, zij * 0.985, m.wit)
		b.doos(ax - 0.015, ax + 0.015, VLOER, 0.83, zij * 0.42, zij * 1.10, m.binnen)
		b.balk(Vector3(ax - 0.03, VLOER, zij * 0.40), Vector3(ax - 0.03, TOP, zij * 0.40), 0.05, 0.05, tm.m.bord)
		# onderkant van de hut, tot de vloer
		b._vlak([Vector3(ax, VLOER, zij * 1.08), Vector3(HUT_VOOR, VLOER, zij * 1.08), Vector3(HUT_VOOR, 1.0, zij * 1.08), Vector3(ax, 0.9, zij * 1.08)], Vector3(0, 0, -zij), m.binnen)
	_dakplaat(ax - 0.10, 1.24, TOP, 1.06, 0.055)
	# schot naar de kajuit met een houten deurtje
	b.doos(HUT_VOOR - 0.07, HUT_VOOR - 0.04, VLOER, 1.50, -1.09, 1.09, m.binnen)
	b.doos(HUT_VOOR - 0.085, HUT_VOOR - 0.07, VLOER, 1.35, -0.62, -0.08, tm.m.bord)


## Gebogen dakplaat met afgeronde rand; de voorkant (zonneklep) loopt iets omlaag en rond toe.
func _dakplaat(x0: float, x1: float, y: float, half: float, dik: float) -> void:
	var nx := 12 if fijn else 5
	var nz := 10 if fijn else 6
	var pt := func(i: int, zt: float, hoog: float) -> Vector3:
		var f := float(i) / nx
		var w := half * (1.0 - 0.13 * pow(maxf(f - 0.7, 0.0) / 0.3, 2.0))
		return Vector3(lerpf(x0, x1 - 0.10 * zt * zt, f), y - 0.05 * pow(f, 3.0) + 0.07 * (1.0 - zt * zt) + hoog, w * zt)
	var r := dik * 0.5
	for j in nz:
		var z0 := -1.0 + 2.0 * j / nz
		var z1 := -1.0 + 2.0 * (j + 1) / nz
		var n0 := Vector3(0, 1, 0.14 * z0).normalized()
		var n1 := Vector3(0, 1, 0.14 * z1).normalized()
		for i in nx:
			b._vlak([pt.call(i, z0, dik), pt.call(i + 1, z0, dik), pt.call(i + 1, z1, dik), pt.call(i, z1, dik)], Vector3.UP, m.wit, [n0, n0, n1, n1])
			b._vlak([pt.call(i, z0, 0.0), pt.call(i + 1, z0, 0.0), pt.call(i + 1, z1, 0.0), pt.call(i, z1, 0.0)], Vector3.DOWN, m.wit)
		for i: int in [0, nx]:
			b.buis(pt.call(i, z0, r), pt.call(i, z1, r), r, r, m.wit, 10)
	for i in nx:
		for z: float in [-1.0, 1.0]:
			b.buis(pt.call(i, z, r), pt.call(i + 1, z, r), r, r, m.wit, 10)
