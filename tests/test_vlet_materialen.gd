extends SceneTree
# godot --headless --script res://tests/test_vlet_materialen.gd
var failures := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _check_eye_selection() -> void:
	# A different spacing than the fallback, with an open outer edge.
	var faces: Array[PackedVector2Array] = []
	for rect in [Rect2(2.61,0.73,0.21,0.012), Rect2(2.61,0.756,0.21,0.012),
			Rect2(2.61,0.74,0.05,0.018), Rect2(2.674,0.74,0.082,0.018),
			Rect2(2.77,0.74,0.05,0.018)]:
		var a: Vector2 = rect.position
		var b: Vector2 = rect.end
		faces.append(PackedVector2Array([a, Vector2(b.x,a.y), b]))
		faces.append(PackedVector2Array([a, b, Vector2(a.x,b.y)]))
	var actual := BoatBuilder._scan_eyes(faces)
	check(actual.distance_to(Vector3(2.763,0.749,0)) < 0.002, "voorste bestaande opening")


func _initialize() -> void:
	_check_eye_selection()
	for name in ["casco", "hull", "zeil", "water", "water_woest"]:
		var shader := load("res://shaders/%s.gdshader" % name) as Shader
		check(shader != null and not shader.get_shader_uniform_list().is_empty(), name)
	var paint := BoatMaterials.haal("casco_rood") as ShaderMaterial
	check(paint.get_shader_parameter("u_kleur") == ModelData.COL_HULL, "rode lak")
	check(paint.get_shader_parameter("u_huid") is Texture2D, "lakstructuur")
	var weave: Texture2D = BoatMaterials.haal("zeil").get_shader_parameter("u_weving")
	check(weave != null and weave.get_width() > 0, "weefsel")
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	var builder := BoatBuilder.new(model, Vector3.UP)
	var boat := builder.build_lelievlet({"fsi":true, "crew":false})
	var jib: Dictionary = boat.parts.jib
	var tack: Vector3 = jib.jib.T
	check(tack.distance_to(phys.jib_cloth.jib_tack) < 0.0001, "halshoek conform tuigplan")
	var verts: PackedVector3Array = jib.front.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(verts[0].distance_to(tack) < 0.0001, "halshoek op het doek")
	var material := builder._get_hull_material()
	check(material.get_shader_parameter("u_bei") == ModelData.COL_BEIGE, "beige dolboord en hanenkam")
	check(material.get_shader_parameter("u_yel") == ModelData.COL_STRIPE, "geel berghout")
	var src := BoatBuilder.vis_model()
	var eye := BoatBuilder._front_eye(src)
	if src == null:
		check(eye.is_equal_approx(Vector3(2.780,0.747,0)), "sluiting op het voorste oog")
	var pin: MeshInstance3D = boat.group.get_node("HarpSluiting")
	var left := false
	var right := false
	for v: Vector3 in pin.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if Vector2(v.x-eye.x,v.y-eye.y).length() < BoatBuilder.EYE_R:
			left = left or v.z < -0.015
			right = right or v.z > 0.015
	check(left and right, "pen door beide zijden van de hanenkam")
	var start := eye + Vector3.UP*0.025
	var chain: MeshInstance3D = boat.group.get_node_or_null("Fokkenkettinkje")
	if chain != null:
		var near := INF
		var bottom := INF
		for v: Vector3 in chain.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			near = minf(near, v.distance_to(tack))
			bottom = minf(bottom, v.distance_to(start))
		check(near < 0.005 and bottom < 0.012, "kettinkje raakt beide uiteinden")
	else:
		check(start.distance_to(tack) <= 0.004, "bestaand beslag raakt de hals")
	boat.group.free()
	quit(1 if failures else 0)
