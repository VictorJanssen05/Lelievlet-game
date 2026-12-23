extends SceneTree
## Fotografeert de boomsoorten van Bos rondom en bewaart ze als assets/bos/{kleur,vorm}.webp en maten.json.
## Alleen opnieuw draaien als je Bos.SOORTEN of de terreinbomen verandert:
##   godot --path . --script res://tools/foto_bomen.gd -- --kwaliteit=ultra
## Daarna een keer: godot --headless --path . --import
## kleur = bladkleur zonder licht, alfa = vorm. vorm = normaal (rood, groen) en diepte in de kroon (blauw).

const MAAT := 512

const STAM := "shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D t : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 tint = vec3(1.2, 1.15, 1.0);
uniform int modus = 0;
void fragment() {
	ALBEDO = texture(t, UV).rgb * tint;
	if (modus == 1) { ALBEDO = vec3(NORMAL.xy * 0.5 + 0.5, 0.35); }
}"


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = Vector2i(MAAT, MAAT) * 2      # twee keer zo groot en dan verkleinen: gladde bladranden
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 200.0
	vp.add_child(cam)
	cam.current = true
	var houder := Node3D.new()
	vp.add_child(houder)

	# de gewone takjes, maar zonder licht; modus 2 geeft de vorm in plaats van de kleur
	var code := FileAccess.get_file_as_string("res://shaders/terrein/bosblad.gdshader").replace("alpha_to_coverage;", "unshaded;")
	code = code.replace("	ALPHA_ANTIALIASING_EDGE = 0.3;\n	ALPHA_TEXTURE_COORDINATE = px;\n", "")
	var blad := ShaderMaterial.new()
	blad.shader = Shader.new()
	blad.shader.code = code
	blad.set_shader_parameter("t_tak", load(Takjes.PLAAT))
	blad.set_shader_parameter("wind", 0.0)
	var kaart := Takjes.kaart()
	var stam := ShaderMaterial.new()
	stam.shader = Shader.new()
	stam.shader.code = STAM
	stam.set_shader_parameter("t", TerreinMaterialen.tex("schors_kleur.jpg"))

	var namen: Array = Bos.SOORTEN.keys()
	var platen: Array[Image] = []
	for i in 2:
		platen.append(Image.create_empty(MAAT * Bos.HOEKEN, MAAT * namen.size(), false, Image.FORMAT_RGBA8))
	var maten := {}
	for rij in namen.size():
		var o := Bos.opties(namen[rij])
		var v := TerreinGroen.boom_vorm(o, 1.0)
		o["kaal"] = 1
		var g := Takjes.getallen(v["bladeren"], namen[rij], 1.0, 1.0)
		var takken := ArrayMesh.new()
		takken.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, TerreinGroen.boom_vorm(o, 1.0)["takken"])
		stam.set_shader_parameter("tint", o.get("schors", Vector3(1.2, 1.15, 1.0)))
		var knoop := Node3D.new()
		houder.add_child(knoop)
		var hout := MeshInstance3D.new()
		hout.mesh = takken
		hout.material_override = stam
		knoop.add_child(hout)
		var bladeren := MultiMeshInstance3D.new()
		bladeren.multimesh = Takjes.veel(g[0], kaart)
		bladeren.material_override = blad
		bladeren.set_instance_shader_parameter("kroon", Vector3(0, g[1], 0))
		bladeren.set_instance_shader_parameter("tint", o["kleur"])
		bladeren.set_instance_shader_parameter("cel", float(Takjes.SOORT[namen[rij]][0]))
		knoop.add_child(bladeren)
		var straal := 0.0
		var top := takken.get_aabb().end.y
		for x: Transform3D in v["bladeren"]:
			straal = maxf(straal, Vector2(x.origin.x, x.origin.z).length())
			top = maxf(top, x.origin.y)
		var rand := float(Takjes.SOORT[namen[rij]][1]) * 0.6      # takjes steken buiten hun aanhechting uit
		straal += rand
		top += rand
		var maat := maxf(top, straal * 2.0) * 1.03
		maten[namen[rij]] = {"maat": snappedf(maat, 0.001), "hoog": snappedf(top, 0.001), "breed": snappedf(straal * 2.0, 0.001)}
		print(namen[rij], "  ", maten[namen[rij]])
		cam.size = maat
		cam.position = Vector3(0, maat * 0.5, 60)
		for hoek in Bos.HOEKEN:
			knoop.rotation.y = TAU * hoek / Bos.HOEKEN
			for modus in 2:
				stam.set_shader_parameter("modus", modus)
				blad.set_shader_parameter("modus", modus + 1)
				for f in 2:
					await process_frame
				await RenderingServer.frame_post_draw
				platen[modus].blit_rect(_netjes(vp.get_texture().get_image(), modus == 1), Rect2i(0, 0, MAAT, MAAT), Vector2i(hoek, rij) * MAAT)
		knoop.free()
	DirAccess.make_dir_recursive_absolute("res://assets/bos")
	platen[0].save_webp("res://assets/bos/kleur.webp", true, 0.90)
	platen[1].save_webp("res://assets/bos/vorm.webp", true, 0.92)
	for rij in namen.size():
		maten[namen[rij]]["rand"] = omtrek(platen[0], rij)
	var f := FileAccess.open("res://assets/bos/maten.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(maten, "\t") + "\n")
	quit()


## Verkleinen en de lege plekken vullen met de kleur van de boom, anders krijgen de randen in de verte een donkere zoom.
func _netjes(im: Image, vorm: bool) -> Image:
	im.convert(Image.FORMAT_RGBA8)
	im.fix_alpha_edges()
	im.resize(MAAT, MAAT, Image.INTERPOLATE_BILINEAR)
	var b := im.get_data()
	var som := Vector3.ZERO
	var n := 0
	for i in range(0, b.size(), 4):
		if b[i + 3] > 128:
			som += Vector3(b[i], b[i + 1], b[i + 2])
			n += 1
	som /= maxf(n, 1.0)
	if vorm:
		som = Vector3(188, 188, 188)      # recht naar voren, buitenkant van de kroon
	for i in range(0, b.size(), 4):
		if b[i + 3] < 8:
			b[i] = int(som.x)
			b[i + 1] = int(som.y)
			b[i + 2] = int(som.z)
			b[i + 3] = 1      # 0 zou webp laten vergeten welke kleur hier staat
	return Image.create_from_data(MAAT, MAAT, false, Image.FORMAT_RGBA8, b)


## Achthoek die om alle foto's van een soort past (16 getallen: x, y per hoek, 0..1 van de foto). Het kaartje krijgt die
## vorm, zodat de videokaart de lege hoeken van de foto niet hoeft te bekijken. RUIM: speling voor de rafelrand in de shader
## (0,013) en voor kleinere, vagere foto's in de verte.
const RUIM := 0.035

static func omtrek(kleur: Image, rij: int) -> Array:
	var ver: Array[float] = []
	for h in 8:
		ver.append(-INF)
	for hoek in Bos.HOEKEN:
		for y in MAAT:
			for x in MAAT:
				if kleur.get_pixel(hoek * MAAT + x, rij * MAAT + y).a8 > 60:
					var p := Vector2(x + 0.5, y + 0.5) / MAAT
					for h in 8:
						ver[h] = maxf(ver[h], p.dot(Vector2.from_angle(TAU * h / 8.0)))
	var uit := []
	for h in 8:
		var a := Vector2.from_angle(TAU * h / 8.0)
		var b := Vector2.from_angle(TAU * (h + 1) / 8.0)
		var va := ver[h] + RUIM
		var vb := ver[(h + 1) % 8] + RUIM
		var p := (Vector2(b.y, -b.x) * va + Vector2(-a.y, a.x) * vb) / a.cross(b)
		uit.append_array([snappedf(clampf(p.x, 0.0, 1.0), 0.001), snappedf(clampf(p.y, 0.0, 1.0), 0.001)])
	return uit
