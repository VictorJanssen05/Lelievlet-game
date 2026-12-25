class_name Meubels
extends Node3D
## Bankjes, prullenbakken en wegwijzers langs de paden (data/omgeving/meubels.json, zie tools/omgeving/maak_meubels.py).
## Alleen uiterlijk; ze staan niet op het strand, in de havens of op het terrein van Maasgroep 18.

const VAK := 200.0
const VER := {"bank": 220.0, "bak": 160.0, "wijzer": 260.0}
const HOUT := Color(0.30, 0.17, 0.085)
const STAAL := Color(0.055, 0.065, 0.06)
const GROEN := Color(0.030, 0.075, 0.045)
const BETON := Color(0.36, 0.35, 0.32)

var aantal := {}


func bouw(lake: LakeData, site: MaasgroepSite) -> void:
	name = "Meubels"
	var pad := Kaart.map(OmgevingData.kaart) + "meubels.json"
	if not FileAccess.file_exists(pad):
		return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(pad))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.75
	var vormen := {"bank": _bank(), "bak": _bak(), "wijzer": _wijzer()}
	for soort: String in vormen:
		var vakken := {}
		for p: Array in d[soort]:
			var x := float(p[0])
			var z := float(p[1])
			var s := lake.land_sdf(x, z)
			if s < 1.0 or lake.is_beach(x, z, s) or site.contains(x, z, 2.0) or not is_nan(site.havens.deck_h(x, z)):
				continue
			var k := Vector2i((Vector2(x, z) / VAK).floor())
			if not vakken.has(k):
				vakken[k] = []
			var draai := float(p[2]) if p.size() > 2 else fposmod(x * 1.7 + z, TAU)
			vakken[k].append(Transform3D(Basis(Vector3.UP, draai), Vector3(x, OmgevingData.hoogte(x, z), z)))
		aantal[soort] = 0
		for k: Vector2i in vakken:
			var hart := Vector3((k.x + 0.5) * VAK, 0.0, (k.y + 0.5) * VAK)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = vormen[soort]
			mm.instance_count = vakken[k].size()
			for i in vakken[k].size():
				mm.set_instance_transform(i, (vakken[k][i] as Transform3D).translated(-hart))
			aantal[soort] += mm.instance_count
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.position = hart
			mi.material_override = mat
			mi.visibility_range_end = (float(VER[soort]) + VAK * 0.5) * float(Grafisch.wil("zicht"))
			add_child(mi)


static func _doos(st: SurfaceTool, x: Transform3D, maat: Vector3, kl: Color) -> void:
	for as_ in 3:
		for kant: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[as_] = kant
			var a := Vector3.ZERO
			a[(as_ + 1) % 3] = 1.0
			var b := n.cross(a)
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				st.set_normal((x.basis * n).normalized())
				st.set_color(kl)
				st.add_vertex(x * ((n + a * q.x + b * q.y) * maat * 0.5))


static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _op(x: float, y: float, z := 0.0, hel := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, hel), Vector3(x, y, z))


## Parkbankje van 1,8 m: houten latten op stalen poten, op een betontegel. Kijkt naar +X.
static func _bank() -> ArrayMesh:
	var st := _st()
	_doos(st, _op(0.05, 0.0), Vector3(0.95, 0.06, 2.1), BETON)
	for i in 4:
		_doos(st, _op(-0.17 + i * 0.125, 0.455 + 0.006 * i, 0.0, 0.05), Vector3(0.105, 0.038, 1.8), HOUT * (0.88 + 0.12 * (i % 3)))
	for i in 3:
		_doos(st, _op(-0.265 - i * 0.030, 0.60 + i * 0.125, 0.0, 0.24), Vector3(0.036, 0.105, 1.8), HOUT * (1.1 - 0.1 * (i % 2)))
	for z: float in [-0.68, 0.68]:
		_doos(st, _op(0.17, 0.225, z), Vector3(0.05, 0.42, 0.05), STAAL)
		_doos(st, _op(-0.21, 0.225, z), Vector3(0.05, 0.42, 0.05), STAAL)
		_doos(st, _op(-0.02, 0.425, z), Vector3(0.44, 0.03, 0.05), STAAL)
		_doos(st, _op(-0.275, 0.665, z, 0.24), Vector3(0.03, 0.48, 0.05), STAAL)
	return st.commit()


## Groene prullenbak met dakje en een open kier.
static func _bak() -> ArrayMesh:
	var st := _st()
	_doos(st, _op(0, 0.03), Vector3(0.40, 0.06, 0.40), BETON)
	_doos(st, _op(0, 0.44), Vector3(0.46, 0.76, 0.46), GROEN)
	_doos(st, _op(0, 0.90), Vector3(0.36, 0.18, 0.36), Color(0.008, 0.008, 0.008))
	for x: float in [-0.21, 0.21]:
		for z: float in [-0.21, 0.21]:
			_doos(st, _op(x, 0.91, z), Vector3(0.04, 0.20, 0.04), GROEN)
	_doos(st, _op(0, 1.03), Vector3(0.52, 0.05, 0.52), GROEN * 1.25)
	return st.commit()


## Wegwijzer: witte paal met drie bordjes met een rode punt.
static func _wijzer() -> ArrayMesh:
	var st := _st()
	_doos(st, _op(0, 1.25), Vector3(0.08, 2.5, 0.08), Color(0.62, 0.62, 0.60))
	for i in 3:
		var x := Transform3D(Basis(Vector3.UP, [0.2, 2.6, 4.4][i]), Vector3(0, 2.36 - i * 0.2, 0))
		_doos(st, x * _op(0.42, 0), Vector3(0.70, 0.15, 0.025), Color(0.78, 0.78, 0.75))
		_doos(st, x * _op(0.80, 0), Vector3(0.07, 0.15, 0.026), Color(0.50, 0.03, 0.03))
	return st.commit()
