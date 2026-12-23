class_name Sier
extends Node3D
## 3D-kozijnen, deuren, goten, windveren, nokken en balkons van de huizen langs het water (tools/omgeving/sier.py).
## Eén klein model per soort raam, dat de shader op maat rekt zonder dat de lijsten dikker worden: duizenden ramen in een paar tekenopdrachten.

const DICHTBIJ := 260.0       # tot hier echte diepte, daarna een vlak raam met dezelfde kleuren
const BALK_VER := 650.0
enum { LIJST, GLAS, DORPEL, PANEEL }

static var raam_mat: ShaderMaterial = null       # Daylight zet hier het avondlicht in

var ramen := 0
var modellen: Array[Mesh] = []
var vlak: Mesh = null
var kist: Mesh = null
var _pos := PackedVector3Array()
var _nor := PackedVector3Array()
var _anker := PackedVector2Array()      # hoek van het raam waar het punt aan vastzit (-0,5 .. 0,5)
var _deel := PackedVector2Array()       # welk onderdeel


func bouw(lagen: Texture, lagen_n: Texture) -> void:
	var d := OmgevingData.lees("sier.bin")
	if d.is_empty():
		return
	raam_mat = ShaderMaterial.new()
	raam_mat.shader = load("res://shaders/omgeving/raam.gdshader")
	var balk_mat := ShaderMaterial.new()
	balk_mat.shader = load("res://shaders/omgeving/balk.gdshader")
	balk_mat.set_shader_parameter("t_lagen", lagen)
	balk_mat.set_shader_parameter("t_lagen_n", lagen_n)
	for s in 7:
		modellen.append(_raam(s, true))
	vlak = _raam(0, false)
	kist = BoxMesh.new()
	(kist as BoxMesh).material = balk_mat
	zet_delen(d["delen"])


## Nieuwe Sier met dezelfde modellen, voor een vak van de vaarroute (RouteLader).
func zelfde() -> Sier:
	var s := Sier.new()
	s.modellen = modellen
	s.vlak = vlak
	s.kist = kist
	return s


func zet_delen(delen: Array) -> void:
	var zicht := float(Grafisch.wil("zicht"))
	for deel: Dictionary in delen:
		var hart := Vector3(float(deel["x"]), 0.0, float(deel["z"]))
		var r: PackedFloat32Array = deel["raam"]
		var per_soort := [[], [], [], [], [], [], []]
		for i in r.size() / 9:
			per_soort[int(r[i * 9 + 6])].append(i * 9)
		for s in 7:
			if not per_soort[s].is_empty():
				_zet_ramen(hart, r, per_soort[s], modellen[s], 0.0, DICHTBIJ * zicht)
		var alle := range(0, r.size(), 9)
		if not alle.is_empty():
			_zet_ramen(hart, r, alle, vlak, DICHTBIJ * zicht, 0.0)
		ramen += alle.size()
		_zet_balken(hart, deel["balk"], kist, BALK_VER * zicht)


static func _kleur(v: float) -> Color:
	var i := int(v)
	return Color8(i >> 16, (i >> 8) & 255, i & 255)


func _zet_ramen(hart: Vector3, r: PackedFloat32Array, wie: Array, model: Mesh, van: float, tot: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = model
	mm.instance_count = wie.size()
	for k in wie.size():
		var i: int = wie[k]
		mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, r[i + 3]), Vector3(r[i], r[i + 1], r[i + 2]) - hart))
		mm.set_instance_color(k, _kleur(r[i + 8]))
		mm.set_instance_custom_data(k, Color(r[i + 4], r[i + 5], r[i + 7], r[i + 6]))
	_zet(mm, hart, van, tot, false)


func _zet_balken(hart: Vector3, b: PackedFloat32Array, kist: Mesh, tot: float) -> void:
	if b.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = kist
	mm.instance_count = b.size() / 9
	for k in mm.instance_count:
		var i := k * 9
		var p := Vector3(b[i], b[i + 1], b[i + 2])
		var q := Vector3(b[i + 3], b[i + 4], b[i + 5])
		var x := (q - p).normalized()
		var z := x.cross(Vector3.UP)
		z = z.normalized() if z.length() > 0.05 else Vector3.RIGHT
		var y := z.cross(x)
		mm.set_instance_transform(k, Transform3D(Basis(x * (p.distance_to(q) + 0.02), y * b[i + 7], z * b[i + 6]), (p + q) * 0.5 - hart))
		mm.set_instance_color(k, _kleur(b[i + 8]))
	_zet(mm, hart, 0.0, tot, false)


func _zet(mm: MultiMesh, hart: Vector3, van: float, tot: float, schaduw: bool) -> void:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = hart
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if schaduw else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_begin = van
	mi.visibility_range_end = tot
	add_child(mi)


# ------------------------------------------------------------------ modellen
## Rechthoek in het vlak van de muur: hoeken als [anker (deel van de maat), afstand in m].
func _punt(ax: float, ay: float, x: float, y: float, z: float, n: Vector3, deel: int) -> void:
	_pos.append(Vector3(x, y, z))
	_nor.append(n)
	_anker.append(Vector2(ax, ay))
	_deel.append(Vector2(deel, 0.0))


func _vier(a: Array, n: Vector3, deel: int) -> void:
	for i in [0, 2, 1, 0, 3, 2]:
		_punt(a[i][0], a[i][1], a[i][2], a[i][3], a[i][4], n, deel)


## Balk evenwijdig aan de muur tussen twee hoeken (elk [ankerx, ankery, dx, dy]), van diepte z0 tot z1.
func _lat(l: Array, h: Array, z0: float, z1: float, deel: int) -> void:
	var lo := [l[0], l[1], l[2], l[3]]
	var ro := [h[0], l[1], h[2], l[3]]
	var rb := [h[0], h[1], h[2], h[3]]
	var lb := [l[0], h[1], l[2], h[3]]
	_vier([lo + [z1], ro + [z1], rb + [z1], lb + [z1]], Vector3.BACK, deel)
	_vier([ro + [z1], ro + [z0], rb + [z0], rb + [z1]], Vector3.RIGHT, deel)
	_vier([lo + [z0], lo + [z1], lb + [z1], lb + [z0]], Vector3.LEFT, deel)
	_vier([lb + [z1], rb + [z1], rb + [z0], lb + [z0]], Vector3.UP, deel)
	_vier([lo + [z0], ro + [z0], ro + [z1], lo + [z1]], Vector3.DOWN, deel)


func _raam(soort: int, diep: bool) -> ArrayMesh:
	_pos.clear(); _nor.clear(); _anker.clear(); _deel.clear()
	if not diep:
		_vier([[-0.5, -0.5, 0.0, 0.0, 0.03], [0.5, -0.5, 0.0, 0.0, 0.03], [0.5, 0.5, 0.0, 0.0, 0.03], [-0.5, 0.5, 0.0, 0.0, 0.03]], Vector3.BACK, 4)
	else:
		var d := 0.075
		# kozijn rondom, met het glas 7 cm dieper
		_lat([-0.5, -0.5, 0.0, 0.0], [-0.5, 0.5, d, 0.0], 0.0, 0.10, LIJST)
		_lat([0.5, -0.5, -d, 0.0], [0.5, 0.5, 0.0, 0.0], 0.0, 0.10, LIJST)
		_lat([-0.5, 0.5, d, -d], [0.5, 0.5, -d, 0.0], 0.0, 0.10, LIJST)
		_lat([-0.5, -0.5, d, 0.0], [0.5, -0.5, -d, d], 0.0, 0.10, LIJST)
		_vier([[-0.5, -0.5, d, d, 0.025], [0.5, -0.5, -d, d, 0.025], [0.5, 0.5, -d, -d, 0.025], [-0.5, 0.5, d, -d, 0.025]], Vector3.BACK, GLAS)
		if soort != 3 and soort != 4:
			_lat([-0.5, -0.5, -0.07, -0.08], [0.5, -0.5, 0.07, 0.0], 0.0, 0.17, DORPEL)
		if soort == 0 or soort == 1:      # latei boven het raam
			_lat([-0.5, 0.5, -0.09, 0.0], [0.5, 0.5, 0.09, 0.16], 0.0, 0.035, DORPEL)
		match soort:
			0:      # schuifraam: wisseldorpel en een roede in het bovenlicht
				_lat([-0.5, 0.2, d, -0.03], [0.5, 0.2, -d, 0.03], 0.02, 0.08, LIJST)
				_lat([0.0, 0.2, -0.015, 0.0], [0.0, 0.5, 0.015, -d], 0.02, 0.06, LIJST)
			1:      # breed raam met een draairaam opzij
				_lat([0.2, -0.5, -0.04, d], [0.2, 0.5, 0.04, -d], 0.02, 0.09, LIJST)
			2:      # hoog raam met een lage dwarsregel
				_lat([-0.5, -0.25, d, -0.03], [0.5, -0.25, -d, 0.03], 0.02, 0.08, LIJST)
			3:      # voordeur met bovenlicht
				_lat([-0.5, 0.32, d, -0.035], [0.5, 0.32, -d, 0.035], 0.02, 0.09, LIJST)
				_lat([-0.5, -0.5, d, 0.02], [0.5, 0.32, -d, -0.035], 0.0, 0.05, PANEEL)
				_lat([-0.25, -0.35, 0.0, 0.0], [0.25, -0.08, 0.0, 0.0], 0.05, 0.075, PANEEL)
				_lat([-0.25, 0.0, 0.0, 0.0], [0.25, 0.26, 0.0, 0.0], 0.05, 0.075, PANEEL)
			6:      # 9-ruitsvenster
				for t in [-0.167, 0.167]:
					_lat([-0.5, t, d, -0.014], [0.5, t, -d, 0.014], 0.02, 0.06, LIJST)
					_lat([t, -0.5, -0.014, d], [t, 0.5, 0.014, -d], 0.02, 0.06, LIJST)
			4:      # openslaande deuren met roeden
				_lat([0.0, -0.5, -0.07, d], [0.0, 0.5, 0.07, -d], 0.02, 0.09, LIJST)
				for y in [-0.22, 0.12]:
					_lat([-0.5, y, d, -0.015], [0.5, y, -d, 0.015], 0.02, 0.06, LIJST)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _pos.duplicate()
	a[Mesh.ARRAY_NORMAL] = _nor.duplicate()
	a[Mesh.ARRAY_TEX_UV] = _anker.duplicate()
	a[Mesh.ARRAY_TEX_UV2] = _deel.duplicate()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, raam_mat)
	m.custom_aabb = AABB(Vector3(-2, -2, -0.5), Vector3(4, 4, 1))
	return m
