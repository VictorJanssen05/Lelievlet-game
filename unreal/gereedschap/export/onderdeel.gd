extends "basis.gd"
# Een los model uit het spel met zijn materialen in een Bak doen (vlet en haven).

func erin(b: Bak, n: MeshInstance3D, naar: Transform3D, pal) -> void:
	if not n.is_visible_in_tree() or n.name == "Laag" or n.name == "ZeilSchaduw" or n.mesh == null: return
	if n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return
	var me: Mesh = n.mesh
	if n.skin != null and n.get_node_or_null(n.skeleton) is Skeleton3D: me = n.bake_mesh_from_current_skeleton_pose()
	var xf := naar * n.global_transform
	for s in me.get_surface_count():
		var pt: int = me.surface_get_primitive_type(s) if me is ArrayMesh else int(RenderingServer.mesh_get_surface(me.get_rid(), s)["primitive"])
		if pt < 3: continue
		var a := me.surface_get_arrays(s)
		var mt = n.material_override if n.material_override else n.get_active_material(s)
		if mt == null: continue
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if pt == Mesh.PRIMITIVE_TRIANGLE_STRIP:
			var J := PackedInt32Array()
			for t in V.size() - 2: J.append_array([t, t + 1, t + 2] if t % 2 == 0 else [t + 1, t, t + 2])
			a[Mesh.ARRAY_INDEX] = J
		var U := PackedVector2Array()
		if a[Mesh.ARRAY_TEX_UV] != null: U = a[Mesh.ARRAY_TEX_UV]
		var K = a[Mesh.ARRAY_COLOR]
		var uitm
		if mt is ShaderMaterial:
			match mt.shader.resource_path.get_file():
				"casco.gdshader":
					# kleur per hoogte: een smalle verfstrook als plaatje
					var h: float = _p(mt, "u_hoogte", 0.0)
					var anti: float = _p(mt, "u_anti", 0.019)
					U = PackedVector2Array(); U.resize(V.size())
					for i in V.size(): U[i] = Vector2(0.5, clampf(1.0 - (V[i].y + h + 1.0) / 2.5, 0.002, 0.998))
					if not mat_cache.has(mt):
						var im := Image.create(8, 1024, false, Image.FORMAT_RGB8)
						for y in 1024:
							var hh := (1.0 - (y + 0.5) / 1024.0) * 2.5 - 1.0
							im.fill_rect(Rect2i(0, y, 8, 1), _p(mt, "u_kleur", Color(.36, .045, .075)) if hh > anti else _p(mt, "u_anti_kleur", Color(.015, .018, .028)))
						mat_cache[mt] = beeldmat("lak_%d" % mat_cache.size(), ImageTexture.create_from_image(im), 0.3)
					uitm = mat_cache[mt]
				"lijn.gdshader": uitm = vlak("lijn", _p(mt, "u_kleur", Color(.95, .94, .91)), 0.7)
				"romp_naam.gdshader", "whaly_logo.gdshader":
					if not mat_cache.has(mt):
						var im: Image = los(mt.get_shader_parameter("u_letters")).get_image().duplicate()
						im.convert(Image.FORMAT_RGBA8)
						var kl: Color = _p(mt, "u_kleur", Color(.98, .72, .08))
						for y in im.get_height():
							for x in im.get_width():
								im.set_pixel(x, y, Color(kl.r, kl.g, kl.b, im.get_pixel(x, y).r))
						var nm := beeldmat("naam", ImageTexture.create_from_image(im), 0.35)
						nm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
						nm.alpha_scissor_threshold = 0.45
						mat_cache[mt] = nm
					uitm = mat_cache[mt]
					# alleen driehoeken met letters: buiten 0..1 zou het plaatje zich herhalen
					var I0: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(V.size()))
					var I1 := PackedInt32Array()
					for t in range(0, I0.size(), 3):
						var ok := true
						for q in 3:
							var u: Vector2 = U[I0[t + q]]
							if u.x < 0 or u.x > 1 or u.y < 0 or u.y > 1: ok = false
						if ok: I1.append_array(I0.slice(t, t + 3))
					a[Mesh.ARRAY_INDEX] = I1
				"kunststof.gdshader": uitm = vlak("kunststof", _p(mt, "u_kleur", Color(.8, .2, .1)), _p(mt, "u_ruwheid", 0.45))
				"aluminium.gdshader":      # geverfd aluminium, of kaal
					var verf: float = _p(mt, "u_verf", 0.0)
					uitm = vlak("alu", _p(mt, "u_kleur", Color(.38, .40, .43)).lerp(_p(mt, "u_verf_kleur", Color.WHITE), verf), lerpf(0.42, 0.6, verf), 0.75 * (1.0 - verf))
				"antislip.gdshader": uitm = vlak("antislip", _p(mt, "u_kleur", Color(.45, .45, .43)), 0.9)
				_: uitm = vlak("rest", Color(.5, .5, .5), 0.6); print("onbekend ", mt.shader.resource_path)
		elif mt is StandardMaterial3D:
			uitm = std(mt)
			if mt.vertex_color_use_as_albedo and K != null:
				U = PackedVector2Array(); U.resize(V.size())
				for i in V.size(): U[i] = palet_uv(K[i] * mt.albedo_color)
				uitm = pal
			elif mt.uv1_triplanar and not U.is_empty(): pass
			if mt.uv1_triplanar:      # Unreal kent dat niet uit een glb: plat projecteren
				U = PackedVector2Array(); U.resize(V.size())
				var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				var sc: Vector3 = mt.uv1_scale
				for i in V.size():
					var q := N[i].abs()
					U[i] = Vector2(V[i].x * sc.x, V[i].z * sc.z) if q.y > q.x and q.y > q.z else (Vector2(V[i].x * sc.x, -V[i].y * sc.y) if q.z > q.x else Vector2(V[i].z * sc.z, -V[i].y * sc.y))
			elif uitm != pal and mt.uv1_scale != Vector3.ONE and not U.is_empty():
				var sc2: Vector3 = mt.uv1_scale
				for i in U.size(): U[i] = Vector2(U[i].x * sc2.x + mt.uv1_offset.x, U[i].y * sc2.y + mt.uv1_offset.y)
			uitm.uv1_scale = Vector3.ONE; uitm.uv1_offset = Vector3.ZERO; uitm.uv1_triplanar = false
		else: continue
		erbij(b, uitm, a, xf, U)

func _p(m: ShaderMaterial, k: String, std_):
	var w = m.get_shader_parameter(k)
	if w is Vector3 and std_ is Color: return Color(w.x, w.y, w.z)
	return std_ if w == null else w
