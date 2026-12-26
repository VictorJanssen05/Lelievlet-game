extends SceneTree
# godot --path . --resolution 320x180 --script res://unreal/gereedschap/export.gd -- --kwaliteit=hoog
# Haalt een stilstaand moment van het menubeeld uit het spel: glb's + scene.json voor Unreal.
const UIT := "res://unreal/LelievletUnreal/Bron/"
var v
var o: Vector3            # nulpunt van het pakket (de boot, waterlijn)
var palet := {}           # kleur (4 bit per kanaal) -> plek
var palet_img: Image
var tex_cache := {}
var mat_cache := {}

func _initialize():
	seed(95)
	Rekendraad.gebruik = false
	_go.call_deferred()

# ---------------------------------------------------------------- materialen
func los(t) -> ImageTexture:
	if t == null: return null
	if tex_cache.has(t): return tex_cache[t]
	var im: Image = t.get_image()
	if im == null: return null
	im = im.duplicate()
	if im.is_compressed(): im.decompress()
	if im.has_mipmaps(): im.clear_mipmaps()
	if im.get_format() != Image.FORMAT_RGBA8: im.convert(Image.FORMAT_RGBA8 if im.detect_alpha() else Image.FORMAT_RGB8)
	if im.get_width() > 2048: im.resize(2048, 2048 * im.get_height() / im.get_width())
	var r := ImageTexture.create_from_image(im)
	tex_cache[t] = r
	return r

func vlak(naam: String, kleur: Color, ruw: float, metaal := 0.0) -> StandardMaterial3D:
	var k := naam + str(kleur) + str(ruw)
	if mat_cache.has(k): return mat_cache[k]
	var m := StandardMaterial3D.new()
	m.resource_name = "%s_%d" % [naam, mat_cache.size()]
	m.albedo_color = kleur
	m.roughness = ruw
	m.metallic = metaal
	mat_cache[k] = m
	return m

func beeldmat(naam: String, t: Texture2D, ruw: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = naam
	m.albedo_texture = t
	m.roughness = ruw
	return m

func std(m: StandardMaterial3D) -> StandardMaterial3D:
	if mat_cache.has(m): return mat_cache[m]
	var r := StandardMaterial3D.new()
	var n := m.resource_path.get_file().get_basename()
	r.resource_name = "%s_%d" % [n if n != "" and not n.contains("::") else "mat", mat_cache.size()]
	r.albedo_color = m.albedo_color
	r.albedo_texture = los(m.albedo_texture)
	r.roughness = m.roughness
	r.metallic = m.metallic
	r.roughness_texture = los(m.roughness_texture)
	r.roughness_texture_channel = m.roughness_texture_channel
	r.metallic_texture = los(m.metallic_texture)
	r.metallic_texture_channel = m.metallic_texture_channel
	if m.normal_enabled and m.normal_texture:
		r.normal_enabled = true
		r.normal_texture = los(m.normal_texture)
		r.normal_scale = m.normal_scale
	r.uv1_scale = m.uv1_scale
	r.uv1_offset = m.uv1_offset
	r.uv1_triplanar = m.uv1_triplanar
	if m.transparency != 0:
		r.transparency = m.transparency
		r.alpha_scissor_threshold = m.alpha_scissor_threshold
	r.cull_mode = m.cull_mode
	r.emission_enabled = m.emission_enabled
	r.emission = m.emission
	r.emission_energy_multiplier = m.emission_energy_multiplier
	mat_cache[m] = r
	return r

# ---------------------------------------------------------------- geometrie verzamelen
class Bak:
	var delen := {}     # materiaal -> [verts, normals, uvs, idx]
	func deel(m) -> Array:
		if not delen.has(m): delen[m] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array()]
		return delen[m]

func erbij(b: Bak, m, arr: Array, xf: Transform3D, uvs: PackedVector2Array) -> void:
	var d := b.deel(m)
	var basis0: int = d[0].size()
	var V: PackedVector3Array = xf * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	d[0].append_array(V)
	var nb := xf.basis.inverse().transposed()
	var N := PackedVector3Array()
	N.resize(V.size())
	var Nin = arr[Mesh.ARRAY_NORMAL]
	for i in V.size(): N[i] = (nb * Nin[i]).normalized() if Nin != null else Vector3.UP
	d[1].append_array(N)
	if uvs.size() != V.size(): uvs.resize(V.size())
	d[2].append_array(uvs)
	var I = arr[Mesh.ARRAY_INDEX]
	if I == null or I.is_empty():
		I = PackedInt32Array(range(V.size()))
	var om := xf.basis.determinant() < 0.0
	var J := PackedInt32Array()
	J.resize(I.size())
	for t in range(0, I.size() - 2, 3):
		J[t] = I[t] + basis0
		J[t + 1] = I[t + (2 if om else 1)] + basis0
		J[t + 2] = I[t + (1 if om else 2)] + basis0
	d[3].append_array(J)

func bewaar(b: Bak, naam: String) -> void:
	# hooguit 60 materialen per bestand
	var nr := 0
	var stuk := Bak.new()
	var namen := []
	for m in b.delen:
		if b.delen[m][3].is_empty(): continue
		stuk.delen[m] = b.delen[m]
		if stuk.delen.size() == 60:
			namen.append("%s_%d" % [naam, nr]); _bewaar(stuk, namen[-1]); nr += 1; stuk = Bak.new()
	if not stuk.delen.is_empty():
		namen.append(naam if nr == 0 else "%s_%d" % [naam, nr]); _bewaar(stuk, namen[-1])
	if not data.has("bestanden"): data["bestanden"] = {}
	data["bestanden"][naam] = namen

func _bewaar(b: Bak, naam: String) -> void:
	var am := ArrayMesh.new()
	var tri := 0
	for m in b.delen:
		var d: Array = b.delen[m]
		if d[3].is_empty(): continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = d[0]; a[Mesh.ARRAY_NORMAL] = d[1]; a[Mesh.ARRAY_TEX_UV] = d[2]; a[Mesh.ARRAY_INDEX] = d[3]
		if naam.begins_with("stad"):      # gelijke hoekpunten samenvoegen
			var st := SurfaceTool.new()
			var los_ := ArrayMesh.new()
			a[Mesh.ARRAY_VERTEX] = _uit(d[0], d[3]); a[Mesh.ARRAY_NORMAL] = _uit(d[1], d[3]); a[Mesh.ARRAY_TEX_UV] = _uit(d[2], d[3]); a[Mesh.ARRAY_INDEX] = null
			los_.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			st.create_from(los_, 0)
			st.index()
			a = st.commit_to_arrays()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		am.surface_set_material(am.get_surface_count() - 1, m)
		tri += d[3].size() / 3
		var mx := 0
		for q in d[3]: mx = maxi(mx, q)
		if mx >= d[0].size() or d[0].size() != d[2].size() or d[0].size() != d[1].size(): print("MIS ", m.resource_name, " ", mx, " ", d[0].size(), " ", d[1].size(), " ", d[2].size())
	am.resource_name = naam
	var r := Node3D.new(); r.name = naam
	var mi := MeshInstance3D.new(); mi.name = naam; mi.mesh = am
	r.add_child(mi); mi.owner = r
	var g := GLTFDocument.new()
	var s := GLTFState.new()
	var e := g.append_from_scene(r, s)
	if e == OK: e = g.write_to_filesystem(s, UIT + naam + ".glb")
	print(naam, " fout=", e, " driehoeken=", tri, " materialen=", am.get_surface_count(), " doos=", am.get_aabb())
	r.free()

func _uit(w, i: PackedInt32Array):
	var r = w.duplicate()
	r.resize(i.size())
	for q in i.size(): r[q] = w[i[q]]
	return r

func palet_uv(c: Color) -> Vector2:
	var i := Vector3i((Vector3(c.r, c.g, c.b) * 15.0).round().clamp(Vector3.ZERO, Vector3.ONE * 15))
	var n := i.x + i.y * 16 + i.z * 256
	return Vector2((n % 64) + 0.5, (n / 64) + 0.5) / 64.0

func maak_palet() -> StandardMaterial3D:
	palet_img = Image.create(64, 64, false, Image.FORMAT_RGB8)
	for n in 4096: palet_img.set_pixel(n % 64, n / 64, Color((n % 16) / 15.0, ((n / 16) % 16) / 15.0, (n / 256) / 15.0))
	var m := beeldmat("palet", ImageTexture.create_from_image(palet_img), 0.8)
	return m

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

# ---------------------------------------------------------------- hoofdloop
func _go():
	var L = load("res://scripts/ui/laadscherm.gd")
	L.actief = false
	var laden = L.new()
	root.add_child(laden)
	v = load("res://scripts/ui/menu_vaart.gd").new()
	root.add_child(v)
	await v.bouw(laden)
	laden.queue_free()
	RenderingServer.render_loop_enabled = false
	for i in 360: v.advance(1.0 / 30.0)
	print("klaar met laden ", Time.get_ticks_msec())
	await process_frame
	o = Vector3(v.phys.pos.x, 0, v.phys.pos.z)
	var naar := Transform3D(Basis.IDENTITY, -o)
	var cam: Transform3D = naar * v.camera.global_transform
	var kijk := -cam.basis.z
	var pal := maak_palet()
	boot(naar, pal)
	stad(naar, cam, kijk, pal)
	grond(naar)
	bomen(naar, cam, kijk)
	water()
	ijk()
	var g := []
	var hstp: Vector2 = v.lake.golf_at(o.x, o.z)
	var rij := clampf((hstp.y - v.env.spec_tp.x) / (v.env.spec_tp.y - v.env.spec_tp.x), 0, 1) * (GolfVeld.TP_N - 1)
	var tab: PackedFloat32Array = v.env.spec_tab
	var B: int = GolfVeld.RIJ
	var steil: float = tab[int(rij) * B + B - 4]
	for c in v.env._s_k.size():
		var i: int = c / (v.env._s_k.size() / GolfVeld.NF)
		var a: float = lerpf(tab[int(rij) * B + i], tab[mini(int(rij) + 1, GolfVeld.TP_N - 1) * B + i], fmod(rij, 1.0)) * hstp.x
		g.append([v.env._s_kx[c], v.env._s_kz[c], v.env._s_w[c], v.env._s_ph[c] + v.env._s_kx[c] * o.x + v.env._s_kz[c] * o.z - v.env._s_w[c] * v.env.sim_time, a, v.env._s_ux[c], v.env._s_uz[c]])
	var rim := []
	for r: Vector4 in GolfVeld.rimpels(v.env.wind_base_from): rim.append([r.x, r.y, r.z, r.w])
	var zon: Vector3 = v.light.direction
	data["camera"] = {"plek": arr3(cam.origin), "kijk": arr3(kijk), "omhoog": arr3(cam.basis.y), "fov_v": v.camera.fov}
	data["zon"] = arr3(zon)
	data["golven"] = g
	data["lam"] = minf(1.0, 0.95 / maxf(hstp.x * steil, 1e-4))
	data["hs_tp"] = [hstp.x, hstp.y]
	data["rimpels"] = rim
	var f := FileAccess.open(UIT + "scene.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	print("klaar ", Time.get_ticks_msec(), " hs/tp ", hstp)
	quit()

var data := {}
func arr3(p: Vector3) -> Array: return [p.x, p.y, p.z]

func boot(naar: Transform3D, pal) -> void:
	var b := Bak.new()
	var voor := Bak.new()
	var rug := Bak.new()
	var oog: Vector3 = naar * v.camera.global_position
	var grp: Node3D = v.boat.group
	for n: MeshInstance3D in grp.find_children("*", "MeshInstance3D", true, false):
		if not n.is_visible_in_tree() or n.name == "Laag" or n.name == "ZeilSchaduw" or n.mesh == null: continue
		if n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var me: Mesh = n.mesh
		if n.skin != null and n.get_node_or_null(n.skeleton) is Skeleton3D:
			me = n.bake_mesh_from_current_skeleton_pose()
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
					"zeil.gdshader":
						if not mat_cache.has(mt):
							mat_cache[mt] = beeldmat("zeil_%d" % mat_cache.size(), los(mt.get_shader_parameter("u_albedo")), 0.62)
						uitm = mat_cache[mt]
					"lijn.gdshader": uitm = vlak("lijn", _p(mt, "u_kleur", Color(.95, .94, .91)), 0.7)
					"romp_naam.gdshader":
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
			var doel := b
			if mt is ShaderMaterial and mt.shader.resource_path.get_file() == "zeil.gdshader":
				var som := 0.0
				for i in V.size(): som += (xf.basis * a[Mesh.ARRAY_NORMAL][i]).dot(oog - xf * V[i])
				doel = voor if som > 0.0 else rug
				uitm.albedo_texture.get_image().save_png(UIT + uitm.resource_name + ".png")
			erbij(doel, uitm, a, xf, U)
		if n.name == "vhull": waterlijn(n, naar)
	bewaar(b, "boot")
	bewaar(voor, "zeilvoor")
	bewaar(rug, "zeilrug")

func _p(m: ShaderMaterial, k: String, std_):
	var w = m.get_shader_parameter(k)
	if w is Vector3 and std_ is Color: return Color(w.x, w.y, w.z)
	return std_ if w == null else w

# halve breedte van de romp op de waterlijn, zodat het water niet door de boot heen komt
func waterlijn(n: MeshInstance3D, naar: Transform3D) -> void:
	var xf := naar * n.global_transform
	# snijd de romp net onder de waterlijn door; hoger is hij breder en dan komt er een gat naast de boot
	var naar_boot := xf.affine_inverse()
	var punten := PackedVector3Array()
	for s in n.mesh.get_surface_count():
		var a := n.mesh.surface_get_arrays(s)
		var V: PackedVector3Array = xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, I.size(), 3):
			for q in 3:
				var p := V[I[t + q]]
				var r := V[I[t + (q + 1) % 3]]
				if (p.y < -0.04) != (r.y < -0.04):
					punten.append(naar_boot * p.lerp(r, (-0.04 - p.y) / (r.y - p.y)))
	var xmin := 1e9; var xmax := -1e9
	for p in punten: xmin = minf(xmin, p.x); xmax = maxf(xmax, p.x)
	var hb := []; hb.resize(24); hb.fill(0.0)
	for p in punten:
		var i := clampi(int((p.x - xmin) / (xmax - xmin) * 24), 0, 23)
		hb[i] = maxf(hb[i], absf(p.z))
	var ex := xf.basis.x.normalized()
	data["romp"] = {"plek": arr3(xf.origin), "voor": arr3(ex), "xmin": xmin, "xmax": xmax, "half": hb}
	print("waterlijn ", data["romp"])

func stad(naar: Transform3D, cam: Transform3D, kijk: Vector3, pal) -> void:
	var b := Bak.new()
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
		var ri := midden - cam.origin
		ri.y = 0
		if ri.length() > 6000 or (ri.normalized().dot(Vector3(kijk.x, 0, kijk.z).normalized()) < 0.35 and ri.length() > 60): continue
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
	bewaar(b, "stad")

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

func grond(naar: Transform3D) -> void:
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
		if hoek == null: hoek = RenderingServer.shader_get_parameter_default(mt.shader.get_rid(), "u_hoek")
		if maat == null: maat = RenderingServer.shader_get_parameter_default(mt.shader.get_rid(), "u_maat")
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
			erbij(b, foto, a, xf, U)
	bewaar(b, "grond")

func _lees(im: Image, p: Vector2) -> float:
	var g := im.get_size() - Vector2i.ONE
	p = p.clamp(Vector2.ZERO, Vector2(g) - Vector2(0.001, 0.001))
	var i := Vector2i(p.floor())
	var f := p - Vector2(i)
	return lerpf(lerpf(im.get_pixel(i.x, i.y).r, im.get_pixel(i.x + 1, i.y).r, f.x), lerpf(im.get_pixel(i.x, i.y + 1).r, im.get_pixel(i.x + 1, i.y + 1).r, f.x), f.y)

func bomen(naar: Transform3D, cam: Transform3D, kijk: Vector3) -> void:
	var bos: Bos = v._shore.bos
	var namen: Array = Bos.SOORTEN.keys()
	for i in namen.size():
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
	var kr := Vector2(kijk.x, kijk.z).normalized()
	for k in bos.bomen:
		for t: Array in bos.bomen[k]:
			var p: Vector3 = naar * (t[0] as Vector3)
			var r := Vector2(p.x - cam.origin.x, p.z - cam.origin.z)
			var d := r.length()
			if d > 1300 or r.normalized().dot(kr) < cos(deg_to_rad(36)): continue
			uit.append([snappedf(d, 0.1), t[1], snappedf(p.x, .01), snappedf(p.y, .01), snappedf(p.z, .01), snappedf(t[2], .001), snappedf(t[2] * t[3], .001), snappedf(t[4] * 360.0, .1)])
	uit.sort_custom(func(a, b): return a[0] < b[0])
	print("bomen in beeld ", uit.size())
	# bomen achter de eerste rijen zie je vanaf het water niet: per 0,1 graad de voorste acht houden
	var rij := {}
	var houd := []
	for t in uit:
		var hk := int(rad_to_deg(atan2(t[4] - cam.origin.z, t[2] - cam.origin.x)) * 8.0)
		var n: int = rij.get(hk, 0)
		if n < 8: houd.append(t); rij[hk] = n + 1
	print("gehouden ", houd.size())
	data["bomen"] = houd
	data["boomsoorten"] = namen

func water() -> void:
	# een rooster dat naar buiten toe grover wordt
	var n := 280
	var lijn := PackedFloat32Array()
	for i in range(-n, n + 1):
		var t := absf(i) / float(n)
		lijn.append(signf(i) * (t * 55.0 + pow(t, 6.0) * 5000.0))
	var W := lijn.size()
	var V := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var I := PackedInt32Array()
	for z in W:
		for x in W:
			V.append(Vector3(lijn[x], 0, lijn[z])); N.append(Vector3.UP); U.append(Vector2(x, z) / W)
	for z in W - 1:
		for x in W - 1:
			var a := z * W + x
			I.append_array([a, a + 1, a + W, a + 1, a + W + 1, a + W])
	var b := Bak.new()
	b.delen[vlak("water", Color(.02, .05, .06), 0.05)] = [V, N, U, I]
	bewaar(b, "water")

func ijk() -> void:
	var b := Bak.new()
	var bm := BoxMesh.new(); bm.size = Vector3(.5, .5, .5)
	erbij(b, vlak("ijk", Color.RED, .5), bm.get_mesh_arrays(), Transform3D(Basis.IDENTITY, Vector3(1, 2, 3)), PackedVector2Array())
	bewaar(b, "ijk")
