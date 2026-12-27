extends "basis.gd"
# De bodem met de luchtfoto, en de bomen.

func grond() -> void:
	var naar := Transform3D.IDENTITY
	var b := Bak.new()
	var foto: StandardMaterial3D = null
	var fijn: Image = null
	var grof: Image = null
	for n: MeshInstance3D in v._shore.find_children("*", "MeshInstance3D", true, false):
		var pad := str(v._shore.get_path_to(n))
		if not pad.contains("Ground") or pad.contains("Far") or n.mesh == null: continue
		var bg := n.visibility_range_begin; var eind := n.visibility_range_end
		if not (bg == 260 or (bg == 0 and (eind == 0 or eind == 900))): continue
		var mt: ShaderMaterial = n.material_override if n.material_override else n.get_active_material(0)
		var hoek = mt.get_shader_parameter("u_hoek"); var maat = mt.get_shader_parameter("u_maat")
		if fijn == null:
			fijn = mt.get_shader_parameter("t_fijn").get_image()
			grof = mt.get_shader_parameter("t_grof").get_image()
			print("hoogtekaart ", fijn.get_size(), " ", grof.get_size(), " ", fijn.get_format())
		if foto == null:
			print("grond u_hoek=", hoek, " u_maat=", maat)
			var t: Texture2D = mt.get_shader_parameter("t_kleur")
			var im := t.get_image().duplicate() as Image
			if im.is_compressed(): im.decompress()
			im.clear_mipmaps(); im.convert(Image.FORMAT_RGB8)
			if im.get_width() > 4096: im.resize(4096, 4096)
			foto = beeldmat("grond", ImageTexture.create_from_image(im), 0.95)
		if hoek == null: hoek = Vector2(-1200, -1200)      # wat in de shader staat
		if maat == null: maat = 2400.0
		var xf := naar * n.global_transform
		for s in n.mesh.get_surface_count():
			var a := n.mesh.surface_get_arrays(s)
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var U := PackedVector2Array(); U.resize(V.size())
			for i in V.size():
				var w: Vector3 = n.global_transform * V[i]
				# de hoogte zit in het spel in de shader; y = -1 is de rok langs de rand van een tegel
				if not mt.get_shader_parameter("u_strook"):
					var p := Vector2(w.x, w.z)
					var h := _lees(fijn, (p + Vector2(1200, 1200)) / 2.0) if maxf(absf(p.x), absf(p.y)) < 1199.9 else _lees(grof, (p + Vector2(2000, 2000)) / 10.0)
					V[i] = n.global_transform.affine_inverse() * Vector3(w.x, h + minf(V[i].y, 0.0) * 1.5, w.z)
				U[i] = ((Vector2(w.x, w.z) - (hoek as Vector2)) / float(maat)).clamp(Vector2(.001, .001), Vector2(.999, .999))
			a[Mesh.ARRAY_VERTEX] = V
			if v.lake.route != null: a[Mesh.ARRAY_INDEX] = _zonder_route(a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(V.size())), n.global_transform * V)
			if a[Mesh.ARRAY_INDEX] == null or not a[Mesh.ARRAY_INDEX].is_empty(): erbij(b, foto, a, xf, U)
	bewaar(b, "grond")

## Ten westen van de plas heeft de vaarroute zijn eigen grond (route.gd). De grove grond van de plas moet daar weg, anders ligt er land over het water.
func _zonder_route(I: PackedInt32Array, W: PackedVector3Array) -> PackedInt32Array:
	var uit := PackedInt32Array()
	for t in range(0, I.size() - 2, 3):
		if (W[I[t]].x + W[I[t + 1]].x + W[I[t + 2]].x) / 3.0 > Vaarroute.RAND_X: uit.append_array(I.slice(t, t + 3))
	return uit

func _lees(im: Image, p: Vector2) -> float:
	var g := im.get_size() - Vector2i.ONE
	p = p.clamp(Vector2.ZERO, Vector2(g) - Vector2(0.001, 0.001))
	var i := Vector2i(p.floor())
	var f := p - Vector2(i)
	return lerpf(lerpf(im.get_pixel(i.x, i.y).r, im.get_pixel(i.x + 1, i.y).r, f.x), lerpf(im.get_pixel(i.x, i.y + 1).r, im.get_pixel(i.x + 1, i.y + 1).r, f.x), f.y)

## modellen: ook de bomen zelf ophalen, en niet alleen waar ze staan.
func bomen(modellen := true) -> void:
	var bos: Bos = v._shore.bos
	var namen: Array = Bos.SOORTEN.keys()
	for i in (namen.size() if modellen else 0):
		var na: String = namen[i]
		var tint: Vector3 = Bos.SOORTEN[na]
		var me: Mesh = load(Bos.MAP + "modellen/%s_1.res" % na)
		var b := Bak.new()
		var st := beeldmat("schors_" + na, los(load(Bos.MAP + "modellen/%s_schors.jpg" % na)), 0.95)
		st.normal_enabled = true
		st.normal_texture = los(load(Bos.MAP + "modellen/%s_schors_n.jpg" % na))
		var bl := beeldmat("blad_" + na, los(load(Bos.MAP + "modellen/%s_blad.webp" % na)), 0.62)
		bl.albedo_color = Color(minf(tint.x * .85, 1), minf(tint.y * .85, 1), minf(tint.z * .85, 1)).linear_to_srgb()
		bl.albedo_texture.get_image().save_png(UIT + "blad_" + na + ".png")
		data.get_or_add("bladtint", {})[na] = [tint.x * .85, tint.y * .85, tint.z * .85]
		bl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		bl.alpha_scissor_threshold = 0.45
		bl.cull_mode = BaseMaterial3D.CULL_DISABLED
		for s in mini(2, me.get_surface_count()):
			var a := me.surface_get_arrays(s)
			erbij(b, [st, bl][s], a, Transform3D.IDENTITY, a[Mesh.ARRAY_TEX_UV])
		bewaar(b, "boom_" + na)
	var uit := []
	var tel := 0
	for k in bos.bomen:
		for t: Array in bos.bomen[k]:
			var p: Vector3 = t[0]
			tel += 1
			# van het water af zie je alleen de voorste rijen
			var d: float = v.lake.land_sdf(p.x, p.z)
			if d > 90.0: continue
			uit.append([t[1], snappedf(p.x, .01), snappedf(p.y, .01), snappedf(p.z, .01), snappedf(t[2], .001), snappedf(t[2] * t[3], .001), snappedf(t[4] * 360.0, .1)])
	print("bomen ", tel, ", langs het water ", uit.size())
	data["bomen"] = uit
	data["boomsoorten"] = namen
