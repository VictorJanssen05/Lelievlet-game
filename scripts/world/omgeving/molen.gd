class_name Molen
extends Node3D
## Achtkante stellingmolen op echte maten: rieten achtkant en kap, stelling met schoren en hek, staart, wieken met hekwerk.
## Maten uit de luchtfoto en AHN; vlucht en bouw uit het Monumentenregister en Wikipedia. Alleen de kap draait naar de wind.

## x, z = midden; stelling = hoogte (m boven de grond); rand = straal stelling; voet/top = straal van het achtkant bij grond en kap; kap = bovenkant
const MOLENS := [
	{"naam": "De Ster", "x": 398.9, "z": 456.7, "stelling": 10.6, "rand": 8.5, "voet": 4.9, "top": 2.35, "romp": 19.6, "kap": 23.2, "vlucht": 22.0, "vanaf": 10.2},
	{"naam": "De Lelie", "x": 431.5, "z": 369.1, "stelling": 6.6, "rand": 6.0, "voet": 3.9, "top": 1.95, "romp": 14.9, "kap": 18.0, "vlucht": 17.6, "vanaf": 4.4},
]

var kap: Node3D
var rotor: Node3D
var _st := {}

static var _mat := {}


static func materiaal(naam: String) -> Material:
	if _mat.has(naam):
		return _mat[naam]
	var m: Material
	if naam == "riet":
		m = ShaderMaterial.new()
		m.shader = load("res://shaders/omgeving/riet.gdshader")
	else:
		var s := StandardMaterial3D.new()
		s.albedo_color = {"wit": Color(0.86, 0.85, 0.80), "groen": Color(0.05, 0.16, 0.10), "dek": Color(0.17, 0.17, 0.17), "rood": Color(0.42, 0.06, 0.05),
			"hout": Color(0.10, 0.09, 0.08), "goud": Color(0.72, 0.50, 0.12), "glas": Color(0.03, 0.035, 0.04), "doek": Color(0.45, 0.13, 0.08)}[naam]
		s.roughness = 0.1 if naam == "glas" else 0.6
		s.metallic = 0.7 if naam == "goud" else 0.0
		m = s
	_mat[naam] = m
	return m


func maak(m: Dictionary) -> void:
	var st: float = m["stelling"]
	var rand: float = m["rand"]
	var romp: float = m["romp"]
	_st = {}
	# achtkant: licht hol, met 8 vlakken
	var ringen: Array = []
	for i in 9:
		var t := lerpf(m["vanaf"] / romp, 1.0, i / 8.0)
		ringen.append([t * romp, lerpf(m["voet"], m["top"], 1.0 - pow(1.0 - t, 1.18))])
	_achtkant("riet", ringen)
	var straal := func(y: float) -> float: return lerpf(m["voet"], m["top"], 1.0 - pow(1.0 - clampf(y / romp, 0.0, 1.0), 1.18))
	# deur op de stelling en raampjes in het riet
	for i in 8:
		var h := (i + 0.5) * PI / 4.0
		var uit := Vector3(cos(h), 0, sin(h))
		var ap: float = cos(PI / 8.0)
		if i % 2 == 0:
			_blok("groen" if i % 4 == 0 else "wit", uit * (straal.call(st + 1.0) * ap - 0.02) + Vector3(0, st + 1.05, 0), uit, Vector3(1.0, 2.1, 0.22))
			_blok("glas" if i % 4 != 0 else "wit", uit * (straal.call(st + 1.0) * ap + 0.10) + Vector3(0, st + (1.4 if i % 4 != 0 else 2.15), 0), uit, Vector3(0.72, 0.9 if i % 4 != 0 else 0.12, 0.04))
		for y in [st + (romp - st) * 0.58, romp - 1.2]:
			if (i + int(y)) % 2 == 0:
				_blok("wit", uit * (straal.call(y) * ap) + Vector3(0, y, 0), uit, Vector3(0.62, 0.85, 0.2))
				_blok("glas", uit * (straal.call(y) * ap + 0.09) + Vector3(0, y, 0), uit, Vector3(0.46, 0.68, 0.04))
	# stelling: dek, rand, leuning, schoren
	_ring("dek", straal.call(st) * 0.9, rand, st, 0.12)
	for i in 8:
		var a := i * PI / 4.0
		var b := (i + 1) * PI / 4.0
		var p := Vector3(cos(a), 0, sin(a)) * rand
		var q := Vector3(cos(b), 0, sin(b)) * rand
		var y := Vector3.UP * st
		_balk("wit", p + y, q + y, 0.10, 0.24)
		_balk("wit", p + y * 1.0 + Vector3.UP * 1.08, q + y + Vector3.UP * 1.08, 0.08, 0.10)
		_balk("wit", p + y + Vector3.UP * 0.58, q + y + Vector3.UP * 0.58, 0.05, 0.07)
		for k in 5:
			var s := p.lerp(q, k / 5.0) + y
			_balk("wit", s, s + Vector3.UP * 1.1, 0.07, 0.07)
		for k in 2:
			var h := a + k * PI / 8.0
			var d := Vector3(cos(h), 0, sin(h)) * (1.0 if k == 0 else cos(PI / 8.0))
			var onder := maxf(st - 3.2, 0.4)
			_balk("hout", d * (straal.call(onder) - 0.05) + Vector3.UP * onder, d * (rand - 0.35) + Vector3.UP * (st - 0.1), 0.16, 0.16)
			_balk("hout", d * straal.call(st) * 0.95 + Vector3.UP * (st - 0.18), d * (rand - 0.05) + Vector3.UP * (st - 0.18), 0.13, 0.16)
	_klaar(self)

	kap = Node3D.new()
	kap.name = "Kap"
	add_child(kap)
	_kap(m)
	_klaar(kap)
	rotor = Node3D.new()
	rotor.name = "Wieken"
	var hub: float = romp + (m["kap"] - romp) * 0.42
	rotor.position = Vector3(0, hub, -(m["top"] + 1.45))
	kap.add_child(rotor)
	_wieken(m["vlucht"] * 0.5)
	_klaar(rotor)


## Rieten kap: hoog en rond aan de achterkant, met een steil voorkeuvelens en baard onder de askop.
func _kap(m: Dictionary) -> void:
	var r: float = m["top"]
	var y0: float = m["romp"]
	var h: float = m["kap"] - y0
	var n := 16
	var l := 8
	var pt := func(i: int, j: int) -> Vector3:
		var u := float(i) / l               # voor -> achter
		var t := float(j) / n * PI          # over de kap heen
		var z := lerpf(-r * 1.28, r * 1.42, u)
		var vorm := sqrt(maxf(1.0 - pow(maxf(u - 0.30, 0.0) / 0.72, 2.6), 0.0)) * lerpf(0.9, 1.0, minf(u * 4.0, 1.0))
		var b := (r + 0.28) * sqrt(vorm)
		return Vector3(cos(t) * b, y0 - 0.25 + pow(sin(t), 0.82) * h * vorm, z)
	var s := _surf("riet")
	for i in l:
		for j in n:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				s.add_vertex(pt.call(i + q.x, j + q.y))
	# voorkant
	var v := _surf("groen")
	for j in n:
		v.add_vertex(Vector3(0, y0, -r * 1.28))
		v.add_vertex(pt.call(0, j))
		v.add_vertex(pt.call(0, j + 1))
	var voor := Vector3(0, 0, -r * 1.30)
	_blok("wit", voor + Vector3(0, y0 - 0.05, -0.04), Vector3.FORWARD, Vector3(r * 1.9, 0.22, 0.14))
	_blok("wit", voor + Vector3(0, y0 + h * 0.30, -0.05), Vector3.FORWARD, Vector3(r * 1.62, 0.14, 0.12))
	_blok("rood", voor + Vector3(0, y0 + 0.28, -0.04), Vector3.FORWARD, Vector3(r * 1.7, 0.36, 0.1))
	_balk("hout", voor + Vector3(0, y0 + h * 0.42, 0.6), voor + Vector3(0, y0 + h * 0.42, -r * 0.42), 0.5, 0.5)
	# staart: spruiten door de kap, schoren en staartbalk naar de stelling, met het kruirad
	var st: float = m["stelling"]
	var ver: float = m["rand"] - 1.0
	var eind := Vector3(0, st + 1.0, ver)
	_balk("wit", Vector3(0, y0 + 0.7, r * 1.3), eind, 0.26, 0.30)
	for k in [-1.0, 1.0]:
		var lang := Vector3(k * r * 2.05, y0 + 0.55, -r * 0.35)
		var kort := Vector3(k * r * 1.45, y0 + 0.45, r * 1.0)
		_balk("wit", lang, eind, 0.17, 0.2)
		_balk("wit", kort, eind + Vector3(0, 0.5, -0.4), 0.14, 0.17)
	_balk("wit", Vector3(-r * 2.1, y0 + 0.55, -r * 0.35), Vector3(r * 2.1, y0 + 0.55, -r * 0.35), 0.24, 0.28)
	_balk("wit", Vector3(-r * 1.5, y0 + 0.45, r), Vector3(r * 1.5, y0 + 0.45, r), 0.2, 0.24)
	for k in 8:
		var a := k * PI / 4.0
		var p := eind + Vector3(0.3, 0, 0)
		_balk("wit", p, p + Vector3(0, cos(a), sin(a)) * 0.95, 0.05, 0.07)


func _wieken(lang: float) -> void:
	_balk("hout", Vector3(0, 0, 0.5), Vector3(0, 0, -0.35), 0.62, 0.62)
	_balk("goud", Vector3(0, 0, -0.34), Vector3(0, 0, -0.42), 0.3, 0.3)
	for k in 4:
		var a := k * PI / 2.0
		var op := Vector3(-sin(a), cos(a), 0)
		var zij := Vector3(cos(a), sin(a), 0)
		var z := Vector3(0, 0, -0.16 if k % 2 == 0 else 0.14)
		_balk("hout", z, z + op * lang * 0.5, 0.30, 0.34)
		_balk("hout", z + op * lang * 0.5, z + op * lang, 0.19, 0.22)
		# hekwerk aan één kant, licht gedraaid (zeeg), en windborden aan de andere kant
		var n := int((lang - 1.9) / 0.42)
		var vorig := {}
		for i in n + 1:
			var d := 1.8 + i * 0.42
			var zeeg := deg_to_rad(lerpf(22.0, 2.0, float(i) / n))
			var kant := zij * cos(zeeg) + Vector3(0, 0, 1) * sin(zeeg)
			var p := z + op * d
			_balk("wit", p - zij * 0.1, p + kant * 1.95, 0.035, 0.05)
			for w in [0.68, 1.32, 1.93]:
				if vorig.has(w):
					_balk("wit", vorig[w], p + kant * w, 0.03, 0.045)
				vorig[w] = p + kant * w
		_blok("wit", z + op * (lang * 0.56 + 0.7) - zij * 0.26, Vector3(0, 0, -1), Vector3(0.36, lang - 2.2, 0.04), op)
		_balk("doek", z + op * 1.7 + zij * 0.22 + Vector3(0, 0, -0.14), z + op * (lang - 0.3) + zij * 0.16 + Vector3(0, 0, -0.1), 0.17, 0.15)


# ------------------------------------------------------------------ gereedschap
func _surf(naam: String) -> SurfaceTool:
	if not _st.has(naam):
		_st[naam] = SurfaceTool.new()
		_st[naam].begin(Mesh.PRIMITIVE_TRIANGLES)
	return _st[naam]


func _klaar(ouder: Node3D) -> void:
	for naam: String in _st:
		_st[naam].generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = _st[naam].commit()
		mi.material_override = materiaal(naam)
		ouder.add_child(mi)
	_st = {}


func _doos(naam: String, midden: Vector3, b: Basis) -> void:
	var s := _surf(naam)
	s.set_smooth_group(-1)
	for as_ in 3:
		for k in [-1.0, 1.0]:
			var n: Vector3 = b[as_] * 0.5 * k
			var u: Vector3 = b[(as_ + 1) % 3] * 0.5
			var v: Vector3 = b[(as_ + 2) % 3] * 0.5 * k
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				s.add_vertex(midden + n + u * q.x + v * q.y)


## Plaat of kozijn: midden, richting naar buiten, maat (breed, hoog, dik).
func _blok(naam: String, midden: Vector3, uit: Vector3, maat: Vector3, op := Vector3.UP) -> void:
	var x := op.cross(uit).normalized()
	_doos(naam, midden, Basis(x * maat.x, op * maat.y, uit * maat.z))


func _balk(naam: String, p: Vector3, q: Vector3, breed: float, hoog: float) -> void:
	var x := (q - p).normalized()
	var z := x.cross(Vector3.UP)
	z = z.normalized() if z.length() > 0.02 else Vector3.RIGHT
	_doos(naam, (p + q) * 0.5, Basis(q - p, z.cross(x) * hoog, z * breed))


func _achtkant(naam: String, ringen: Array) -> void:
	var s := _surf(naam)
	s.set_smooth_group(-1)
	for i in ringen.size() - 1:
		for k in 8:
			var a := k * PI / 4.0
			var b := (k + 1) * PI / 4.0
			var p0 := Vector3(cos(a) * ringen[i][1], ringen[i][0], sin(a) * ringen[i][1])
			var p1 := Vector3(cos(b) * ringen[i][1], ringen[i][0], sin(b) * ringen[i][1])
			var q0 := Vector3(cos(a) * ringen[i + 1][1], ringen[i + 1][0], sin(a) * ringen[i + 1][1])
			var q1 := Vector3(cos(b) * ringen[i + 1][1], ringen[i + 1][0], sin(b) * ringen[i + 1][1])
			for v: Vector3 in [p0, p1, q1, p0, q1, q0]:
				s.add_vertex(v)


func _ring(naam: String, binnen: float, buiten: float, y: float, dik: float) -> void:
	var s := _surf(naam)
	s.set_smooth_group(-1)
	for k in 8:
		var a := Vector3(cos(k * PI / 4.0), 0, sin(k * PI / 4.0))
		var b := Vector3(cos((k + 1) * PI / 4.0), 0, sin((k + 1) * PI / 4.0))
		var o := Vector3.UP * y
		for v: Vector3 in [a * binnen, a * buiten, b * buiten, a * binnen, b * buiten, b * binnen]:
			s.add_vertex(v + o)
		o.y -= dik
		for v: Vector3 in [a * binnen, b * buiten, a * buiten, a * binnen, b * binnen, b * buiten]:
			s.add_vertex(v + o)
