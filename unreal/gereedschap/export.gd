extends SceneTree
# godot --path . --resolution 320x180 --script res://unreal/gereedschap/export.gd -- --kwaliteit=hoog
# Haalt de hele plas en de vlet in losse delen uit het spel: glb's, scene.json en vlet.json voor Unreal.
#   delen=vlet,stad,grond,bomen,water   (alles als je dit weglaat)
const UIT := "res://unreal/LelievletUnreal/Bron/"
var v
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
		if naam.begins_with("stad") or naam.begins_with("haven"):      # gelijke hoekpunten samenvoegen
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
	if naam.begins_with("haven") and naam != "haven_blad":
		g.image_format = "JPEG"
		g.lossy_quality = 0.88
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
	var wat := "vlet,stad,haven,grond,bomen,water"
	for q in OS.get_cmdline_user_args():
		if q.begins_with("delen="): wat = q.trim_prefix("delen=")
	if FileAccess.file_exists(UIT + "scene.json"): data = JSON.parse_string(FileAccess.get_file_as_string(UIT + "scene.json"))
	var pal := maak_palet()
	var deel := wat.split(",")
	if "vlet" in deel: await vlet(pal)
	if "stad" in deel: stad(pal)
	if "haven" in deel: await haven(pal)
	if "grond" in deel: grond()
	if "bomen" in deel: bomen()
	if "water" in deel: water()
	ijk()
	data["zon"] = arr3(v.light.direction)
	data["start"] = {"plek": arr3(v._vaart["start"]), "koers": v._vaart["koers"], "wind": rad_to_deg(v.env.wind_base_from), "windsnelheid": v.env.wind_speed}
	var f := FileAccess.open(UIT + "scene.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	print("klaar ", Time.get_ticks_msec())
	quit()

var data := {}
func arr3(p: Vector3) -> Array: return [p.x, p.y, p.z]

## De vlet in losse delen, elk in de assen van zijn eigen scharnier. Hoe ze bewegen staat in vlet.json en in unreal/zeilkern/spel.
func vlet(pal) -> void:
	var P: Dictionary = v.boat.parts
	var grp: Node3D = v.boat.group
	P["rud"].basis = Basis.IDENTITY
	var pen: CylinderMesh = P["vane"]["root"].get_child(0).mesh      # het stokje van het vaantje: in Unreal anders niet te zien
	pen.top_radius = 0.009; pen.bottom_radius = 0.009
	# volgorde telt: het eerste deel waar een model onder hangt, krijgt het
	var frames := [["vaan", P["vane"]["vane"]], ["gaffel", P["gaff_mi"]], ["rijglijn", P["rijglijn"]], ["giek", P["boom"]], ["roer", P["rud"]],
		["hendel", P["loperpen"]], ["loper", P["zwaardstang"]], ["zwaard", P["board"]], ["romp", grp]]
	var overslaan: Array = [P["main"]["node"], P["jib"]["node"], P["main_roll_node"], P["jib_roll_node"]]
	for c in P["crew"]: overslaan.append(c["node"])
	for rp in P["ropes"]: overslaan.append(rp["mi"])
	var bakken := {}
	for n: MeshInstance3D in grp.find_children("*", "MeshInstance3D", true, false):
		if overslaan.any(func(q): return q == n or q.is_ancestor_of(n)) or str(n.name).begins_with("SchootInHand"): continue
		for fr in frames:
			if fr[1] == n or fr[1].is_ancestor_of(n):
				if not bakken.has(fr[0]): bakken[fr[0]] = Bak.new()
				erin(bakken[fr[0]], n, fr[1].global_transform.affine_inverse(), pal)
				break
	for k in bakken: bewaar(bakken[k], "vlet_" + k)
	# lijn: 1 m lang, straal 1 m; het spel maakt hem op maat
	var lb := Bak.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0; cyl.bottom_radius = 1.0; cyl.height = 1.0; cyl.radial_segments = 6; cyl.rings = 1; cyl.cap_top = false; cyl.cap_bottom = false
	erbij(lb, vlak("lijn", Color(.95, .94, .91), 0.7), cyl.get_mesh_arrays(), Transform3D.IDENTITY, PackedVector2Array())
	bewaar(lb, "vlet_lijn")

	# de bemanning zittend aan bakboord en aan stuurboord
	var handen := {}
	v.camera.global_position = Vector3(0, 2, 6)      # ver van de camera bewegen de mensen niet
	for kant in [-1.0, 1.0]:
		var xs := []
		for q in v.phys.hydro.crew_positions: xs.append(q.x)
		var kanten := []
		for q in xs: kanten.append(kant * 0.85)
		grp.global_transform = Transform3D(Basis(Vector3.RIGHT, -kant * 0.16), Vector3.ZERO)
		P["boom"].rotation.y = -kant * 0.35
		P["loef"] = kant
		P["fok_oog"] = Vector3(0.95, 0.72, -kant * 0.72)
		P["fok_lengte"] = 0.8
		v.builder.update_ropes(P)
		for i in 500: v.builder._zet_mensen(P, xs, kanten, 1000.0 * (2.0 + kant) + i / 30.0, true)
		await process_frame
		await process_frame
		var nm := "bb" if kant < 0.0 else "sb"
		var b := Bak.new()
		var hand := []
		for i in xs.size():
			var c: Dictionary = P["crew"][i]
			for n: MeshInstance3D in c["node"].find_children("*", "MeshInstance3D", true, false): erin(b, n, grp.global_transform.affine_inverse(), pal)
			var ln: MeshInstance3D = c.get("lijn")
			hand.append(arr3(ln.transform * Vector3(0, 0.5, 0)) if ln != null and ln.visible else [])
		handen[nm] = hand
		bewaar(b, "vlet_mensen_" + nm)

	var lijnen := []
	for i in P["ropes"].size():
		var rp: Dictionary = P["ropes"][i]
		lijnen.append({"fa": rp["fa"], "a": arr3(rp["a"]), "fb": rp["fb"], "b": arr3(rp["b"]), "r": (rp["mi"].mesh as CylinderMesh).top_radius})
	var bv: ModelData = v.builder.model
	var vol = v.phys.hydro.vol
	var B := 1.2
	var im := Image.create(HullVolume.NX, HullVolume.NY, false, Image.FORMAT_L8)
	for y in HullVolume.NY:
		for x in HullVolume.NX: im.set_pixel(x, y, Color.from_hsv(0, 0, clampf(vol.width[y * HullVolume.NX + x] / B, 0, 1)))
	im.save_png(UIT + "rompbreedte.png")
	var uit := {"lijnen": lijnen, "handen": handen, "giek": arr3(P["boom"].position), "gaffel_y": P["gaff_throat_y"], "gaffel_hoek": P["gaff_base_ang"],
		"roer": arr3(P["rud"].position), "roer_as": arr3(P["rud_axis"]), "zwaard": arr3(P["board"].position),
		"vaan": arr3(P["vane"]["root"].position + P["vane"]["vane"].position), "nu": BoatBuilder.SAIL_NU, "nv": BoatBuilder.SAIL_NV,
		"romp": {"x0": vol.x0, "y0": vol.y0, "dx": vol.dxg, "dy": vol.dyg, "nx": HullVolume.NX, "ny": HullVolume.NY, "breedte": B}}
	for k in ["main", "jib"]:
		var sd: Dictionary = P[k]
		var q := {}
		for kant in ["front", "back"]:
			var tx := los(sd[kant].material_override.get_shader_parameter("u_albedo"))
			var na := "zeil_%s_%s" % [{"main": "groot", "jib": "fok"}[k], {"front": "bb", "back": "sb"}[kant]]
			tx.get_image().save_png(UIT + na + ".png")
			var uv := []
			for w: Vector2 in sd["uvs_" + kant]: uv.append_array([snappedf(w.x, 1e-5), snappedf(w.y, 1e-5)])
			q["uv_" + kant] = uv
		uit[k] = q
	var f := FileAccess.open(UIT + "vlet.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(uit))
	f.close()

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
		erbij(b, uitm, a, xf, U)

func _p(m: ShaderMaterial, k: String, std_):
	var w = m.get_shader_parameter(k)
	if w is Vector3 and std_ is Color: return Color(w.x, w.y, w.z)
	return std_ if w == null else w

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

# ---------------------------------------------------------------- Maasgroep 18 en de jachthavens
## Kade, steigers, gebouwen en afgemeerde boten. De scouts aan wal, losse grassprieten en bloemen gaan niet mee.
func haven(klein) -> void:
	# deze bestanden krijgen jpg-plaatjes: grotere vakjes, anders lopen de kleuren van het palet in elkaar over
	var groot := palet_img.duplicate() as Image
	groot.resize(1024, 1024, Image.INTERPOLATE_NEAREST)
	var pal := beeldmat("palet", ImageTexture.create_from_image(groot), klein.roughness)
	await v._shore._build_marina()
	var bouw = v._shore.site_builder
	var site = v._shore.site
	var vast := Bak.new()
	var boten := Bak.new()
	var blad := Bak.new()
	var vletten := {}      # soort -> Bak in de assen van de boot
	var plekken := []
	for top in bouw.get_children():
		if not top is Node3D or top.name == "ScoutsAanWal": continue
		var doel := vast
		var naar := Transform3D.IDENTITY
		if top in bouw.moored:      # de vletten van de groep: een model, op meer plekken
			var romp: MeshInstance3D = top.find_child("vhull_lo", true, false)
			var soort := "haven_vlet_" + _casco_kleur(romp)
			plekken.append([soort, top.position.x, top.position.y, top.position.z, rad_to_deg(top.rotation.y)])
			if vletten.has(soort): continue
			vletten[soort] = Bak.new()
			doel = vletten[soort]
			naar = top.global_transform.affine_inverse()
		elif str(top.name) in ["Avontuur", "Sleper", "Baldur"] or top.name.begins_with("@"): doel = boten
		var lijst: Array = top.find_children("*", "GeometryInstance3D", true, false)
		if top is GeometryInstance3D: lijst.append(top)
		for n: GeometryInstance3D in lijst:
			if not n.is_visible_in_tree() or n.visibility_range_begin > 0.0: continue
			if n is MeshInstance3D: haven_deel(doel, blad, n, null, naar, pal)
			elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh: haven_deel(doel, blad, n, n.multimesh, naar, pal)
	bewaar(vast, "haven")
	bewaar(boten, "haven_boten")
	bewaar(blad, "haven_blad")
	for soort in vletten: bewaar(vletten[soort], soort)
	data["haven_vletten"] = plekken
	# waar de vlet tegenaan kan varen: begin, eind en straal
	var vormen: Array = site.obstacles()
	var al := {}
	for vak in site.havens._botsing.values():
		for c in vak:
			if not al.has(c): al[c] = true; vormen.append(c)
	data["obstakels"] = vormen.map(func(c): return [c["a"].x, c["a"].y, c["b"].x, c["b"].y, c["r"]].map(func(w): return snappedf(w, 0.001)))
	print("obstakels ", vormen.size(), " vletten ", plekken)

func _casco_kleur(romp: MeshInstance3D) -> String:
	for s in romp.mesh.get_surface_count():
		var mt = romp.get_active_material(s)
		if mt is ShaderMaterial and mt.shader.resource_path.get_file() == "casco.gdshader":
			var k: Color = _p(mt, "u_kleur", Color(.36, .045, .075))
			return "blauw" if k.b > k.r else "rood"
	return "rood"

func haven_deel(b: Bak, blad: Bak, n: GeometryInstance3D, mm: MultiMesh, naar: Transform3D, pal) -> void:
	var me: Mesh = mm.mesh if mm else n.mesh
	if me == null: return
	for s in me.get_surface_count():
		var mt = n.material_override
		if mt == null: mt = n.get_active_material(s) if mm == null else me.surface_get_material(s)
		if mt == null: continue
		var naam: String = mt.shader.resource_path.get_file() if mt is ShaderMaterial else "std"
		if naam == "gras.gdshader" or (mm and naam == "std" and mt.vertex_color_use_as_albedo): continue
		var pt: int = me.surface_get_primitive_type(s) if me is ArrayMesh else int(RenderingServer.mesh_get_surface(me.get_rid(), s)["primitive"])
		if pt < 3: continue
		if mm == null and naam in ["std", "casco.gdshader", "lijn.gdshader", "romp_naam.gdshader"]:
			if s == 0: _haven_std(b, n, naar, pal)
			continue
		var a := me.surface_get_arrays(s)
		if pt == Mesh.PRIMITIVE_TRIANGLE_STRIP: a[Mesh.ARRAY_INDEX] = _strook(a[Mesh.ARRAY_VERTEX].size())
		for i in (mm.instance_count if mm else 1):
			var xf := naar * n.global_transform * (mm.get_instance_transform(i) if mm else Transform3D.IDENTITY)
			if absf(xf.basis.determinant()) < 1e-9: continue
			_haven_vlak(b, blad, mt, naam, a, xf, mm, i, pal)

## Gewone materialen: erin() kan die al, zolang er geen andere soort tussen zit.
func _haven_std(b: Bak, n: MeshInstance3D, naar: Transform3D, pal) -> void:
	for s in n.mesh.get_surface_count():
		var mt = n.material_override if n.material_override else n.get_active_material(s)
		if mt is StandardMaterial3D and mt.transparency != 0 and not mat_cache.has(mt):
			if mt.albedo_texture == null: mat_cache[mt] = vlak("glas", Color(.05, .07, .08), 0.08)      # ruit: donker en glad
			else: std(mt).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	erin(b, n, naar, pal)

func _strook(n: int) -> PackedInt32Array:
	var J := PackedInt32Array()
	for t in n - 2: J.append_array([t, t + 1, t + 2] if t % 2 == 0 else [t + 1, t, t + 2])
	return J

func _haven_vlak(b: Bak, blad: Bak, mt, naam: String, a: Array, xf: Transform3D, mm: MultiMesh, i: int, pal) -> void:
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var U0 = a[Mesh.ARRAY_TEX_UV]
	var U := PackedVector2Array(); U.resize(V.size())
	var site: Transform3D = v._shore.site.site_xform().affine_inverse() * xf      # de vlakken tegelen in de assen van het terrein
	match naam:
		"wand.gdshader":
			var maat: float = _p(mt, "maat", 2.0)
			var nb := site.basis.inverse().transposed()
			for k in V.size():
				var w := site * V[k]
				var q := (nb * N[k]).normalized()
				U[k] = Vector2(w.x, w.z) if absf(q.y) > 0.75 else Vector2(w.z, -w.y) if absf(q.x) > absf(q.z) else Vector2(w.x, -w.y)
				U[k] = U[k] / maat + (Vector2(i * 0.37, i * 0.61) if _p(mt, "per_stuk", false) else Vector2.ZERO)
			if not mat_cache.has(mt):
				var t = _klein(los(_p(mt, "t_col", null)), 1024) if _p(mt, "met_tex", true) else null
				var m := beeldmat("wand_%d" % mat_cache.size(), t, clampf(0.85 * _p(mt, "ruw", 1.0), 0.05, 1.0))
				m.albedo_color = _p(mt, "tint", Color.WHITE)
				mat_cache[mt] = m
			erbij(b, mat_cache[mt], a, xf, U)
		"hout.gdshader":
			for k in V.size(): U[k] = Vector2(U0[k].x * 0.16, U0[k].y * 1.6 + i * 0.37) if U0 != null else Vector2.ZERO
			if not mat_cache.has(mt):
				var m := beeldmat("hout_%d" % mat_cache.size(), _nerf(), _p(mt, "ruw", 0.72))
				m.albedo_color = _p(mt, "tint", Color(.6, .1, .1))
				mat_cache[mt] = m
			erbij(b, mat_cache[mt], a, xf, U)
		"havenboot.gdshader":
			var romp := mm.get_instance_color(i) if mm and mm.use_colors else Color.WHITE
			var doek := mm.get_instance_custom_data(i) if mm and mm.use_custom_data else Color(.05, .1, .2)
			if not mm and a[Mesh.ARRAY_COLOR] != null: romp = a[Mesh.ARRAY_COLOR][0]
			var kl := [romp, Color(.8, .8, .76), doek, Color(.018, .024, .028), Color(.26, .15, .07), Color(.025, .025, .025), Color(.62, .63, .64), Color(.05, .13, .42), Color(.12, .09, .07)]
			for k in V.size(): U[k] = palet_uv((kl[clampi(int(U0[k].x + 0.5), 0, 8)] as Color).linear_to_srgb())
			erbij(b, pal, a, xf, U)
		"vlag.gdshader":
			var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for baan in 3:
				var deel := a.duplicate()
				var J := PackedInt32Array()
				for t in range(0, I.size(), 3):
					if clampi(int((U0[I[t]].y + U0[I[t + 1]].y + U0[I[t + 2]].y)), 0, 2) == baan: J.append_array(I.slice(t, t + 3))
				deel[Mesh.ARRAY_INDEX] = J
				var m := vlak("vlag", _p(mt, "k%d" % baan, Color.WHITE), 0.85)
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				if not J.is_empty(): erbij(b, m, deel, xf, U)
		"glas.gdshader": erbij(b, vlak("glas", Color(.05, .07, .08), 0.08), a, xf, U)
		"antislip.gdshader": erbij(b, vlak("antislip", _p(mt, "u_kleur", Color(.45, .45, .43)), 0.9), a, xf, U)
		"grond.gdshader":
			var g: Vector4 = _p(mt, "gebied", Vector4(0, 0, 1, 1))
			for k in V.size():
				var w := site * V[k]
				U[k] = Vector2((w.x - g.x) / g.z, (w.z - g.y) / g.w)
			if not mat_cache.has(mt): mat_cache[mt] = beeldmat("erf_%d" % mat_cache.size(), _erf(mt, g), 0.92)
			erbij(b, mat_cache[mt], a, xf, U)
		"blad.gdshader":
			var c := mm.get_instance_custom_data(i) if mm and mm.use_custom_data else Color(0, 0.5, 0)
			var R: Rect2 = [Rect2(.4, .03, .2, .437), Rect2(.728, .045, .19, .41), Rect2(.706, .515, .205, .443), Rect2(.406, .53, .192, .436), Rect2(.4, .03, .2, .437)][clampi(int(c.r * 4.99), 0, 4)]
			for k in V.size(): U[k] = R.position + U0[k] * R.size
			if not mat_cache.has(mt):
				var m := beeldmat("blad_%d" % mat_cache.size(), los(mt.get_shader_parameter("t_blad")), 0.6)
				var tint: Vector3 = mt.get_shader_parameter("tint") if mt.get_shader_parameter("tint") is Vector3 else Vector3.ONE
				m.albedo_color = Color(tint.x * 0.9, tint.y * 0.9, tint.z * 0.6)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.4
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat_cache[mt] = m
			erbij(blad, mat_cache[mt], a, xf, U)
		"std":
			if U0 != null: U = U0
			erbij(b, std(mt), a, xf, U)
		_: print("haven, onbekend: ", naam)

func _klein(t: ImageTexture, maat: int) -> ImageTexture:
	if t == null or t.get_width() <= maat: return t
	var im := t.get_image()
	im.resize(maat, maat * im.get_height() / im.get_width())
	return ImageTexture.create_from_image(im)

var nerf_: ImageTexture
## Nerf van geverfd hout: lichte en donkere strepen, de kleur komt van het materiaal.
func _nerf() -> ImageTexture:
	if nerf_: return nerf_
	var r := FastNoiseLite.new()
	r.frequency = 0.02
	var im := Image.create(256, 512, false, Image.FORMAT_RGB8)
	for y in 512:
		for x in 256:
			var w := 0.9 + 0.22 * r.get_noise_2d(x * 0.35, y * 4.0) + 0.10 * r.get_noise_2d(x * 0.8 + 900.0, y * 14.0)
			im.set_pixel(x, y, Color(w, w, w))
	nerf_ = ImageTexture.create_from_image(im)
	return nerf_

## Tegels en gras van het erf in een plaatje, naar shaders/terrein/grond.gdshader.
func _erf(mt: ShaderMaterial, g: Vector4) -> ImageTexture:
	var mask := los(mt.get_shader_parameter("t_mask")).get_image()
	var tegel := _klein(los(mt.get_shader_parameter("t_tegel")), 512).get_image()
	var b := 1024
	var h := 1024
	var im := Image.create(b, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in b:
			var p := Vector2(g.x + g.z * (x + 0.5) / b, g.y + g.w * (y + 0.5) / h)
			var gras := smoothstep(0.35, 0.6, mask.get_pixel(clampi(x * mask.get_width() / b, 0, mask.get_width() - 1), clampi(y * mask.get_height() / h, 0, mask.get_height() - 1)).r)
			var rij := floorf(p.y / 0.4)
			var k := absf(fposmod(sin(floorf((p.x + 0.3 * fposmod(rij, 2.0)) / 0.6) * 12.99 + rij * 78.23) * 43758.5, 1.0))
			var t := tegel.get_pixel(int(fposmod(p.x / 2.6 + k * 7.3, 1.0) * tegel.get_width()) % tegel.get_width(), int(fposmod(p.y / 2.6, 1.0) * tegel.get_height()) % tegel.get_height()) * Color(.93, .92, .91) * lerpf(0.9, 1.06, k)
			var groen := Color(.33, .41, .18).lerp(Color(.40, .46, .23), k)
			im.set_pixel(x, y, t.lerp(groen, gras))
	return ImageTexture.create_from_image(im)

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

func bomen() -> void:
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

func water() -> void:
	# een rooster dat naar buiten toe grover wordt
	var n := 220      # vakjes van 0,25 m bij de boot; VletPawn.cpp schuift het net met dezelfde stap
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
