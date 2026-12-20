## PROEF, geen onderdeel van het spel: eerste versie van het kaartjesbos (zie ONDERZOEK-BOS.md). Wordt vervangen door het echte bos.
## Draaien: zet KIEK op deze map (met een submap uit/) en start godot --path . --resolution 1600x900 --script res://tools/bosproef/proto.gd
extends SceneTree
var S := OS.get_environment("KIEK")
var lake; var main; var mats_a; var mats_n
var info := []
func _initialize() -> void: _go.call_deferred()
func shader(p: String) -> Shader:
	var s := Shader.new(); s.code = FileAccess.get_file_as_string(S + "/" + p); return s
func bak(ruis: Texture2D) -> void:
	var TG = load("res://scripts/world/terrein/terrein_groen.gd"); var TM = load("res://scripts/world/terrein/terrein_materialen.gd")
	var vp := SubViewport.new()
	vp.own_world_3d = true; vp.transparent_bg = true; vp.size = Vector2i(512, 512); vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.far = 200.0
	vp.add_child(cam); cam.current = true
	var houder := Node3D.new(); vp.add_child(houder)
	var sh := Shader.new()
	var code := FileAccess.get_file_as_string("res://shaders/terrein/blad.gdshader").replace("depth_prepass_alpha", "unshaded")
	code = code.replace("void vertex()", "uniform int modus = 0;\nuniform float straal = 4.0;\nvoid vertex()")
	var e := code.rfind("}")
	sh.code = code.substr(0, e) + "\tif (modus == 1) { vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; ALBEDO = vec3(NORMAL.xy * 0.5 + 0.5, clamp(length((wp - kroon) * vec3(1.0, 0.8, 1.0)) / straal, 0.0, 1.0)); }\n}\n"
	var bm := ShaderMaterial.new(); bm.shader = sh
	bm.set_shader_parameter("t_blad", TM.tex("blad.png")); bm.set_shader_parameter("t_ruis", ruis)
	var sm := ShaderMaterial.new(); sm.shader = shader("boomfoto.gdshader"); sm.set_shader_parameter("t", TM.tex("schors_kleur.jpg"))
	var gr := {"zaad": 21, "stammen": 1, "schuin": 0.03, "voet": 0.0, "niv_blad": false, "hoog": 8.5, "dik": 0.24, "niv": 3, "kids": [0, 8, 10, 18], "vanaf": 0.22, "spreid": 1.0, "kort": 0.42, "krom": 0.10, "licht": 0.20, "stap": 0.4, "blad": 7, "blad_m": 0.21, "blad_op": 0.2, "kleur": Vector3(0.66, 0.74, 0.36)}
	var soorten := [[{"zaad": 21}], [{"zaad": 22, "hoog": 7.5, "spreid": 0.85}], [{"zaad": 23, "hoog": 9.5, "kort": 0.36}],
		[{"zaad": 31, "hoog": 11.0, "spreid": 0.45, "kort": 0.30, "licht": 0.5, "kids": [0, 5, 7, 18], "kleur": Vector3(0.60, 0.74, 0.40)}],
		[{"zaad": 41, "hoog": 5.5, "stammen": 2, "schuin": 0.35, "voet": 0.2, "licht": -0.55, "kort": 0.62, "kleur": Vector3(0.82, 0.88, 0.50)}],
		[{"zaad": 51, "hoog": 2.6, "stammen": 5, "schuin": 0.7, "voet": 0.3, "dik": 0.06, "vanaf": 0.05, "kort": 0.55, "kids": [0, 5, 6, 8], "blad": 8, "kleur": Vector3(0.62, 0.74, 0.38)}]]
	var ia: Array[Image] = []; var inn: Array[Image] = []
	for s in soorten:
		var o := gr.duplicate(); o.merge(s[0], true)
		var d: Dictionary = TG.boom(houder, Vector3.ZERO, o, Transform3D.IDENTITY, sm, bm)
		var k: Node3D = d.knoop
		var box := AABB(); var lm: ShaderMaterial = null
		for c in k.get_children():
			box = box.merge(c.get_aabb())
			if c is MultiMeshInstance3D:
				c.visibility_range_end = 0.0
				lm = c.material_override if c.material_override else c.multimesh.mesh.surface_get_material(0)
		var br := 2.0 * maxf(maxf(box.end.x, -box.position.x), maxf(box.end.z, -box.position.z))
		var m := maxf(box.end.y, br) * 1.03
		lm.set_shader_parameter("straal", br * 0.5)
		info.append({"m": m, "h": box.end.y}); print("boom ", s[0], " bladeren=", d.n, " hoogte=", box.end.y, " breedte=", br)
		cam.size = m
		for v in 3:
			k.rotation.y = TAU * v / 3.0
			cam.position = Vector3(0, m * 0.5, 60)
			for modus in 2:
				sm.set_shader_parameter("modus", modus); lm.set_shader_parameter("modus", modus)
				for f in 3: await process_frame
				await RenderingServer.frame_post_draw
				var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); im.fix_alpha_edges()
				if v == 0: im.save_png(S + "/uit/boom%d_%d.png" % [info.size() - 1, modus])
				im.generate_mipmaps()
				(inn if modus else ia).append(im)
		k.free()
	mats_a = Texture2DArray.new(); mats_a.create_from_images(ia)
	mats_n = Texture2DArray.new(); mats_n.create_from_images(inn)
	vp.queue_free()
func mmi(mesh: Mesh, tr: Array, kl: Array, cu: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
	mm.mesh = mesh; mm.instance_count = tr.size()
	for i in tr.size():
		mm.set_instance_transform(i, tr[i]); mm.set_instance_color(i, kl[i]); mm.set_instance_custom_data(i, cu[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1300, -5, -1300), Vector3(2600, 60, 2600)); main.add_child(mi)
	return mi
func bos() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var ns := FastNoiseLite.new(); ns.frequency = 0.012
	var vrij := []
	for n in root.find_children("Windmill*", "", true, false) + root.find_children("Pannenkoek*", "", true, false): if n is Node3D: vrij.append(n.global_position)
	var tr := []; var kl := []; var cu := []; var nt := []; var nc := []
	# [s_min, s_max, raster, hoogte_min, hoogte_max, soorten]
	for laag in [[1.5, 7.0, 3.0, 2.0, 4.5, [5]], [5.0, 14.0, 7.0, 8.0, 13.0, [4, 4, 1]], [9.0, 45.0, 6.0, 14.0, 23.0, [0, 1, 2, 2, 0, 3]], [45.0, 170.0, 9.0, 17.0, 26.0, [0, 1, 2, 3]]]:
		var r: float = laag[2]
		for i in int(2360.0 / r):
			for j in int(2360.0 / r):
				var x := -1180.0 + (i + rng.randf()) * r; var z := -1180.0 + (j + rng.randf()) * r
				var s: float = lake.land_sdf(x, z)
				if s < laag[0] or s > laag[1] or main.world_builder.site.contains(x, z, 8.0): continue
				if lake.is_beach(x, z, s) and s < 25.0: continue
				var weg := false
				for p in vrij: weg = weg or Vector2(p.x - x, p.z - z).length() < 28.0
				if weg: continue
				var so: int = laag[5][rng.randi() % laag[5].size()]
				var q: float = clampf(0.5 + ns.get_noise_2d(x, z) * 0.9 + rng.randf_range(-0.3, 0.3), 0.0, 1.0)
				var h := lerpf(laag[3], laag[4], q) * (1.12 if so == 3 else 1.0)
				var sc: float = h / info[so].h * info[so].m
				tr.append(Transform3D(Basis.from_scale(Vector3(sc * rng.randf_range(0.95, 1.25), sc, 1.0)), Vector3(x, lake.ground_h(x, z, s) - 0.1, z)))
				var g := rng.randf(); var t := rng.randf_range(0.78, 1.15)
				var c := Color(0.85, 0.95, 0.80).lerp(Color(1.10, 1.02, 0.75), rng.randf())
				if g > 0.93: c = Color(2.1, 1.0, 0.40)
				elif g > 0.76: c = Color(1.85, 1.25, 0.50)
				kl.append(Color(c.r * t, c.g * t, c.b * t)); cu.append(Color(so * 3 + rng.randi() % 3, rng.randi() % 2, 0, 0))
	var mat := ShaderMaterial.new(); mat.shader = shader("impostor.gdshader"); mat.set_shader_parameter("t_a", mats_a); mat.set_shader_parameter("t_n", mats_n)
	mmi(QuadMesh.new(), tr, kl, cu).material_override = mat
	print("kaartbomen ", tr.size())
	# riet: zelfde pol als nu, veel dichter
	var riet = root.find_child("Reeds", true, false)
	var rt := []; var rk := []; var rc := []
	if riet:
		var bron: MultiMesh = riet.multimesh
		for p in lake.lake_shore:
			for q in 5:
				var x: float = p.x + rng.randf_range(-5, 5); var z: float = p.y + rng.randf_range(-5, 5); var s: float = lake.land_sdf(x, z)
				if s < -2.5 or s > 2.5 or main.world_builder.site.contains(x, z, 8.0) or lake.is_beach(x, z, s + 8.0) or ns.get_noise_2d(x * 2.0, z * 2.0) < -0.25: continue
				var b := bron.get_instance_transform(rng.randi() % bron.instance_count)
				rt.append(Transform3D(b.basis, Vector3(x, lake.ground_h(x, z, s), z))); rk.append(bron.get_instance_color(0) if bron.use_colors else Color.WHITE); rc.append(Color())
		var rm := mmi(bron.mesh, rt, rk, rc); rm.material_override = riet.material_override
	for p in lake.lake_shore:
		if rng.randf() < 0.10:
			nt.append(Transform3D(Basis.from_scale(Vector3(rng.randf_range(50, 110), rng.randf_range(4, 9), 1)), Vector3(p.x, 0.05, p.y))); nc.append(Color.WHITE)
	var nm := ShaderMaterial.new(); nm.shader = shader("nevel.gdshader")
	mmi(QuadMesh.new(), nt, nc, nc).material_override = nm
func plaat(naam: String, xf: Transform3D) -> void:
	for f in 14:
		main.camera.global_transform = xf; main.camera.make_current()
		main.water_sys.update_water(xf.origin, main.cam_tgt, Vector2(1, 0), 0.0, 0.0, 0.0, 0.0, main.camera)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(S + "/uit/" + naam + ".png")
	print(naam, " tris=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
func _go() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 60: await process_frame
	main = current_scene; lake = main.lake
	main.set_process(false); main.set_physics_process(false)
	for c in root.find_children("*", "CanvasLayer", true, false): c.visible = false
	var beelden := {"spel": main.camera.global_transform, "midden": Transform3D(Basis.from_euler(Vector3(0.015, -PI / 2, 0)), Vector3(250, 2.4, 0))}
	# dicht bij een stuk oever zonder terrein, met de zon schuin van opzij
	var best = null; var bd := 1e9
	for p in lake.lake_shore:
		var d: float = Vector2(p.x - 450.0, p.y + 150.0).length()
		if d < bd: bd = d; best = p
	var gr: Vector2 = lake.land_grad(best.x, best.y).normalized()
	var oog := Vector3(best.x - gr.x * 75.0, 2.2, best.y - gr.y * 75.0)
	beelden["oever"] = Transform3D(Basis.IDENTITY, oog).looking_at(Vector3(best.x, 6.0, best.y) + Vector3(-gr.y, 0, gr.x) * 45.0, Vector3.UP)
	print("boot ", main.cam_tgt, " oever ", best, " cam ", beelden["spel"])
	for k in beelden: await plaat(k + "_voor", beelden[k])
	await bak(root.find_child("TerreinMaasgroep", true, false).mats.ruis)
	for pat in ["Kronen*", "Stammen*", "Villas*", "Flats*"]:
		for n in root.find_children(pat, "", true, false): n.visible = false
	bos()
	var env: Environment = root.find_children("*", "WorldEnvironment", true, false)[0].environment
	env.fog_density = 0.00062; env.fog_aerial_perspective = 0.75; env.adjustment_saturation = 1.12
	for m in [main.water_sys.mat_inner, main.water_sys.mat_outer]: m.set_shader_parameter("u_fog_density", 0.00045)
	var TG = load("res://scripts/world/terrein/terrein_groen.gd"); var TM = load("res://scripts/world/terrein/terrein_materialen.gd")
	var lb := ShaderMaterial.new(); lb.shader = load("res://shaders/terrein/blad.gdshader")
	lb.set_shader_parameter("t_blad", TM.tex("blad.png")); lb.set_shader_parameter("t_ruis", root.find_child("TerreinMaasgroep", true, false).mats.ruis); lb.set_shader_parameter("tint", Vector3(3.2, 1.7, 0.5))
	var rg := RandomNumberGenerator.new(); rg.seed = 8
	var lt := []; var lc := []
	for i in 70:
		var d := rg.randf_range(3.0, 16.0)
		var b := Basis.from_euler(Vector3(rg.randf() * TAU, rg.randf() * TAU, rg.randf() * TAU)).scaled(Vector3.ONE * rg.randf_range(0.07, 0.13))
		lt.append(Transform3D(b, beelden["oever"] * Vector3(rg.randf_range(-0.9, 0.9) * d, rg.randf_range(-0.12, 0.5) * d, -d))); lc.append(Color(rg.randf(), rg.randf(), 0, 0))
	TG.veel(main, TG._blad_simpel(), lb, lt, lc, false)
	for k in beelden: await plaat(k + "_na", beelden[k])
	quit()
