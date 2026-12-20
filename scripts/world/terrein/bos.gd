class_name Bos
extends RefCounted
## De duizenden bomen rond de plas. Ze staan in vakken, zodat wat buiten beeld is niet getekend wordt, en elk vak
## heeft een dichtbij- en een veraf-versie van de kronen.

const VAK := 200.0
const DICHTBIJ := 260.0      # vanaf hier de eenvoudige kroon


## Boomkroon voor de duizenden bomen rond de plas: plukken blad op kaartjes rond een donkere kern (straal ongeveer 1).
static func kroon_mesh(kaartjes: int, kern: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var bollen := [[Vector3(0, 0.1, 0), 0.75], [Vector3(0.45, -0.15, 0.2), 0.55], [Vector3(-0.4, -0.1, -0.25), 0.58], [Vector3(0.1, -0.25, -0.5), 0.5], [Vector3(-0.15, 0.45, 0.2), 0.5], [Vector3(0.3, 0.3, -0.3), 0.45]]
	var groot := sqrt(78.0 / kaartjes)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in kaartjes:
		var bol: Array = bollen[i % bollen.size()]
		var d := Vector3(rng.randfn(), rng.randfn() + 0.25, rng.randfn()).normalized()
		var c: Vector3 = bol[0] + d * float(bol[1]) * rng.randf_range(0.60, 1.0)
		var n := (d + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.35).normalized()
		var x := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized().rotated(n, rng.randf() * TAU)
		var y := n.cross(x)
		var h := rng.randf_range(0.34, 0.50) * minf(groot, 1.6)
		var id := rng.randf()
		for q in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
			var p: Vector3 = c + x * h * q[0] + y * h * q[1]
			var ao := 0.45 + 0.55 * clampf((p.y + 0.9) / 1.6, 0.0, 1.0)
			st.set_color(Color(ao, ao, ao))
			st.set_uv(Vector2(q[0] * 0.5 + 0.5, q[1] * 0.5 + 0.5))
			st.set_uv2(Vector2(id, 0))
			st.set_normal((c + (p - c) * 0.6 + Vector3(0, 0.25, 0)).normalized())
			st.add_vertex(p)
	if not kern:
		return st.commit()
	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	sph.radial_segments = 7
	sph.rings = 4
	var a := sph.get_mesh_arrays()
	for bol in bollen.slice(0, 4):
		for k in a[Mesh.ARRAY_INDEX]:
			var v: Vector3 = a[Mesh.ARRAY_VERTEX][k]
			st.set_color(Color(0.7, 0.7, 0.7))
			st.set_uv(Vector2(-1, 0))
			st.set_uv2(Vector2.ZERO)
			st.set_normal(v)
			st.add_vertex(bol[0] + v * float(bol[1]) * 0.60)
	return st.commit()


static func zet(ouder: Node3D, dichtbij: Mesh, veraf: Mesh, stam: Mesh, kronen: Array[Transform3D], kleuren: Array[Color], stammen: Array[Transform3D]) -> void:
	var vakken := {}
	for i in kronen.size():
		var k := Vector2i((Vector2(kronen[i].origin.x, kronen[i].origin.z) / VAK).floor())
		if not vakken.has(k):
			vakken[k] = []
		vakken[k].append(i)
	for k in vakken:
		var ids: Array = vakken[k]
		for soort in 3:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = soort < 2
			mm.mesh = [dichtbij, veraf, stam][soort]
			mm.instance_count = ids.size()
			for i in ids.size():
				mm.set_instance_transform(i, stammen[ids[i]] if soort == 2 else kronen[ids[i]])
				if soort < 2:
					mm.set_instance_color(i, kleuren[ids[i]])
			var mi := MultiMeshInstance3D.new()
			mi.name = ["Kronen", "KronenVer", "Stammen"][soort]
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			if soort == 0:
				mi.visibility_range_end = DICHTBIJ
			elif soort == 1:
				mi.visibility_range_begin = DICHTBIJ
			ouder.add_child(mi, true)
