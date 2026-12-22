class_name HavenBoten
extends RefCounted
## Bootmodellen voor de jachthavens, naar de foto en de luchtfoto. Eén mesh per soort, bedoeld voor een MultiMesh:
##   m kajuitmotorboot   s zeiljacht met mast   v open zeilboot (valk)   o open sloep   d sloep of valk onder dekzeil
## Assen: +X = boeg, +Y = omhoog, +Z = stuurboord, y = 0 op de waterlijn. LENGTE = lengte waarop de mesh gemaakt is.
## Kleuren en materiaal kiest shaders/terrein/havenboot.gdshader op het onderdeelnummer in UV.x.

const LENGTE := {"m": 8.5, "s": 7.5, "v": 6.5, "o": 5.4, "d": 6.0}
const KIEL := 0.42       # m onder de waterlijn op LENGTE

enum { ROMP, WIT, DOEK, GLAS, HOUT, ZWART, METAAL, FENDER, BOK }

var _st: SurfaceTool
var _vlakgroep := 0
# romp
var _l := 0.0
var _b := 0.0
var _vrij := 0.0
var _spiegel := 0.8
var _spring := 0.3


static func mesh(soort: String) -> ArrayMesh:
	return MeshLod.maak(HavenBoten.new()._maak(soort))


func _maak(soort: String) -> ArrayMesh:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match soort:
		"m": _motorboot()
		"s": _zeiljacht()
		"v": _valk()
		"o": _sloep()
		_: _onder_zeil()
	_st.generate_normals()
	_st.index()
	return _st.commit()


# ------------------------------------------------------------------ bouwstenen
func _drie(p: Vector3, q: Vector3, r: Vector3, deel: int, glad := -1) -> void:
	if (q - p).cross(r - p).length_squared() < 1e-12:
		return
	for h in [p, q, r]:
		_st.set_smooth_group(glad)      # -1 = vlak
		_st.set_uv(Vector2(deel, 0.0))
		_st.add_vertex(h)


func _vier(p: Vector3, q: Vector3, r: Vector3, s: Vector3, deel: int, glad := -1) -> void:
	_drie(p, q, r, deel, glad)
	_drie(p, r, s, deel, glad)


func _buis(p: Vector3, q: Vector3, r0: float, r1: float, deel: int, n := 6) -> void:
	var l := (q - p).normalized()
	var a := l.cross(Vector3.UP if absf(l.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := l.cross(a)
	_vlakgroep += 1
	for i in n:
		var n0 := a * cos(TAU * i / n) + b * sin(TAU * i / n)
		var n1 := a * cos(TAU * (i + 1) / n) + b * sin(TAU * (i + 1) / n)
		_vier(p + n0 * r0, p + n1 * r0, q + n1 * r1, q + n0 * r1, deel, _vlakgroep)
		_drie(q, q + n0 * r1, q + n1 * r1, deel)


func _doos(c: Vector3, h: Vector3, deel: int) -> void:
	_opbouw(c.x - h.x, c.x + h.x, h.z, h.z, c.y - h.y, c.y + h.y, 0.0, 0.0, 0.0, deel, deel, c.z)


## Opbouw met schuine wanden: van x0 tot x1, halve breedte ha (achter) en hv (voor), van y0 tot y1.
## Boven schuift de voorkant `voor` naar achteren, de achterkant `achter` naar voren en de zijkant `in_` naar binnen.
func _opbouw(x0: float, x1: float, ha: float, hv: float, y0: float, y1: float, voor: float, achter: float, in_: float, wand: int, dak: int, z := 0.0) -> Array:
	var o := [Vector3(x0, y0, z - ha), Vector3(x1, y0, z - hv), Vector3(x1, y0, z + hv), Vector3(x0, y0, z + ha)]
	var t := [Vector3(x0 + achter, y1, z - ha + in_), Vector3(x1 - voor, y1, z - hv + in_), Vector3(x1 - voor, y1, z + hv - in_), Vector3(x0 + achter, y1, z + ha - in_)]
	for i in 4:
		var j := (i + 1) % 4
		_vier(o[i], o[j], t[j], t[i], wand)
	_vier(t[0], t[1], t[2], t[3], dak)
	return [o, t]


## Raam op zijde i van een opbouw (0 = bakboord, 1 = voor, 2 = stuurboord, 3 = achter), in delen van die wand.
func _raam(op: Array, i: int, u0: float, u1: float, v0: float, v1: float, deel := GLAS) -> void:
	var o: Array = op[0]
	var t: Array = op[1]
	var j := (i + 1) % 4
	var p := func(uu: float, vv: float) -> Vector3:
		return (o[i] as Vector3).lerp(o[j], uu).lerp((t[i] as Vector3).lerp(t[j], uu), vv)
	var n: Vector3 = ((o[j] - o[i]) as Vector3).cross(t[i] - o[i]).normalized()
	var mid: Vector3 = (o[0] + o[2]) * 0.5
	if n.dot((o[i] + o[j]) * 0.5 - mid) < 0.0:
		n = -n
	n *= 0.012
	_vier(p.call(u0, v0) + n, p.call(u1, v0) + n, p.call(u1, v1) + n, p.call(u0, v1) + n, deel)


# ------------------------------------------------------------------ romp
func _zet_romp(l: float, b: float, vrij: float, spiegel: float, spring: float) -> void:
	_l = l; _b = b; _vrij = vrij; _spiegel = spiegel; _spring = spring


func _half(t: float) -> float:       # halve breedte op dekhoogte, t = 0 achter .. 1 voor
	if t < 0.42:
		return _b * 0.5 * lerpf(_spiegel, 1.0, sin(t / 0.42 * PI * 0.5))
	return _b * 0.5 * pow(maxf(1.0 - pow((t - 0.42) / 0.58, 2.3), 0.0), 0.85)


func _dek(t: float) -> float:        # hoogte van de dekrand
	return _vrij + _spring * pow(absf(t - 0.35) / 0.65, 2.0) * (1.0 if t > 0.35 else 0.35)


func _x(t: float, y := 1.0) -> float:     # y = 1 op dekhoogte; onder water is de boeg korter
	return -_l * 0.5 + _l * t - 0.13 * _l * (1.0 - y) * t * t * t


## Rand van het dek op t, kant s (-1 bakboord, 1 stuurboord), `in_` meter naar binnen.
func _rand(t: float, s: float, in_ := 0.0, op := 0.0) -> Vector3:
	return Vector3(_x(t), _dek(t) + op, s * maxf(_half(t) - in_, 0.0))


## put = [t0, t1, vloerhoogte, gangboord]: open kuip in het dek; leeg = dicht dek.
func _romp(put: Array = [], dek := WIT) -> void:
	const N := 16
	var ring := func(t: float, s: float) -> Array:
		var h := _half(t)
		var d := _dek(t)
		var vol := clampf((1.0 - t) * 4.0, 0.0, 1.0)
		var kiel := -KIEL * lerpf(0.45, 1.0, vol)
		return [Vector3(_x(t, 0.0), kiel, 0.0), Vector3(_x(t, 0.1), kiel * 0.62, s * h * 0.62 * vol), Vector3(_x(t, 0.35), 0.0, s * h * lerpf(0.55, 0.90, vol)),
			Vector3(_x(t, 0.7), d * 0.5, s * h * lerpf(0.80, 0.97, vol)), Vector3(_x(t), d, s * h)]
	for s: float in [-1.0, 1.0]:
		_vlakgroep += 1
		for i in N:
			var r0: Array = ring.call(float(i) / N, s)
			var r1: Array = ring.call(float(i + 1) / N, s)
			for k in 4:
				_vier(r0[k], r1[k], r1[k + 1], r0[k + 1], ROMP, _vlakgroep)
			# berghout: donkere stootrand onder de dekrand
			var a: Vector3 = r0[4]; var b: Vector3 = r1[4]
			var uit := Vector3(0, 0, s * 0.035)
			var neer := Vector3(0, 0.07, 0)
			_vier(a + uit, b + uit, b + uit - neer, a + uit - neer, ZWART)
			_vier(a, b, b + uit, a + uit, ZWART)
	# spiegel
	var bb: Array = ring.call(0.0, -1.0)
	var sb: Array = ring.call(0.0, 1.0)
	for k in 4:
		_vier(bb[k], sb[k], sb[k + 1], bb[k + 1], ROMP)
	# dek, met of zonder kuip
	for i in N:
		var t0 := float(i) / N
		var t1 := float(i + 1) / N
		if put.is_empty() or t1 <= float(put[0]) + 0.001 or t0 >= float(put[1]) - 0.001:
			_vier(_rand(t0, -1), _rand(t1, -1), _rand(t1, 1), _rand(t0, 1), dek)
			continue
		var g: float = put[3]
		var vloer: float = put[2]
		for s: float in [-1.0, 1.0]:
			var a := _rand(t0, s, g); var b := _rand(t1, s, g)
			_vier(_rand(t0, s), _rand(t1, s), b, a, dek)
			_vier(a, b, Vector3(b.x, vloer, b.z * 0.92), Vector3(a.x, vloer, a.z * 0.92), WIT)
		var fa := _rand(t0, 1, g); var fb := _rand(t1, 1, g)
		_vier(Vector3(fa.x, vloer, -fa.z * 0.92), Vector3(fb.x, vloer, -fb.z * 0.92), Vector3(fb.x, vloer, fb.z * 0.92), Vector3(fa.x, vloer, fa.z * 0.92), HOUT)
		# schotten voor en achter
		for e: Array in [[t0, t0 - 1.0 / N < float(put[0]) - 0.001], [t1, t1 + 1.0 / N > float(put[1]) + 0.001]]:
			if e[1]:
				var q := _rand(e[0], 1, g)
				_vier(Vector3(q.x, vloer, -q.z), Vector3(q.x, vloer, q.z), q, Vector3(q.x, q.y, -q.z), WIT)


func _preekstoel(t0: float, h: float) -> void:
	var vorig := [Vector3.ZERO, Vector3.ZERO]
	for i in 5:
		var t := lerpf(t0, 0.985, i / 4.0)
		for k in 2:
			var v := _rand(t, -1.0 if k == 0 else 1.0, 0.06)
			var top := v + Vector3(0, h, 0)
			_buis(v, top, 0.014, 0.014, METAAL, 5)
			if i > 0:
				_buis(vorig[k], top, 0.014, 0.014, METAAL, 5)
			vorig[k] = top
	_buis(vorig[0], vorig[1], 0.014, 0.014, METAAL, 5)


func _stootkussens(lijst: Array) -> void:
	for t: float in lijst:
		for s: float in [-1.0, 1.0]:
			var v := _rand(t, s, -0.11, -0.10)
			_buis(v, v - Vector3(0, 0.08, 0), 0.03, 0.10, FENDER, 8)
			_buis(v - Vector3(0, 0.08, 0), v - Vector3(0, 0.46, 0), 0.10, 0.10, FENDER, 8)
			_buis(v - Vector3(0, 0.46, 0), v - Vector3(0, 0.54, 0), 0.10, 0.03, FENDER, 8)


## Mast met giek, opgedoekt zeil onder een huik, stagen en zalingen.
func _tuig(x: float, dek: float, hoog: float, giek: float, giek_y: float) -> void:
	var top := Vector3(x - 0.05, hoog, 0)
	_buis(Vector3(x, dek, 0), top, 0.055, 0.035, METAAL, 8)
	var g0 := Vector3(x - 0.06, giek_y, 0)
	var g1 := Vector3(x - giek, giek_y + 0.06, 0)
	_buis(g0, g1, 0.04, 0.035, METAAL, 6)
	_vlakgroep += 1
	var glad := _vlakgroep
	for s: float in [-1.0, 1.0]:      # huik: hoog bij de mast, laag aan het eind
		_vier(g0 + Vector3(0, -0.06, s * 0.09), g1 + Vector3(0, -0.05, s * 0.06), g1 + Vector3(0, 0.10, s * 0.05), g0 + Vector3(0, 0.22, s * 0.09), DOEK, glad)
		_vier(g0 + Vector3(0, 0.22, s * 0.09), g1 + Vector3(0, 0.10, s * 0.05), g1 + Vector3(0, 0.15, 0), g0 + Vector3(0.05, 0.42, 0), DOEK, glad)
	var hy := dek + (hoog - dek) * 0.55
	_buis(Vector3(x - 0.03, hy, -0.55), Vector3(x - 0.03, hy, 0.55), 0.015, 0.015, METAAL, 5)
	var tm := (x - 0.2 + _l * 0.5) / _l
	for s: float in [-1.0, 1.0]:
		var zal := Vector3(x - 0.03, hy, s * 0.55)
		_buis(_rand(tm, s, 0.05), zal, 0.009, 0.009, METAAL, 4)
		_buis(zal, top, 0.009, 0.009, METAAL, 4)
	_buis(Vector3(_x(0.985), _dek(0.985), 0), top, 0.011, 0.011, METAAL, 4)
	_buis(Vector3(_x(0.0), _dek(0.0), 0), top, 0.009, 0.009, METAAL, 4)


# ------------------------------------------------------------------ de soorten
func _motorboot() -> void:
	_zet_romp(8.5, 2.93, 0.82, 0.88, 0.42)
	_romp()
	# lage voorkajuit, stuurhuis met ramen rondom, kap van zeildoek over de kuip
	var voor := _opbouw(0.7, 3.0, 1.08, 0.62, 0.86, 1.36, 0.45, 0.0, 0.14, WIT, WIT)
	for i: int in [0, 2]:
		var om := i == 2      # aan stuurboord loopt de wand van voor naar achter
		for r: Array in [[0.10, 0.42], [0.52, 0.80]]:
			_raam(voor, i, 1.0 - r[1] if om else r[0], 1.0 - r[0] if om else r[1], 0.35, 0.85)
	_doos(Vector3(1.75, 1.39, 0), Vector3(0.28, 0.03, 0.28), GLAS)
	var huis := _opbouw(-1.55, 1.05, 1.22, 1.16, 0.80, 2.12, 0.62, 0.06, 0.20, WIT, WIT)
	for i: int in [0, 2]:
		var om := i == 2
		for r: Array in [[0.05, 0.34], [0.38, 0.66], [0.70, 0.95]]:
			_raam(huis, i, 1.0 - r[1] if om else r[0], 1.0 - r[0] if om else r[1], 0.50, 0.90)
	for r: Array in [[0.05, 0.48], [0.52, 0.95]]:
		_raam(huis, 1, r[0], r[1], 0.46, 0.92)
	_doos(Vector3(-0.35, 2.15, 0), Vector3(1.05, 0.035, 1.10), WIT)
	var kap := _opbouw(-3.75, -1.5, 1.18, 1.20, 0.80, 2.04, 0.0, 0.55, 0.22, DOEK, DOEK)
	for i: int in [0, 2]:
		_raam(kap, i, 0.22, 0.80, 0.52, 0.86)
	_raam(kap, 3, 0.15, 0.85, 0.50, 0.86)
	# zwemplateau, reling, stootkussens, mastje
	_doos(Vector3(-4.45, 0.22, 0), Vector3(0.28, 0.035, 1.05), HOUT)
	_preekstoel(0.60, 0.55)
	_stootkussens([0.16, 0.40, 0.62])
	_buis(Vector3(-0.9, 2.15, 0), Vector3(-1.05, 3.05, 0), 0.025, 0.018, WIT)
	_buis(Vector3(-4.1, 0.85, 0.7), Vector3(-4.45, 1.85, 0.7), 0.016, 0.014, HOUT, 5)


func _zeiljacht() -> void:
	_zet_romp(7.5, 2.48, 0.72, 0.72, 0.30)
	_romp([0.0625, 0.375, 0.42, 0.42])
	var kajuit := _opbouw(-0.95, 2.05, 0.88, 0.50, 0.72, 1.20, 0.65, 0.05, 0.13, WIT, WIT)
	for i: int in [0, 2]:
		var om := i == 2
		for r: Array in [[0.10, 0.36], [0.45, 0.70]]:
			_raam(kajuit, i, 1.0 - r[1] if om else r[0], 1.0 - r[0] if om else r[1], 0.35, 0.78)
	_raam(kajuit, 3, 0.36, 0.64, 0.0, 0.95, HOUT)
	_doos(Vector3(-0.45, 1.23, 0), Vector3(0.42, 0.03, 0.32), HOUT)
	_doos(Vector3(1.15, 1.18, 0), Vector3(0.22, 0.04, 0.22), GLAS)
	_tuig(0.72, 1.18, 9.4, 3.1, 1.95)
	_preekstoel(0.80, 0.50)
	_stootkussens([0.30, 0.55])
	_buis(Vector3(-3.72, 0.95, 0), Vector3(-2.7, 1.02, 0), 0.02, 0.018, HOUT)      # helmstok
	_doos(Vector3(-3.85, 0.35, 0), Vector3(0.10, 0.62, 0.025), HOUT)              # roer


func _valk() -> void:
	_zet_romp(6.5, 1.95, 0.50, 0.68, 0.24)
	_romp([0.125, 0.5625, 0.16, 0.20], HOUT)
	for x: float in [-1.5, -0.5]:
		_doos(Vector3(x, 0.40, 0), Vector3(0.12, 0.02, 0.76), HOUT)
	_tuig(0.72, 0.5, 7.6, 3.0, 1.10)
	_stootkussens([0.38])
	_buis(Vector3(-3.2, 0.72, 0), Vector3(-2.1, 0.80, 0), 0.02, 0.018, HOUT)
	_doos(Vector3(-3.36, 0.20, 0), Vector3(0.10, 0.48, 0.02), HOUT)


func _sloep() -> void:
	_zet_romp(5.4, 1.94, 0.52, 0.80, 0.26)
	_romp([0.0625, 0.8125, 0.16, 0.13], HOUT)
	for x: float in [-1.75, 0.95]:
		var hw := _half((x + 2.7) / 5.4) - 0.15
		_doos(Vector3(x, 0.36, 0), Vector3(0.24, 0.06, hw), DOEK)
	_opbouw(-0.55, 0.0, 0.34, 0.30, 0.16, 0.86, 0.12, 0.0, 0.03, WIT, WIT)      # stuurconsole
	_doos(Vector3(-0.85, 0.36, 0), Vector3(0.20, 0.20, 0.40), DOEK)
	_doos(Vector3(-2.84, 0.62, 0), Vector3(0.17, 0.24, 0.15), ZWART)            # buitenboordmotor
	_doos(Vector3(-2.86, 0.12, 0), Vector3(0.07, 0.40, 0.05), ZWART)
	_stootkussens([0.30, 0.62])


func _onder_zeil() -> void:
	_zet_romp(6.0, 1.98, 0.54, 0.76, 0.24)
	_romp()
	# dekzeil: van net over de dekrand naar een nok in het midden, met plooien tussen de spanten
	const N := 16
	for s: float in [-1.0, 1.0]:
		_vlakgroep += 1
		for i in N:
			var p := []
			for t: float in [float(i) / N * 0.97, float(i + 1) / N * 0.97]:
				var plooi := 0.05 * absf(sin(t * PI * 5.0))
				var nok := 0.12 + 0.44 * sin(clampf(t * 1.15 + 0.12, 0.0, 1.0) * PI)
				p.append([_rand(t, s, -0.05, -0.13), _rand(t, s, -0.03, 0.03), Vector3(_x(t), _dek(t) + nok * 0.72 + plooi * 0.5, s * _half(t) * 0.5), Vector3(_x(t), _dek(t) + nok + plooi, 0)])
			for k in 3:
				_vier(p[0][k], p[1][k], p[1][k + 1], p[0][k + 1], DOEK, _vlakgroep)
	var a := [_rand(0.0, -1, -0.03, 0.03), _rand(0.0, 1, -0.03, 0.03)]
	var top := Vector3(_x(0.0), _dek(0.0) + 0.12 + 0.44 * sin(0.12 * PI), 0)
	_drie(a[0], a[1], top, DOEK)
	_vier(_rand(0.0, -1, -0.05, -0.13), _rand(0.0, 1, -0.05, -0.13), a[1], a[0], DOEK)


## Bok voor een boot op de kant, op de maat van LENGTE; y = 0 op de grond, `h` = hoogte van de kiel.
static func bok(h: float) -> ArrayMesh:
	var b := HavenBoten.new()
	b._st = SurfaceTool.new()
	b._st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-1.7, 1.5]:
		b._doos(Vector3(x, h * 0.5, 0), Vector3(0.12, h * 0.5, 0.75), BOK)
		for s: float in [-1.0, 1.0]:
			b._buis(Vector3(x, 0, s * 1.05), Vector3(x, h + 0.42, s * 0.80), 0.045, 0.045, METAAL)
	b._st.generate_normals()
	return b._st.commit()
