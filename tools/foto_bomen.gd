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

	# het gewone blad, maar zonder licht; modus 1 geeft de vorm in plaats van de kleur
	var code := FileAccess.get_file_as_string("res://shaders/terrein/blad.gdshader").replace("depth_prepass_alpha", "unshaded")
	code = code.replace("void vertex()", "uniform int modus = 0;\nuniform float straal = 4.0;\nvoid vertex()")
	code = code.substr(0, code.rfind("}")) + "\tif (modus == 1) { vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; ALBEDO = vec3(NORMAL.xy * 0.5 + 0.5, clamp(length((wp - kroon) * vec3(1.0, 0.8, 1.0)) / straal, 0.0, 1.0)); }\n}\n"
	var blad := ShaderMaterial.new()
	blad.shader = Shader.new()
	blad.shader.code = code
	blad.set_shader_parameter("t_blad", TerreinMaterialen.tex("blad.png"))
	blad.set_shader_parameter("t_ruis", TerreinMaterialen.tex("ruis.png"))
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
		var d := TerreinGroen.boom(houder, Vector3.ZERO, o, Transform3D.IDENTITY, stam, blad, 1.0)
		stam.set_shader_parameter("tint", o.get("schors", Vector3(1.2, 1.15, 1.0)))
		var knoop: Node3D = d["knoop"]
		var bladeren: MultiMeshInstance3D = knoop.get_child(1)
		var mat: ShaderMaterial = bladeren.material_override
		var doos: AABB = (knoop.get_child(0) as MeshInstance3D).get_aabb().merge(bladeren.get_aabb())
		# straal om de stam: dan past de boom onder elke hoek in beeld
		var straal := 0.0
		for i in bladeren.multimesh.instance_count:
			var p := bladeren.multimesh.get_instance_transform(i).origin
			straal = maxf(straal, Vector2(p.x, p.z).length())
		straal += 0.2
		var maat := maxf(doos.end.y, straal * 2.0) * 1.03
		mat.set_shader_parameter("straal", straal)
		maten[namen[rij]] = {"maat": snappedf(maat, 0.001), "hoog": snappedf(doos.end.y, 0.001), "breed": snappedf(straal * 2.0, 0.001)}
		print(namen[rij], "  bladeren ", d["n"], "  ", maten[namen[rij]])
		cam.size = maat
		cam.position = Vector3(0, maat * 0.5, 60)
		for hoek in Bos.HOEKEN:
			knoop.rotation.y = TAU * hoek / Bos.HOEKEN
			for modus in 2:
				stam.set_shader_parameter("modus", modus)
				mat.set_shader_parameter("modus", modus)
				for f in 3:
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
