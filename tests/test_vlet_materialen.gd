extends SceneTree
# godot --headless --script res://tests/test_vlet_materialen.gd
var failures := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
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
	var eye := ModelData.FRONT_EYE
	var src := BoatBuilder.vis_model()
	if src != null:
		var stang: Node3D = boat.group.get_node("Zwaardstang")
		var hendel := stang.get_node("Scharnier/Zwaardhendel") as MeshInstance3D
		builder._zet_zwaard(boat.parts, [1.0])
		var laagste := func() -> Vector3:      # laagste punt van de hendel, in de boot
			var x := stang.transform * (hendel.get_parent() as Node3D).transform * hendel.transform
			var l := Vector3(0.0, 9.0, 0.0)
			for v: Vector3 in hendel.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				if (x * v).y < l.y:
					l = x * v
			return l
		var neer: float = laagste.call().y
		check(neer > 0.205 and neer < 0.235, "zwaard neer: de hendel ligt op de kast (%.3f m)" % neer)
		builder._zet_zwaard(boat.parts, [0.0])
		var op: Vector3 = laagste.call()
		var vrij := true      # onderweg niet door de doft (x -0,69 tot -0,48) en niet door de achterrand van de kast (x -0,073)
		for i in 61:
			builder._zet_zwaard(boat.parts, [i * 0.005])
			for deel: Node3D in [hendel, stang.get_node("Scharnier/ZwaardloperBoven")]:
				var x := stang.transform * (deel.get_parent() as Node3D).transform * deel.transform
				for v: Vector3 in (deel as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
					var p := x * v
					vrij = vrij and not (p.x < -0.478 and p.y > 0.355 and p.y < 0.39) and p.y > -0.1 and not (absf(p.x + 0.073) < 0.004 and p.y < 0.207)
		check(vrij, "zwaard ophalen: hendel en loper blijven vrij van de doft en de kast")
		builder._zet_zwaard(boat.parts, [0.0])
		check(op.x < -0.35 and op.y > -0.095 and op.y < -0.075, "zwaard op: de hendel ligt achter de kast op de vlonders (%.2f, %.3f m)" % [op.x, op.y])
		check((boat.group.get_node("vfit/Zwaardplaatje") as MeshInstance3D).get_surface_override_material(0) == BoatMaterials.in_kleur("beslag_rondhout", ModelData.COL_SPARFIT), "zwaardplaatje in de kleur van het beslag")
		# Bootje van de zeilschool: hendel en plaatje in de kleur van de boot, zwaard en lopers zwart; ook na wisselen van boot
		var kleuren := [Color("2060c0"), Color("e0c020")]
		var bootje := builder.build_lelievlet({"crew": false, "romp_kleur": kleuren[0], "bak_kleur": "2060c0", "onder_zwart": true, "binnen_kleur": Color("c3c7c8")})
		for kleur: Color in kleuren:
			builder.restyle(bootje, {"romp_kleur": kleur, "bak_kleur": kleur.to_html(false), "onder_zwart": true})
			for deel: String in ["Zwaardstang/Scharnier/Zwaardhendel", "vfit/Zwaardplaatje"]:
				var stuk := bootje.group.get_node(deel) as MeshInstance3D
				check(stuk.get_active_material(0) == BoatMaterials.in_kleur("beslag_rondhout", kleur), "Bootje: %s in de kleur van de boot" % deel.get_file().to_lower())
			var zwart := BoatMaterials.haal("antifouling")
			for deel: String in ["ZwaardloperOnder", "Scharnier/ZwaardloperBoven"]:
				check((bootje.group.get_node("Zwaardstang/" + deel) as MeshInstance3D).get_active_material(0) == zwart, "Bootje: %s zwart" % deel.get_file().to_lower())
			var blad := bootje.parts.board.get_child(0) as MeshInstance3D
			check(range(blad.mesh.get_surface_count()).all(func(i: int) -> bool: return blad.get_active_material(i) == zwart), "Bootje: zwaard zwart")
		for r: Dictionary in bootje.parts.ropes:      # niet meer rechtop in de zwaardkast
			check((r["mi"] as Node3D).transform != Transform3D.IDENTITY, "elke lijn zit meteen op zijn plek")
		bootje.group.free()
		var low := builder.build_lelievlet({"low_detail":true,"crew":false})
		for label in ["Berghout","Hanenkam","Dolboord"]:
			var part := boat.group.find_child(label,true,false) as MeshInstance3D
			check(part != null and part.mesh.resource_name == label and part.material_override != null, label+" afzonderlijk")
			check(low.group.find_child(label,true,false) != null, label+" ook bij lage detaillering")
		low.group.free()
	if src != null:
		var roer := boat.group.find_child("vrudder", true, false) as MeshInstance3D
		var gelijk := true
		var geverfd := 0
		for i in range(roer.mesh.get_surface_count()):
			var m := roer.get_surface_override_material(i) as ShaderMaterial
			if m == null or m.shader != paint.shader:
				continue
			geverfd += 1
			var in_boot: float = m.get_shader_parameter("u_anti") - m.get_shader_parameter("u_hoogte") + roer.get_parent().position.y
			gelijk = gelijk and absf(in_boot - paint.get_shader_parameter("u_anti")) < 0.0001 and m in BoatMaterials.rompen
		check(geverfd == 2 and gelijk, "waterlijn op het roer even hoog als op de romp, met dezelfde golven")
	var pin := boat.group.find_child("HarpSluiting",true,false) as MeshInstance3D
	var left := false
	var right := false
	for v: Vector3 in pin.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if Vector2(v.x-eye.x,v.y-eye.y).length() < BoatBuilder.EYE_R:
			left = left or v.z < -0.006
			right = right or v.z > 0.006
	check(left and right, "pen door beide zijden van de hanenkam")
	var start := eye + eye.direction_to(tack) * ModelData.SHACKLE
	var cloth := phys.jib_cloth
	var top := cloth.pos[cloth.nv*(cloth.nu+1)]
	var axis := eye.direction_to(top)
	check(top.distance_to(Vector3(1.097206,4.834432,0)) < 0.0001, "bestaande tophoek behouden")
	check((tack-eye).cross(axis).length() < 0.0001, "ketting en voorlijk in lijn")
	check(absf(tack.distance_to(cloth.jib_clew_ref)-Vector3(2.5357,0.9556,0).distance_to(Vector3(0.538,0.8592,0))) < 0.0001, "onderlijk even lang")
	# At the open end of the trim range the clew is clear of the lead limit.
	# Its height changes as it rotates about the inclined forestay.
	var setting: Array = SailCloth.SCHOOT_HOEK.back()
	var clew := tack + (cloth.jib_clew_ref-tack).rotated(axis,deg_to_rad(setting[1]))
	check(absf(cloth.sheet_length(setting[0])-clew.distance_to(cloth.lead_punt(0.45,1.0))) < 0.0001, "schootlengte volgt schuin voorlijk")
	for side in [-1.0,1.0]:
		cloth.reset_to_side(side)
		var deviation := 0.0
		for row in range(cloth.nv+1):
			deviation = maxf(deviation, (cloth.pos[row*(cloth.nu+1)]-eye).cross(axis).length())
		check(deviation < 0.0001, "recht voorlijk na wisselen van boeg")
	var wind := func(_p): return Vector3(-4,0,4)
	phys.vlm.solve(phys.main_cloth.pos,cloth.pos,wind,phys.hydro.cg_local,phys.mast_x_local,1.0,1.0,true,"normal",true)
	check(phys.vlm.jib_force.is_finite() and phys.vlm.jib_force.length() > 0.1 and phys.vlm.jib_torque.is_finite(), "fokkracht en moment")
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
	root.add_child(boat.group)
	phys.reset_state(0,0,0)
	if boat.parts.get("gaff_mi") != null:
		for hoist in [1.0,0.5,0.0]:
			phys.main_hoist = hoist
			phys.main_cloth.boom_angle = 0.6 - hoist
			builder.pose_boat_fsi(boat.parts,phys,0.0,false)
			var points: PackedVector3Array = boat.parts.main.front.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var boom: Transform3D = boat.parts.boom.transform
			var gaff: Transform3D = boom * boat.parts.gaff_piv.transform * boat.parts.gaff_mi.transform
			var err := 0.0
			for i in range(BoatBuilder.SAIL_NU+1):
				var bottom := boom.affine_inverse() * points[i]
				var upper := gaff.affine_inverse() * points[BoatBuilder.SAIL_NV*(BoatBuilder.SAIL_NU+1)+i]
				err = maxf(err,Vector2(bottom.y-phys.main_cloth.foot_dy,bottom.z).length())
				err = maxf(err,Vector2(upper.x+phys.main_cloth.head_dy,upper.z).length())
			check(err < 0.0001, "aansluiting grootzeil bij hijsstand "+str(hoist))
	boat.group.free()
	quit(1 if failures else 0)
