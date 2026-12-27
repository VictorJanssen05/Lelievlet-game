extends RefCounted
# Gedeeld door alle onderdelen: het spel zelf, materialen, het palet en het wegschrijven van een glb.

const BRON := "res://unreal/LelievletUnreal/Bron/"
static var UIT := BRON             # een ander vaargebied schrijft in zijn eigen map daarin
static var v                        # MenuVaart: de hele plas met de vlet erin
static var data := {}               # wordt scene.json
static var palet_img: Image
static var tex_cache := {}
static var mat_cache := {}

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
	# geen eigen licht mee: het beetje dat de verf in Godot krijgt, is in Unreal veel te fel
	mat_cache[m] = r
	return r

# ---------------------------------------------------------------- geometrie verzamelen
class Bak:
	var delen := {}     # materiaal -> [verts, normals, uvs, idx]
	var deint := {}     # materiaal -> per punt vier getallen voor het materiaal van de jachtboten (zie jachtboten.gd), of niets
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
		if b.deint.has(m): stuk.deint[m] = b.deint[m]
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
		if naam.begins_with("stad") or naam.begins_with("haven") or naam.begins_with("ponton") or naam.begins_with("route"):      # gelijke hoekpunten samenvoegen
			var st := SurfaceTool.new()
			var los_ := ArrayMesh.new()
			a[Mesh.ARRAY_VERTEX] = _uit(d[0], d[3]); a[Mesh.ARRAY_NORMAL] = _uit(d[1], d[3]); a[Mesh.ARRAY_TEX_UV] = _uit(d[2], d[3]); a[Mesh.ARRAY_INDEX] = null
			los_.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			st.create_from(los_, 0)
			st.index()
			a = st.commit_to_arrays()
		var vlaggen := 0
		if b.deint.has(m):      # komt in Unreal binnen als tweede en derde uv
			a[Mesh.ARRAY_TEX_UV2] = b.deint[m][0]
			a[Mesh.ARRAY_CUSTOM0] = b.deint[m][1]
			vlaggen = Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, vlaggen)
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
	if (naam.begins_with("haven") and naam != "haven_blad") or naam.begins_with("ponton") or naam.begins_with("route") or naam == "grond":
		g.image_format = "JPEG"
		g.lossy_quality = 0.95 if naam == "grond" else 0.88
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

func arr3(p: Vector3) -> Array: return [p.x, p.y, p.z]
