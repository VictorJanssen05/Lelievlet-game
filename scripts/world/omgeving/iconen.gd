class_name Iconen
extends Node3D
## De Rotterdamse herkenningspunten in de verte: Erasmusbrug, Willemsbrug, De Hef, Euromast en Maastoren, met de Nieuwe Maas eronder.
## Plek, hoogte en vorm zijn opgemeten uit de hoogtekaart (AHN) en de luchtfoto van PDOK; hoogtes hier zijn m NAP.
## De andere hoge gebouwen staan in gebouwen.bin. Die krijgen hier alleen hun echte kleur (PANDEN).

const PEIL := 2.4      # het water van de plas ligt op -2,4 m NAP
const WIT := Color(0.90, 0.93, 0.95, 1.0)
const TUI := Color(0.88, 0.91, 0.94, 1.0)
const ROOD := Color(0.78, 0.10, 0.11, 0.3)
const HEF := Color(0.36, 0.47, 0.43, 0.15)
const BETON := Color(0.74, 0.74, 0.71, 0.4)
const DEK := Color(0.62, 0.64, 0.66, 0.15)
const DONKER := Color(0.13, 0.15, 0.17, 0.0)

## Gebouwen die we kennen: x, z van het midden (m), stijl uit maak_gebouwen.py (4 toren met ramen, 7 glas) en kleur van de gevel.
const PANDEN := [
	["De Rotterdam", -1908, 3204, 7, Color8(150, 162, 172)],
	["New Orleans", -1958, 3396, 4, Color8(222, 210, 184)],
	["Montevideo", -2064, 3475, 4, Color8(150, 92, 70)],
	["World Port Center", -2172, 3403, 7, Color8(120, 140, 140)],
	["Toren op Zuid", -1839, 3148, 7, Color8(176, 188, 192)],
	["De Zalmhaven", -2415, 2798, 4, Color8(236, 230, 216)],
	["Red Apple", -1833, 2025, 4, Color8(146, 46, 40)],
	["Willemswerf", -1760, 2060, 4, Color8(238, 238, 234)],
	["Hoge Heren", -2395, 2674, 4, Color8(92, 94, 98)],
	["Delftse Poort", -2992, 1262, 7, Color8(70, 92, 112)],
	["WTC", -2398, 1613, 7, Color8(96, 116, 108)],
]
## Deze staan als grof blok in gebouwen.bin en maken we hier zelf.
const WEG := [["Euromast", -3393, 3322], ["Maastoren", -1544, 2973]]

static var mat: ShaderMaterial = null        # Daylight zet hier het avondlicht in
static var tui_mat: ShaderMaterial = null

var _vlak := {}       # opgebouwde punten van het onderdeel waar we mee bezig zijn
var _draad := {}


func bouw(gevel: Material) -> void:
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/omgeving/icoon.gdshader")
	tui_mat = ShaderMaterial.new()
	tui_mat.shader = load("res://shaders/omgeving/tui.gdshader")
	_maas()
	_erasmusbrug()
	_willemsbrug()
	_hef()
	_euromast()
	_maastoren(gevel)
	_montevideo()


# ---------------------------------------------------------------- gebouwen.bin bijkleuren

## Kleurt de bekende gebouwen in een verre tegel en haalt weg wat we zelf bouwen. Elk pand is een rij punten met hetzelfde k1.
static func verf(t: Dictionary) -> void:
	var mx := float(t["x"])
	var mz := float(t["z"])
	var doel: Array = []
	for p: Array in PANDEN + WEG:
		if absf(p[1] - mx) < 1600.0 and absf(p[2] - mz) < 1600.0:
			doel.append(p)
	if doel.is_empty():
		return
	var pos: PackedFloat32Array = t["pos"]
	var k0: PackedByteArray = t["k0"]
	var k1: PackedByteArray = t["k1"]
	var pand := k1.to_int32_array()
	var n := pand.size()
	var van := 0
	for i in range(1, n + 1):
		if i < n and pand[i] == pand[van]:
			continue
		var lo := Vector2(INF, INF)
		var hi := -lo
		for j in range(van, i, 2):
			var q := Vector2(pos[j * 3] + mx, pos[j * 3 + 2] + mz)
			lo = lo.min(q)
			hi = hi.max(q)
		var hart := (lo + hi) * 0.5
		for p: Array in doel:
			if hart.distance_to(Vector2(p[1], p[2])) > 15.0:
				continue
			for j in range(van, i):
				if p.size() == 3:      # alle punten op één plek onder de grond: geen beeld meer
					pos[j * 3] = 0.0
					pos[j * 3 + 1] = -5.0
					pos[j * 3 + 2] = 0.0
					continue
				k1[j * 4 + 2] = int(p[3]) * 16 + (k1[j * 4 + 2] & 8)
				k1[j * 4 + 3] = 255
				var dak := k0[j * 4 + 3] > 127
				var c: Color = Color8(110, 110, 110) if dak else p[4]
				k0[j * 4] = c.r8
				k0[j * 4 + 1] = c.g8
				k0[j * 4 + 2] = c.b8
		van = i
	t["pos"] = pos
	t["k0"] = k0
	t["k1"] = k1


# ---------------------------------------------------------------- bouwstenen

func _begin() -> void:
	_vlak = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	_draad = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "u": PackedVector2Array(), "i": PackedInt32Array()}


func _klaar(naam: String, basis_: Transform3D) -> void:
	var m := ArrayMesh.new()
	for d: Dictionary in [_vlak, _draad]:
		if d["v"].is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = d["v"]
		arr[Mesh.ARRAY_NORMAL] = d["n"]
		arr[Mesh.ARRAY_COLOR] = d["c"]
		if d.has("u"):
			arr[Mesh.ARRAY_TEX_UV] = d["u"]
		arr[Mesh.ARRAY_INDEX] = d["i"]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(m.get_surface_count() - 1, tui_mat if d.has("u") else mat)
	_zet(naam, m, basis_)


func _zet(naam: String, m: Mesh, waar: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = naam
	mi.mesh = m
	mi.transform = waar
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Vierhoek a-b-c-d met één normaal.
func _vier(a: Vector3, b: Vector3, c: Vector3, d: Vector3, kleur: Color) -> void:
	var k: int = _vlak["v"].size()
	var n := (b - a).cross(d - a)
	if n.length_squared() < 1e-8:
		n = (c - b).cross(d - b)
	n = n.normalized()
	for p: Vector3 in [a, b, c, d]:
		_vlak["v"].append(p)
		_vlak["n"].append(n)
		_vlak["c"].append(kleur)
	for i in [0, 1, 2, 0, 2, 3]:
		_vlak["i"].append(k + i)


## Balk door een reeks doorsneden: elke doorsnede is [midden, halve maat langs x, halve maat langs z].
func _koker(delen: Array, kleur: Color) -> void:
	var ringen: Array = []
	for d: Array in delen:
		var m: Vector3 = d[0]
		ringen.append([m + Vector3(-d[1], 0, -d[2]), m + Vector3(-d[1], 0, d[2]), m + Vector3(d[1], 0, d[2]), m + Vector3(d[1], 0, -d[2])])
	_ringen(ringen, kleur)


func _ringen(ringen: Array, kleur: Color) -> void:
	for i in ringen.size() - 1:
		var a: Array = ringen[i]
		var b: Array = ringen[i + 1]
		for j in 4:
			_vier(a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j], kleur)
	for r: Array in [ringen[0].duplicate(), ringen[-1]]:
		if r[0] == ringen[0][0]:
			r.reverse()
		_vier(r[0], r[1], r[2], r[3], kleur)


## Brugdek langs +x: hoogtes [[x, hoogte], ...], breedte van z0 tot z1.
func _dek(lijn: Array, z0: float, z1: float, dik: float, kleur: Color) -> void:
	var ringen: Array = []
	for p: Array in lijn:
		var x: float = p[0]
		var y: float = p[1]
		ringen.append([Vector3(x, y - dik, z0 + 3.0), Vector3(x, y - dik, z1 - 3.0), Vector3(x, y, z1), Vector3(x, y, z0)])
	_ringen(ringen, kleur)


static func _hoog(lijn: Array, x: float) -> float:
	for i in lijn.size() - 1:
		if x <= lijn[i + 1][0]:
			return remap(x, lijn[i][0], lijn[i + 1][0], lijn[i][1], lijn[i + 1][1])
	return lijn[-1][1]


## Omwentelingslichaam rond de y-as: [[straal, hoogte], ...]
func _draai(profiel: Array, kleur: Color, n := 24) -> void:
	for i in profiel.size() - 1:
		var a: Array = profiel[i]
		var b: Array = profiel[i + 1]
		var h := Vector2(b[1] - a[1], a[0] - b[0]).normalized()
		for j in n:
			var k: int = _vlak["v"].size()
			for q: Array in [[a, j], [a, j + 1], [b, j + 1], [b, j]]:
				var w: float = TAU * float(q[1]) / n
				var r := Vector3(cos(w), 0, sin(w))
				_vlak["v"].append(r * float(q[0][0]) + Vector3(0, q[0][1], 0))
				_vlak["n"].append((r * h.x + Vector3(0, h.y, 0)).normalized())
				_vlak["c"].append(kleur)
			for q in [0, 2, 1, 0, 3, 2]:
				_vlak["i"].append(k + q)


## Tui, buis of staaf van a naar b.
func _lijn(a: Vector3, b: Vector3, dikte: float, kleur: Color) -> void:
	var k: int = _draad["v"].size()
	var d := (b - a).normalized()
	for q: Array in [[a, -1.0], [a, 1.0], [b, 1.0], [b, -1.0]]:
		_draad["v"].append(q[0])
		_draad["n"].append(d)
		_draad["c"].append(kleur)
		_draad["u"].append(Vector2(q[1], dikte * 0.5))
	for i in [0, 1, 2, 0, 2, 3]:
		_draad["i"].append(k + i)


## Plek en draaiing: oorsprong op (x, z), lokale +x langs (dx, dz), hoogte 0 = NAP.
static func _plek(x: float, z: float, dx := 1.0, dz := 0.0) -> Transform3D:
	var l := Vector3(dx, 0, dz).normalized()
	return Transform3D(Basis(l, Vector3.UP, l.cross(Vector3.UP)), Vector3(x, PEIL, z))


# ---------------------------------------------------------------- de iconen

func _maas() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OmgevingData.MAP + "maas.json"))
	if not d is Dictionary:
		return
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for p: Array in d["punten"]:
		v.append(Vector3(p[0], 0.0, p[1]))
		n.append(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array(d["driehoeken"])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.10, 0.15, 0.17)
	water.roughness = 0.22
	water.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.surface_set_material(0, water)
	_zet("NieuweMaas", m, Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0)))


## De Zwaan: x langs de brug (+ = Kop van Zuid), oorsprong op de pijler van de pyloon.
func _erasmusbrug() -> void:
	_begin()
	var dek := [[-385, 9.5], [-330, 12.1], [-270, 14.1], [-210, 15.9], [-150, 16.6], [-90, 16.3], [-30, 14.7], [30, 12.4], [90, 10.3], [150, 8.1], [210, 6.0], [270, 4.4]]
	_dek(dek, -16.8, 16.8, 2.4, Color(0.80, 0.84, 0.87, 0.35))
	for x: float in [-284.0, 0.0, 92.0, 160.0]:
		_koker([[Vector3(x, -4, 0), 6.0, 20.0], [Vector3(x, _hoog(dek, x) - 2.4, 0), 5.0, 18.0]], BETON)
	# twee poten die naar achteren leunen, samenkomen bij de knik en dan bijna recht omhoog gaan
	for k: float in [-1.0, 1.0]:
		_koker([[Vector3(-3, 6, k * 20.5), 3.2, 1.9], [Vector3(11, 34, k * 14.5), 3.7, 1.9], [Vector3(20, 52, k * 9.6), 4.0, 1.9],
			[Vector3(28, 72, k * 5.4), 4.3, 1.9], [Vector3(30, 90, k * 3.2), 3.8, 1.8], [Vector3(31.5, 112, k * 2.0), 3.0, 1.6],
			[Vector3(33, 139, k * 1.0), 1.7, 1.0]], WIT)
	_koker([[Vector3(27.4, 70, 0), 3.2, 5.0], [Vector3(28.3, 76, 0), 3.2, 4.4]], WIT)
	# voortuien: 16 aan elke kant, waaiervormig naar het lange dek; achter twee zware tuien
	for i in 16:
		var f := i / 15.0
		var x := lerpf(-42.0, -276.0, f)
		for k: float in [-1.0, 1.0]:
			_lijn(Vector3(lerpf(26.5, 30.0, f), lerpf(80.0, 130.0, f), k * 1.8), Vector3(x, _hoog(dek, x), k * 6.5), 0.32, TUI)
	for k: float in [-1.0, 1.0]:
		_lijn(Vector3(33.5, 131, k * 1.2), Vector3(84, 12, k * 15.0), 1.1, WIT)
	_klaar("Erasmusbrug", _plek(-1971, 2953, 0.839, 0.544))


## Twee rode jukken; x langs de brug (+ = Noordereiland), oorsprong bij het noordelijke juk.
func _willemsbrug() -> void:
	_begin()
	var dek := [[-60, 10.4], [0, 12.2], [60, 13.3], [135, 13.9], [210, 13.2], [270, 11.6], [330, 9.4], [400, 6.5]]
	_dek(dek, -17.5, 17.5, 2.6, DEK)
	for j: float in [0.0, 265.6]:
		var naar := 1.0 if j < 1.0 else -1.0
		for k: float in [-1.0, 1.0]:
			_koker([[Vector3(j, -4, k * 21.5), 4.0, 4.0], [Vector3(j, 5, k * 21.5), 4.0, 4.0]], BETON)
			_koker([[Vector3(j, 5, k * 21.0), 2.3, 2.0], [Vector3(j, 65, k * 8.0), 2.0, 1.8]], ROOD)
			for d: float in [62.0, 122.0]:
				_lijn(Vector3(j, 63 if d > 100.0 else 58, k * 8.6), Vector3(j + naar * d, _hoog(dek, j + naar * d), k * 16.5), 0.7, ROOD)
			_lijn(Vector3(j, 63, k * 8.6), Vector3(j - naar * 62.0, 9.5, k * 16.5), 0.9, ROOD)
			_lijn(Vector3(j, 58, k * 8.6), Vector3(j - naar * 40.0, 10.5, k * 16.5), 0.7, ROOD)
		_koker([[Vector3(j, 58.5, 0), 2.0, 9.8], [Vector3(j, 65, 0), 2.0, 8.4]], ROOD)
		_koker([[Vector3(j, 8.0, 0), 2.0, 19.5], [Vector3(j, 11.0, 0), 2.0, 19.0]], ROOD)
	_klaar("Willemsbrug", _plek(-1441, 1951, 0.590, 0.807))


## De Hef met het val omhoog, zoals hij al jaren staat. x langs het spoor, oorsprong bij de noordelijke toren.
func _hef() -> void:
	_begin()
	var l := 65.4
	for x: float in [0.0, l]:
		_koker([[Vector3(x, -4, 0), 6.0, 9.0], [Vector3(x, 8, 0), 5.0, 8.5]], BETON)
		var naar := -1.0 if x < 1.0 else 1.0
		for k: float in [-6.5, 6.5]:
			var recht := x - naar * 3.5
			_lijn(Vector3(recht, 8, k), Vector3(recht, 66, k), 1.5, HEF)
			_lijn(Vector3(x + naar * 7.0, 8, k), Vector3(x + naar * 1.0, 66, k), 1.3, HEF)      # schuine achterpoot
			for i in 5:
				var y0 := 8.0 + i * 11.6
				var y1 := y0 + 11.6
				var a := x + naar * lerpf(7.0, 1.0, (y0 - 8.0) / 58.0)
				var b := x + naar * lerpf(7.0, 1.0, (y1 - 8.0) / 58.0)
				_lijn(Vector3(recht, y0, k), Vector3(b, y1, k), 0.7, HEF)
				_lijn(Vector3(a, y0, k), Vector3(recht, y1, k), 0.7, HEF)
				_lijn(Vector3(recht, y1, k), Vector3(b, y1, k), 0.7, HEF)
		for i in 5:
			_lijn(Vector3(x - naar * 3.5, 19.6 + i * 11.6, -6.5), Vector3(x - naar * 3.5, 19.6 + i * 11.6, 6.5), 0.8, HEF)
		_koker([[Vector3(x, 64, 0), 5.0, 8.0], [Vector3(x, 69, 0), 3.6, 7.0]], HEF)
	_vakwerk(3.5, l - 3.5, 48.0, 9, func(_f: float) -> float: return 8.0)
	_vakwerk(-65.0, -5.0, 10.0, 8, func(f: float) -> float: return 3.0 + 9.0 * sin(PI * f))
	_vakwerk(l + 5.0, l + 77.0, 10.0, 9, func(f: float) -> float: return 3.0 + 9.0 * sin(PI * f))
	_klaar("DeHef", _plek(-1188.5, 2448, 0.687, 0.726))


## Spoorbrug van x0 tot x1 met twee vakwerkliggers; hoog(f) geeft de hoogte van de ligger langs de brug.
func _vakwerk(x0: float, x1: float, y: float, n: int, hoog: Callable) -> void:
	_koker([[Vector3((x0 + x1) * 0.5, y - 1.0, 0), (x1 - x0) * 0.5, 4.6], [Vector3((x0 + x1) * 0.5, y, 0), (x1 - x0) * 0.5, 4.6]], HEF)
	for k: float in [-4.6, 4.6]:
		for i in n:
			var a := Vector3(lerpf(x0, x1, float(i) / n), y, k)
			var b := Vector3(lerpf(x0, x1, float(i + 1) / n), y, k)
			var ha := Vector3(0, hoog.call(float(i) / n), 0)
			var hb := Vector3(0, hoog.call(float(i + 1) / n), 0)
			_lijn(a + ha, b + hb, 0.9, HEF)
			_lijn(b, b + hb, 0.6, HEF)
			_lijn(a if i % 2 == 0 else a + ha, b + hb if i % 2 == 0 else b, 0.6, HEF)


func _euromast() -> void:
	_begin()
	_draai([[9.5, 3.0], [9.5, 10.5], [4.5, 10.6]], BETON)
	_draai([[4.5, 3.0], [4.5, 90.0]], BETON)
	_koker([[Vector3(0, 32, 5.5), 7.0, 3.0], [Vector3(0, 35.5, 5.5), 7.0, 3.0]], WIT)      # de scheepsbrug op 32 m
	_draai([[4.5, 86.0], [8.0, 90.5], [15.5, 94.0]], WIT)      # het kraaiennest: wit, met een donkere band ramen
	_draai([[15.5, 94.0], [16.8, 96.6]], DONKER)
	_draai([[16.8, 96.6], [17.0, 98.4], [16.0, 98.6], [8.8, 99.0]], WIT)
	_draai([[8.8, 99.0], [8.8, 103.0]], DONKER)
	_draai([[8.8, 103.0], [9.2, 106.5], [7.5, 109.5], [6.0, 111.5], [2.0, 113.0]], WIT)
	_draai([[1.9, 112.0], [1.9, 172.0], [1.2, 176.5], [0.35, 177.0], [0.25, 185.0]], WIT, 12)      # Space Tower
	_draai([[1.9, 128.0], [4.4, 128.6], [4.4, 131.6], [1.9, 132.4]], WIT, 16)      # de draaiende cabine
	_klaar("Euromast", _plek(-3393, 3322.4))


## Onderaan bijna zwart, naar boven steeds lichter: daaraan herken je hem. Met de gevelshader, dus met ramen en avondlicht.
func _maastoren(gevel: Material) -> void:
	var b := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "k0": PackedByteArray(), "k1": PackedByteArray(), "i": PackedInt32Array()}
	var delen := [
		[[Vector2(-1505.5, 2966.2), Vector2(-1547.1, 2936.7), Vector2(-1566.4, 2963.9), Vector2(-1524.8, 2993.4)], 4.0, 19.0],
		[[Vector2(-1529.8, 2999.4), Vector2(-1515.8, 2979.6), Vector2(-1557.0, 2950.5), Vector2(-1571.0, 2970.3)], 4.0, 47.0],
		[[Vector2(-1531.7, 2993.5), Vector2(-1568.8, 2966.9), Vector2(-1580.4, 2983.0), Vector2(-1543.3, 3009.6)], 4.0, 111.0],
		[[Vector2(-1525.9, 2978.5), Vector2(-1558.7, 2941.8), Vector2(-1573.9, 2955.3), Vector2(-1541.0, 2992.0)], 4.0, 165.0],
		[[Vector2(-1538.9, 2984.6), Vector2(-1556.3, 2973.7), Vector2(-1559.6, 2978.9), Vector2(-1542.2, 2989.8)], 165.0, 171.0]]
	var hart := Vector2(-1544, 2973)
	for d: Array in delen:
		var r: Array = d[0]
		var m: Vector2 = (r[0] + r[1] + r[2] + r[3]) * 0.25
		var y: float = d[1]
		while y < d[2] - 0.1:
			var y1 := minf(y + 13.0, d[2])
			var licht := int(lerpf(30.0, 215.0, clampf(y / 155.0, 0.0, 1.0)))
			for j in 4:
				var p: Vector2 = r[j]
				var q: Vector2 = r[(j + 1) % 4]
				var n := (q - p).orthogonal().normalized()
				if n.dot((p + q) * 0.5 - m) < 0.0:
					n = -n
				_gevelvlak(b, [Vector3(p.x, y, p.y), Vector3(q.x, y, q.y), Vector3(q.x, y1, q.y), Vector3(p.x, y1, p.y)], Vector3(n.x, 0, n.y), hart,
					[Vector2(0, 0), Vector2(p.distance_to(q), 0), Vector2(p.distance_to(q), y1 - y), Vector2(0, y1 - y)], Vector2(p.distance_to(q), y1 - y), [licht, licht, licht + 3, 0])
			y = y1
		var dak: Array = r.map(func(p: Vector2) -> Vector3: return Vector3(p.x, d[2], p.y))
		_gevelvlak(b, dak, Vector3.UP, hart, [Vector2(0, 0), Vector2(40, 0), Vector2(40, 20), Vector2(0, 20)], Vector2(0, d[2]), [120, 120, 120, 255])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b["v"]
	arr[Mesh.ARRAY_NORMAL] = b["n"]
	arr[Mesh.ARRAY_TEX_UV] = b["uv"]
	arr[Mesh.ARRAY_TEX_UV2] = b["uv2"]
	arr[Mesh.ARRAY_CUSTOM0] = b["k0"]
	arr[Mesh.ARRAY_CUSTOM1] = b["k1"]
	arr[Mesh.ARRAY_INDEX] = b["i"]
	var vlag := (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var m3 := ArrayMesh.new()
	m3.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, vlag)
	m3.surface_set_material(0, gevel)
	_zet("Maastoren", m3, _plek(hart.x, hart.y))
	_begin()
	_koker([[Vector3(-6, 171, 8), 0.5, 0.5], [Vector3(-6, 177.7, 8), 0.25, 0.25]], WIT)
	_klaar("MaastorenMast", _plek(hart.x, hart.y))


## Eén vlak voor de gevelshader; Godot tekent de kant waar de punten met de klok mee lopen.
func _gevelvlak(b: Dictionary, p: Array, n: Vector3, hart: Vector2, uv: Array, uv2: Vector2, kleur: Array) -> void:
	var k: int = b["v"].size()
	for j in 4:
		b["v"].append(p[j] - Vector3(hart.x, 0, hart.y))
		b["n"].append(n)
		b["uv"].append(uv[j])
		b["uv2"].append(uv2)
		b["k0"].append_array(PackedByteArray(kleur))
		b["k1"].append_array(PackedByteArray([97, 44, 4 * 16 + 8, 255]))
	var voor: bool = (p[1] - p[0]).cross(p[2] - p[0]).dot(n) < 0.0
	b["i"].append_array(PackedInt32Array([k, k + 1, k + 2, k, k + 2, k + 3] if voor else [k, k + 2, k + 1, k, k + 3, k + 2]))


## De grote M op het dak van de Montevideo.
func _montevideo() -> void:
	_begin()
	for z: float in [-0.4, 0.4]:
		for s: Array in [[-4, 0, -4, 8.5], [4, 0, 4, 8.5], [-4, 8.5, 0, 3.5], [4, 8.5, 0, 3.5]]:
			_lijn(Vector3(s[0], 143.5 + s[1], z), Vector3(s[2], 143.5 + s[3], z), 1.5, WIT)
	_klaar("MontevideoM", _plek(-2095, 3502, 0.8, 0.6))
