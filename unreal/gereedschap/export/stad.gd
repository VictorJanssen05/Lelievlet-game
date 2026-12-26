extends "basis.gd"
# Huizen, straten en de skyline.

func stad(pal) -> void:
	var naar := Transform3D.IDENTITY
	var vakken := {}      # vier kwadranten, dan blijft elk bestand onder de grens van GitHub
	var tel := {}
	for n: GeometryInstance3D in v._shore.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree(): continue
		var pad := str(v._shore.get_path_to(n))
		if pad.contains("Ground") or pad.contains("Bos") or pad.contains("Sier") or pad.contains("Rand"): continue
		var me: Mesh = null
		var plekken: Array[Transform3D] = []
		var kl := []
		if n is MeshInstance3D and n.mesh: me = n.mesh; plekken = [naar * n.global_transform]; kl = [Color.WHITE]
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
			me = n.multimesh.mesh
			for i in n.multimesh.instance_count:
				plekken.append(naar * n.global_transform * n.multimesh.get_instance_transform(i))
				kl.append(n.multimesh.get_instance_color(i) if n.multimesh.use_colors else Color.WHITE)
		if me == null: continue
		var midden: Vector3 = naar * n.global_transform * n.get_aabb().get_center()
		if n.visibility_range_begin > 0.0 or Vector2(midden.x, midden.z).length() > 7000.0: continue      # het grove model voor in de verte
		var vak := ("n" if midden.z < 0.0 else "z") + ("o" if midden.x > 0.0 else "w")
		if not vakken.has(vak): vakken[vak] = Bak.new()
		var b: Bak = vakken[vak]
		for s in me.get_surface_count():
			var pt: int = me.surface_get_primitive_type(s) if me is ArrayMesh else int(RenderingServer.mesh_get_surface(me.get_rid(), s)["primitive"])
			if pt < 3: continue
			var a := me.surface_get_arrays(s)
			var mt = n.material_override
			if mt == null: mt = n.get_active_material(s) if n is MeshInstance3D else me.surface_get_material(s)
			var naam: String = mt.shader.resource_path.get_file() if mt is ShaderMaterial else "std"
			tel[naam] = tel.get(naam, 0) + plekken.size()
			if naam == "gevel.gdshader": gevel(b, a, plekken[0], pal); continue
			if naam in ["streep.gdshader", "raam.gdshader", "water.gdshader"]: continue
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var K = a[Mesh.ARRAY_COLOR]
			for i in plekken.size():
				var U := PackedVector2Array(); U.resize(V.size())
				var basis_kl: Color = kl[i]
				if mt is StandardMaterial3D: basis_kl *= mt.albedo_color
				if naam == "riet.gdshader": basis_kl = Color(.47, .43, .37)
				if naam == "tui.gdshader": basis_kl = Color(.9, .92, .94)
				if K == null: 
					U.fill(palet_uv(basis_kl))
				else:
					for j in V.size(): U[j] = palet_uv(K[j] * basis_kl)
				erbij(b, pal, a, plekken[i], U)
	print("stad ", tel)
	for vak in vakken: bewaar(vakken[vak], "stad_" + vak)

func gevel(b: Bak, a: Array, xf: Transform3D, pal) -> void:
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var M: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var C0 = a[Mesh.ARRAY_CUSTOM0]
	var C1 = a[Mesh.ARRAY_CUSTOM1]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(V.size()))
	for t in range(0, I.size(), 3):
		var i0 := I[t]
		var kl := Color(C0[i0 * 4] / 255.0, C0[i0 * 4 + 1] / 255.0, C0[i0 * 4 + 2] / 255.0)
		var dak: bool = C0[i0 * 4 + 3] > 127
		var stijl := int(C1[i0 * 4 + 2] / 16) if C1 != null and C1.size() > 0 else 7
		var bew: float = C1[i0 * 4 + 3] / 255.0 if C1 != null and C1.size() > 0 else 1.0
		var br: float = M[i0].x; var goot: float = M[i0].y
		var m = pal
		var vb := 1.0; var vh := 1.0
		if not dak and bew > 0.7 and br > 1.7 and goot > 2.0 and stijl < 8:
			var lagen := maxf(1.0, floorf(goot / (3.2 if stijl == 0 else 2.85) + 0.35))
			vh = goot / lagen
			var mx: float = [1.75, 2.7, 2.4, 2.9, 3.1, 1.6, 1.6, 1.6][stijl]
			vb = (br - 0.4) / maxf(1.0, floorf((br - 0.5) / mx + 0.3))
			m = tegel(stijl, kl)
		var d := b.deel(m)
		var k0: int = d[0].size()
		for q in 3:
			var i := I[t + q]
			d[0].append(xf * V[i]); d[1].append(xf.basis * N[i])
			d[2].append(palet_uv(kl * (0.8 if dak else 0.95)) if m == pal else Vector2((U[i].x - 0.2) / vb, -U[i].y / vh) * 0.25)
			d[3].append(k0 + q)

# gevel: een tegel van 4x4 ramen per stijl en kleur
func tegel(stijl: int, kl: Color) -> StandardMaterial3D:
	var k := "g%d_%d_%d_%d" % [stijl, roundi(kl.r * 9), roundi(kl.g * 9), roundi(kl.b * 9)]
	if mat_cache.has(k): return mat_cache[k]
	kl = Color(roundi(kl.r * 9) / 9.0, roundi(kl.g * 9) / 9.0, roundi(kl.b * 9) / 9.0)
	var S := 64
	var im := Image.create(S * 4, S * 4, false, Image.FORMAT_RGB8)
	var orm := Image.create(S * 4, S * 4, false, Image.FORMAT_RGB8)
	im.fill(kl); orm.fill(Color(1, 0.88, 0))
	var mv: Array = [[.58, .61, .19], [.76, .51, .30], [.6, .47, .32], [.69, .75, .09], [.74, .53, .30], [.88, .84, .08], [.88, .84, .08], [.9, .85, .08]][stijl]
	var lijst := Color(.25, .27, .28) if stijl == 7 else Color(.8, .79, .76)
	for i in 16:
		var p := Vector2i(i % 4, i / 4) * S
		var w := int(mv[0] * S); var h := int(mv[1] * S)
		var r := Rect2i(p.x + (S - w) / 2, p.y + S - int(mv[2] * S) - h, w, h)
		im.fill_rect(r, lijst)
		var g := r.grow(-3 if stijl != 7 else -1)
		var x := fmod(i * 0.618, 1.0)
		im.fill_rect(g, Color(.14, .15, .16) if x < 0.6 else Color(.36, .35, .32))
		orm.fill_rect(g, Color(1, 0.12, 0))
		if stijl != 0 and stijl < 5: im.fill_rect(Rect2i(g.position + Vector2i(g.size.x * (3 if x < .5 else 7) / 10, 0), Vector2i(2, g.size.y)), lijst)
	im.generate_mipmaps()
	im.clear_mipmaps()
	var m := beeldmat("gevel_" + k, ImageTexture.create_from_image(im), 1.0)
	m.roughness_texture = ImageTexture.create_from_image(orm)
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat_cache[k] = m
	return m
