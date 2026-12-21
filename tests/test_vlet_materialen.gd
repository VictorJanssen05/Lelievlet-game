extends SceneTree
# godot --headless --script res://tests/test_vlet_materialen.gd
var failures := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _initialize() -> void:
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
	var start := BoatBuilder._chain_start(BoatBuilder.vis_model(), tack, Vector3(2.855,0.754,0), model)
	var src := BoatBuilder.vis_model()
	var fittings := src.get_part_mesh("vfit") if src != null else model.get_part_mesh("hull")
	var contact := INF
	for vertex: Vector3 in fittings.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		contact = minf(contact, vertex.distance_to(start))
	check(contact < 0.001, "onderkant op bestaand beslag")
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
