extends SceneTree
## Stap 2: maakt van de uitvoer van treegen.mjs de modellen en platen van het spel (assets/bos/modellen):
##   godot --headless --path . --script res://tools/bomen/maak_modellen.gd -- --bron=<map van treegen.mjs>
## Daarna --import, en stap 3: tools/foto_bomen.gd met dezelfde --bron voor de foto's van verre bomen.
## <soort>_<trede>.res en <struik>_laag.res: vlak 0 = stam en takken, vlak 1 = blad. Kleur van het blad: r = licht in de kroon, g = toeval, b = hoe los het zit.

## TreeGen maakt de blaadjes van een lichtere versie groter, zodat de kroon even vol blijft; dichtbij valt dat op.
const BLAD_MAAT := [1.0, 0.78, 0.82, 1.0, 0.85]
const UIT := "res://assets/bos/modellen/"


const PLANTEN := ["adelaarsvaren", "wijfjesvaren", "fluitenkruid", "boskortsteel", "kropaar", "kattenstaart", "margriet", "lis"]


static func bron() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bron="):
			return a.get_slice("=", 1)
	return ""


## trede 0 = vol, 1 t/m 3 = de versies van het spel
static func model(naam: String, trede: int, mag_klein := true) -> ArrayMesh:
	var kop: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(bron().path_join(naam + ".json")))
	var ruw := FileAccess.get_file_as_bytes(bron().path_join(naam + ".bin"))
	var m := ArrayMesh.new()
	for deel: String in ["stam", "blad"]:
		var lees := func(k: String) -> PackedByteArray:
			var d: Array = kop["delen"]["%s%d_%s" % [deel, trede, k]]
			return ruw.slice(int(d[1]), int(d[1]) + int(d[2]))
		if int(kop["delen"]["%s%d_index" % [deel, trede]][2]) == 0:      # kruiden hebben geen stam
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = OmgevingData.vec3((lees.call("position") as PackedByteArray).to_float32_array())
		a[Mesh.ARRAY_NORMAL] = OmgevingData.vec3((lees.call("normal") as PackedByteArray).to_float32_array())
		a[Mesh.ARRAY_TEX_UV] = OmgevingData.vec2((lees.call("uv") as PackedByteArray).to_float32_array())
		if deel == "blad" and BLAD_MAAT[trede] < 1.0:      # elk blaadje is een vierhoek
			var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i in range(0, p.size() - 3, 4):
				var hart := (p[i] + p[i + 1] + p[i + 2] + p[i + 3]) * 0.25
				for q in 4:
					p[i + q] = hart + (p[i + q] - hart) * BLAD_MAAT[trede]
			a[Mesh.ARRAY_VERTEX] = p
		var kl: PackedFloat32Array = (lees.call("color") as PackedByteArray).to_float32_array()
		var los: PackedByteArray = lees.call("wind") if deel == "blad" else PackedByteArray()
		var c := PackedColorArray()
		c.resize(kl.size() / 3)
		for i in c.size():
			var l := (kl[i * 3] + kl[i * 3 + 1] + kl[i * 3 + 2]) / 3.0
			c[i] = Color(l, los[i * 4 + 1] / 255.0, los[i * 4 + 3] / 255.0) if deel == "blad" else Color(kl[i * 3], kl[i * 3 + 1], kl[i * 3 + 2])
		a[Mesh.ARRAY_COLOR] = c
		var ix: PackedInt32Array = (lees.call("index") as PackedByteArray).to_int32_array()
		for i in range(0, ix.size(), 3):      # Godot draait andersom
			var q := ix[i + 1]
			ix[i + 1] = ix[i + 2]
			ix[i + 2] = q
		a[Mesh.ARRAY_INDEX] = ix
		if deel == "stam":      # raaklijnen voor het reliëf van de bast
			var st := SurfaceTool.new()
			st.create_from_arrays(a)
			st.generate_tangents()
			a = st.commit_to_arrays()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if mag_klein else 0)
	return m


static func plaat(naam: String, welke: String) -> Image:
	var kop: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(bron().path_join(naam + ".json")))
	var d: Array = kop["delen"][welke]
	var p: Array = kop["platen"][welke]
	var f := FileAccess.open(bron().path_join(naam + ".bin"), FileAccess.READ)
	f.seek(int(d[1]))
	return Image.create_from_data(int(p[0]), int(p[1]), false, Image.FORMAT_RGBA8, f.get_buffer(int(d[2])))


## Kruid: gekruiste kaartjes met foto's van de plant, 1 m hoog gemaakt. UV2.x = hoogte in de plant.
static func kruid(naam: String) -> ArrayMesh:
	var a := model(naam, 0, false).surface_get_arrays(0)
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var top := 0.0
	for v in p:
		top = maxf(top, v.y)
	var uv2 := PackedVector2Array()
	for i in p.size():
		p[i] /= top
		uv2.append(Vector2(clampf(p[i].y, 0.0, 1.0), 0.0))
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(UIT)
	for naam: String in Bos.SOORTEN:
		for t in range(1, 4):
			ResourceSaver.save(model(naam, t), UIT + "%s_%d.res" % [naam, t - 1], ResourceSaver.FLAG_COMPRESS)
		var blad := plaat(naam, "blad_map")
		blad.fix_alpha_edges()
		blad.save_webp(UIT + naam + "_blad.webp", true, 0.9)
		for q: Array in [["map", ""], ["normalMap", "_n"]]:
			var im := plaat(naam, "stam_" + q[0])
			im.convert(Image.FORMAT_RGB8)
			im.save_jpg(UIT + naam + "_schors%s.jpg" % q[1], 0.9)
	for naam: String in ["hazelaar", "vlier"]:
		ResourceSaver.save(model(naam, 4), UIT + naam + "_laag.res", ResourceSaver.FLAG_COMPRESS)
	for naam: String in PLANTEN:
		ResourceSaver.save(kruid(naam), UIT + naam + ".res", ResourceSaver.FLAG_COMPRESS)
		var foto := plaat(naam, "blad_map")
		foto.fix_alpha_edges()
		foto.save_webp(UIT + naam + ".webp", true, 0.9)
	quit()
