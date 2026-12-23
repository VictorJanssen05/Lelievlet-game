extends RefCounted
## Proefstukken voor mooiere natuur en huizen op één stuk oever (de molens). Hoort NIET bij het spel: alleen kiek.gd laadt dit.
## Gebruik: vorm() en fotografeer() één keer, daarna zet(main, stijl, midden) en weg().

const MAP := "res://tools/natuurproef/"
const HOEKEN := 8
const FOTO := 512
## welk takje uit takjes.png per soort van Bos.SOORTEN, grootte (m bij schaal 1), aantal takjes, hoe ver ze omlaag hangen
const TAK := {"eik": [0, 1.15, 2600, 0.0], "beuk": [0, 1.10, 2800, 0.0], "linde": [3, 1.10, 2700, 0.0], "els": [1, 1.05, 2300, 0.0],
	"berk": [1, 0.95, 1900, 0.35], "wilg": [2, 1.35, 2600, 1.1], "hazelaar": [3, 0.62, 1000, 0.0], "vlier": [1, 0.62, 1000, 0.0]}
const STIJLEN := {
	"zomer": {"tijd": 0, "wolk": 0.18, "zon": 1.35, "belicht": 1.22, "verzadig": 1.08, "blad": Vector3(1.0, 1.0, 1.0), "goud": 0.0,
		"grond": Vector3(0.115, 0.170, 0.040), "gras": [Color(0.12, 0.24, 0.035), Color(0.23, 0.33, 0.07)], "gras_h": 0.20, "gras_n": 11.0, "riet": 0.36,
		"riet_kl": [Color(0.15, 0.27, 0.07), Color(0.30, 0.38, 0.12)], "pluim": Color(0.36, 0.27, 0.17), "bloem": 0.35, "lelie": 0.25, "klimop": 0.0, "wilgen": 0},
	"goud": {"tijd": 1, "wolk": 0.16, "zon": 1.30, "belicht": 1.12, "verzadig": 1.08, "blad": Vector3(1.10, 0.98, 0.80), "goud": 0.07,
		"grond": Vector3(0.150, 0.155, 0.050), "gras": [Color(0.17, 0.21, 0.05), Color(0.44, 0.38, 0.14)], "gras_h": 0.36, "gras_n": 11.0, "riet": 0.62,
		"riet_kl": [Color(0.22, 0.25, 0.075), Color(0.42, 0.36, 0.15)], "pluim": Color(0.52, 0.39, 0.25), "bloem": 0.10, "lelie": 0.12, "klimop": 0.0, "wilgen": 2},
	"wild": {"tijd": 0, "wolk": 0.34, "zon": 1.35, "belicht": 1.16, "verzadig": 1.10, "blad": Vector3(0.88, 1.0, 0.92), "goud": 0.0,
		"grond": Vector3(0.085, 0.145, 0.040), "gras": [Color(0.09, 0.20, 0.035), Color(0.24, 0.32, 0.09)], "gras_h": 0.55, "gras_n": 11.0, "riet": 0.78,
		"riet_kl": [Color(0.12, 0.25, 0.07), Color(0.28, 0.37, 0.12)], "pluim": Color(0.33, 0.22, 0.17), "bloem": 1.0, "lelie": 0.52, "klimop": 1.0, "wilgen": 7},
}

var straal := 95.0              # m rond het kijkpunt met echte takjes
var soorten: Array = []         # {stam, blad: [MultiMesh dichtbij, ver], hoog, straal, schors}
var takken_tex: Texture2D
var blad_mat := ShaderMaterial.new()
var stam_mat := ShaderMaterial.new()
var knoop: Node3D = null
var foto_kleur: Texture2DArray
var foto_vorm: Texture2DArray
var telling := {}
var _oud := {}
var _main: Node


## Eerder gemaakte bomen en foto's opnieuw gebruiken: [soorten, takjes, foto_kleur, foto_vorm].
func laad(klaar: Array) -> void:
	_materialen()
	soorten = klaar[0]
	foto_kleur = klaar[2]
	foto_vorm = klaar[3]


## Bomen opbouwen: zelfde stammen als in het spel, met takjes in plaats van losse bladeren.
func vorm() -> void:
	_materialen()
	_soorten()


func _materialen() -> void:
	var im := Image.load_from_file(MAP + "takjes.png")
	im.generate_mipmaps()
	takken_tex = ImageTexture.create_from_image(im)
	blad_mat.shader = _shader("takblad.gdshader")
	blad_mat.set_shader_parameter("t_tak", takken_tex)
	stam_mat.shader = load("res://shaders/terrein/bosstam.gdshader")
	stam_mat.set_shader_parameter("t_kleur", TerreinMaterialen.tex("schors_kleur.jpg"))
	stam_mat.set_shader_parameter("t_normaal", TerreinMaterialen.tex("schors_normaal.jpg"))
	stam_mat.set_shader_parameter("u_dichtbij", 1e6)


func _soorten() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for naam: String in Bos.SOORTEN:
		var o := Bos.opties(naam)
		var v := TerreinGroen.boom_vorm(o, 1.0)
		# dunste takjes weg (die zitten in de kaartjes) en op afstand eenvoudiger, net als BosDichtbij
		o["kaal"] = 1
		var im2 := ImporterMesh.new()
		im2.add_surface(Mesh.PRIMITIVE_TRIANGLES, TerreinGroen.boom_vorm(o, 1.0)["takken"])
		im2.generate_lods(25.0, 60.0, [])
		var takken: Mesh = im2.get_mesh()
		var t: Array = TAK[naam]
		var bl: Array = v["bladeren"]
		var doos := AABB(bl[0].origin, Vector3.ZERO)
		for x: Transform3D in bl:
			doos = doos.expand(x.origin)
		var hart := Vector3(0, doos.position.y + doos.size.y * 0.5, 0)
		var half := Vector3(maxf(doos.size.x, doos.size.z), doos.size.y, maxf(doos.size.x, doos.size.z)) * 0.5
		var treden: Array[MultiMesh] = []
		for trede in 2:
			var n := mini(int(t[2] * [1.0, 0.42][trede]), bl.size())
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = _tak_kaart()
			mm.instance_count = n
			for i in n:
				var x: Transform3D = bl[i]
				var uit := (x.origin - hart) / half
				var buiten := clampf(uit.length(), 0.0, 1.0)
				var r := x.basis.z.normalized()
				# naar buiten en een beetje omhoog groeien; wilg en berk hangen
				r = (r + Vector3(uit.x, uit.y * 0.6, uit.z) * 0.8 + Vector3.DOWN * float(t[3]) * rng.randf_range(0.7, 1.6)).normalized()
				var zij := r.cross(Vector3.UP if absf(r.y) < 0.95 else Vector3.RIGHT).normalized().rotated(r, rng.randf_range(-0.9, 0.9))
				var m: float = float(t[1]) * rng.randf_range(0.7, 1.2) * [1.0, 1.55][trede]
				mm.set_instance_transform(i, Transform3D(Basis(zij * m, zij.cross(-r) * m, r * m), x.origin - r * m * 0.35))
				mm.set_instance_custom_data(i, Color(rng.randf(), buiten, clampf(x.origin.y / doos.end.y, 0.0, 1.0), 0.0))
			treden.append(mm)
		o["kaal"] = 2
		var im3 := ImporterMesh.new()
		im3.add_surface(Mesh.PRIMITIVE_TRIANGLES, TerreinGroen.boom_vorm(o, 1.0)["takken"])
		im3.generate_lods(25.0, 60.0, [])
		soorten.append({"stam_ver": im3.get_mesh(), "stam": takken, "blad": treden, "hoog": float(o["hoog"]), "kroon": hart.y * 0.92, "cel": float(t[0]),
			"kleur": o["kleur"], "schors": o.get("schors", Vector3(1.2, 1.15, 1.0)) * 1.25})


static func _shader(naam: String) -> Shader:
	var s := Shader.new()
	s.code = FileAccess.get_file_as_string(MAP + naam)
	return s


## Kaartje van 1 x 1 m, voet in het nulpunt, langs +Z, in de lengte licht gebogen.
static func _tak_kaart() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 2:
		for q in [[0, j], [1, j], [1, j + 1], [0, j], [1, j + 1], [0, j + 1]]:
			var t: float = q[1] / 2.0
			st.set_uv(Vector2(q[0], 1.0 - t))
			st.set_normal(Vector3(0, 1, 0.5 * (t - 0.3)).normalized())
			st.add_vertex(Vector3(q[0] - 0.5, -0.22 * t * t, t))
	return st.commit()


## Verre bomen: dezelfde bomen rondom fotograferen, zodat dichtbij en veraf bij elkaar passen.
func fotografeer(boom: SceneTree) -> void:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = Vector2i(FOTO, FOTO) * 2
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	boom.root.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 200.0
	vp.add_child(cam)
	cam.current = true
	var maten: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/bos/maten.json"))
	var bm := ShaderMaterial.new()
	bm.shader = Shader.new()
	bm.shader.code = FileAccess.get_file_as_string(MAP + "takblad.gdshader").replace("alpha_to_coverage;", "unshaded;").replace("	ALPHA_ANTIALIASING_EDGE = 0.3;\n	ALPHA_TEXTURE_COORDINATE = px;\n", "")
	bm.set_shader_parameter("t_tak", takken_tex)
	bm.set_shader_parameter("wind", 0.0)
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled;\nuniform sampler2D t : source_color, repeat_enable, filter_linear_mipmap;\nuniform vec3 tint = vec3(1.0);\nuniform int modus = 1;\nvoid fragment() {\n	ALBEDO = modus == 2 ? vec3(NORMAL.xy * 0.5 + 0.5, 0.35) : texture(t, UV).rgb * tint;\n}\n"
	sm.set_shader_parameter("t", TerreinMaterialen.tex("schors_kleur.jpg"))
	var platen := [[], []]
	var namen: Array = Bos.SOORTEN.keys()
	for s in soorten.size():
		var d: Dictionary = soorten[s]
		var n := Node3D.new()
		vp.add_child(n)
		var st := MeshInstance3D.new()
		st.mesh = d["stam"]
		st.material_override = sm
		sm.set_shader_parameter("tint", d["schors"])
		n.add_child(st)
		var bl := MultiMeshInstance3D.new()
		bl.multimesh = d["blad"][0]
		bl.material_override = bm
		bl.set_instance_shader_parameter("kroon", Vector3(0, d["kroon"], 0))
		bl.set_instance_shader_parameter("tint", d["kleur"])
		bl.set_instance_shader_parameter("cel", d["cel"])
		n.add_child(bl)
		var maat: float = maten[namen[s]]["maat"]
		cam.size = maat * 1.06
		cam.position = Vector3(0, maat * 0.5 * 1.06, 60)
		for hoek in HOEKEN:
			n.rotation.y = TAU * hoek / HOEKEN
			for modus in 2:
				bm.set_shader_parameter("modus", modus + 1)
				sm.set_shader_parameter("modus", modus + 1)
				await boom.process_frame
				await RenderingServer.frame_post_draw
				await boom.process_frame
				await RenderingServer.frame_post_draw
				var im := vp.get_texture().get_image()
				im.convert(Image.FORMAT_RGBA8)
				im.resize(FOTO, FOTO, Image.INTERPOLATE_BILINEAR)
				platen[modus].append(_vul(im, modus == 1))
		n.free()
	vp.free()
	foto_kleur = Texture2DArray.new()
	foto_kleur.create_from_images(platen[0])
	foto_vorm = Texture2DArray.new()
	foto_vorm.create_from_images(platen[1])


## Lege plekken de gemiddelde kleur geven (tegen donkere randen in de verte), zonder per pixel te rekenen.
static func _vul(im: Image, is_vorm: bool) -> Image:
	var klein: Image = im.duplicate()
	klein.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
	var g := klein.get_pixel(0, 0)
	var kl := Color(0.74, 0.74, 0.74) if is_vorm else Color(g.r / maxf(g.a, 0.05), g.g / maxf(g.a, 0.05), g.b / maxf(g.a, 0.05))
	var b := im.get_data()
	var r8 := int(clampf(kl.r, 0, 1) * 255)
	var g8 := int(clampf(kl.g, 0, 1) * 255)
	var b8 := int(clampf(kl.b, 0, 1) * 255)
	for i in range(0, b.size(), 4):
		var a := b[i + 3]
		if a < 8:
			b[i] = r8
			b[i + 1] = g8
			b[i + 2] = b8
		elif a < 250:      # doorzichtige achtergrond is zwart: terugrekenen
			b[i] = mini(255, b[i] * 255 / a)
			b[i + 1] = mini(255, b[i + 1] * 255 / a)
			b[i + 2] = mini(255, b[i + 2] * 255 / a)
	var uit := Image.create_from_data(FOTO, FOTO, false, Image.FORMAT_RGBA8, b)
	uit.generate_mipmaps()
	return uit


# ------------------------------------------------------------------ neerzetten

func zet(main: Node, naam: String, midden: Vector3) -> void:
	_main = main
	var s: Dictionary = STIJLEN[naam]
	knoop = Node3D.new()
	knoop.name = "Natuurproef"
	main.add_child(knoop)
	telling = {}
	_bomen(s, midden)
	_oever(s, midden)
	_huizen_en_grond(s)
	_licht(s)


func weg() -> void:
	if knoop == null:
		return
	knoop.free()
	knoop = null
	for f: Callable in _oud.values():
		f.call()
	_oud.clear()


func _bomen(s: Dictionary, midden: Vector3) -> void:
	var bos: Bos = _main.world_builder.bos
	Grafisch.zet_los("bos_dichtbij", 0.0)
	var oude := [bos.mats[0].get_shader_parameter("t_kleur"), bos.mats[0].get_shader_parameter("t_vorm"), bos.mats[0].get_shader_parameter("u_rand"), bos.mats[0].shader]
	var sh := Shader.new()      # zelfde kaartje, met de kleur van de stijl
	var st_kl: Vector3 = s["blad"]
	sh.code = oude[3].code.replace("vec3 c = k.rgb * COLOR.rgb * ao * 1.75", "float gem = dot(COLOR.rgb, vec3(0.3333));\n	vec3 c = k.rgb * mix(COLOR.rgb, gem * vec3(1.0, 1.03, 0.85), 0.55) * ao * 0.98 * vec3(%f, %f, %f)" % [st_kl.x, st_kl.y, st_kl.z])
	sh.code = sh.code.replace("0.52) * 0.66;", "0.52) * 0.38;")
	var rand := PackedVector2Array()
	for i in 8:
		rand.append_array([Vector2(1, .5), Vector2(1, 1), Vector2(.5, 1), Vector2(0, 1), Vector2(0, .5), Vector2(0, 0), Vector2(.5, 0), Vector2(1, 0)])
	for m in bos.mats:
		m.shader = sh
		if foto_kleur != null:
			m.set_shader_parameter("t_kleur", foto_kleur)
			m.set_shader_parameter("t_vorm", foto_vorm)
			m.set_shader_parameter("u_rand", rand)
		m.set_shader_parameter("u_dichtbij", straal)
		m.set_shader_parameter("u_marge", 0.5)
	_oud["bos"] = func() -> void:
		for m in bos.mats:
			m.shader = oude[3]
			m.set_shader_parameter("t_kleur", oude[0])
			m.set_shader_parameter("t_vorm", oude[1])
			m.set_shader_parameter("u_rand", oude[2])
		Grafisch.zet_los("bos_dichtbij", 30.0)
	blad_mat.set_shader_parameter("stijl", st_kl)
	blad_mat.set_shader_parameter("goud", s["goud"])
	var namen: Array = Bos.SOORTEN.keys()
	var n := 0
	var lijst := []
	for k: Vector2i in bos.bomen:
		for b: Array in bos.bomen[k]:
			if Vector2(b[0].x - midden.x, b[0].z - midden.z).length() < straal:
				lijst.append(b)
	# extra wilgen met hun takken boven het water
	var lake: LakeData = _main.lake
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var plek := 0
	for poging in 4000:
		if plek >= int(s["wilgen"]):
			break
		var p := Vector2(midden.x, midden.z) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(28.0, 80.0)
		var d := lake.land_sdf(p.x, p.y)
		if d < 1.0 or d > 3.0 or not _groen(p) or lijst.any(func(b: Array) -> bool: return b[1] == 5 and Vector2(b[0].x, b[0].z).distance_to(p) < 11.0) or _bij_huis(p, 9.0):
			continue
		lijst.append([Vector3(p.x, OmgevingData.hoogte(p.x, p.y) - 0.1, p.y), namen.find("wilg"), rng.randf_range(1.15, 1.5), 1.1, rng.randf(), Color(1, 1, 1)])
		plek += 1
	for b: Array in lijst:
		var voet: Vector3 = b[0]
		var d: Dictionary = soorten[b[1]]
		var t := Node3D.new()
		var m: float = b[2]
		var br := m * float(b[3])
		t.transform = Transform3D(Basis(Vector3.UP, float(b[4]) * TAU).scaled(Vector3(br, m, br)), voet)
		knoop.add_child(t)
		var stam := MeshInstance3D.new()
		stam.mesh = d["stam"] if Vector2(voet.x - midden.x, voet.z - midden.z).length() < 45.0 else d["stam_ver"]
		stam.material_override = stam_mat
		stam.layers = 32
		stam.set_instance_shader_parameter("tint", d["schors"])
		stam.set_instance_shader_parameter("voet", voet)
		t.add_child(stam)
		var bl := MultiMeshInstance3D.new()
		var ver := Vector2(voet.x - midden.x, voet.z - midden.z).length()
		bl.multimesh = d["blad"][0 if ver < 45.0 else 1]
		n += bl.multimesh.instance_count * 4
		bl.material_override = blad_mat
		bl.layers = 32
		var kl: Color = b[5]
		var gem := (kl.r + kl.g + kl.b) / 3.0      # de felle gele en bruine bomen iets rustiger
		kl = kl.lerp(Color(gem, gem * 1.03, gem * 0.85), 0.45)
		bl.set_instance_shader_parameter("tint", (d["kleur"] as Vector3) * Vector3(kl.r, kl.g, kl.b))
		bl.set_instance_shader_parameter("kroon", voet + Vector3(0, d["kroon"] * m, 0))
		bl.set_instance_shader_parameter("voet", voet)
		bl.set_instance_shader_parameter("cel", d["cel"])
		t.add_child(bl)
	telling["bomen"] = lijst.size()
	telling["driehoeken blad"] = n


## Soort ondergrond uit de BGT-kaart: 0 gras, 1 bosgrond, 2 planten, 9 erf.
var _soort: Image = null
func _bodem(p: Vector2) -> int:
	if _soort == null:
		_soort = _main.world_builder.omgeving.beelden["soort"].get_image()
	var q := Vector2i((p + Vector2(1200, 1200)) * 2.0)
	if q.x < 0 or q.y < 0 or q.x >= _soort.get_width() or q.y >= _soort.get_height():
		return -1
	return roundi(_soort.get_pixelv(q).r * 255.0)


func _groen(p: Vector2) -> bool:
	return _bodem(p) in [0, 1, 2, 9]


var _muren := {}
func _bij_huis(p: Vector2, r: float) -> bool:
	if _muren.is_empty():
		for t: Dictionary in OmgevingData.lees("gebouwen.bin")["delen"]:
			if int(t["ver"]) == 0 and absf(float(t["x"]) - p.x) < 500.0 and absf(float(t["z"]) - p.y) < 500.0:
				var v: PackedFloat32Array = t["pos"]
				for i in range(0, v.size(), 3):
					_muren[Vector2i(roundi((v[i] + float(t["x"])) / 2.0), roundi((v[i + 2] + float(t["z"])) / 2.0))] = true
		_muren[Vector2i(99999, 99999)] = true
	var c := Vector2i(roundi(p.x / 2.0), roundi(p.y / 2.0))
	var n := ceili(r / 2.0)
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			if _muren.has(c + Vector2i(i, j)):
				return true
	return false


func _oever(s: Dictionary, midden: Vector3) -> void:
	var lake: LakeData = _main.lake
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var ruis := FastNoiseLite.new()
	ruis.seed = 9
	ruis.frequency = 0.05
	for r in _main.world_builder.get_children():
		if r.name == "Reeds":
			r.visible = false
			_oud["riet"] = func() -> void: r.visible = true
	var gras := []
	var riet := []
	var rode := []
	var geel := []
	var wit := []
	var bladen := []
	var lelies := []
	var gh: float = s["gras_h"]
	var stap := 1.0
	var R := 85.0
	for j in range(-int(R / stap), int(R / stap)):
		for i in range(-int(R / stap), int(R / stap)):
			var c := Vector2(midden.x + i * stap, midden.z + j * stap)
			var ver := c.distance_to(Vector2(midden.x, midden.z))
			if ver > R:
				continue
			var d := lake.land_sdf(c.x, c.y)
			if d < -8.0 or d > 45.0:
				continue
			var vlek := 0.5 + 0.9 * ruis.get_noise_2d(c.x, c.y)
			var in_riet := vlek > 1.0 - float(s["riet"])
			if d > 0.15:
				var b := _bodem(c)
				if b in [0, 1, 2] or (b == 9 and not _bij_huis(c, 2.0)):
					var dicht: float = float(s["gras_n"]) * (1.0 if b == 0 or b == 9 else 0.45) * (1.0 if ver < 50.0 else 0.6)
					# langs het water ruig, verder van de oever korter
					var ruig := lerpf(1.5, 0.75, smoothstep(1.0, 9.0, d)) * (0.7 + 0.6 * vlek)
					for q in int(dicht):
						var p := c + Vector2(rng.randf(), rng.randf()) * stap
						var m := gh * ruig * rng.randf_range(0.7, 1.25)
						gras.append([_plek(rng, p, m, 1.35 if ver > 50.0 else 1.0), (s["gras"][0] as Color).lerp(s["gras"][1], clampf(vlek * 0.6 + rng.randf() * 0.5, 0.0, 1.0))])
					if rng.randf() < float(s["bloem"]) * smoothstep(0.35, 0.75, vlek) * 1.3 and d < 14.0:
						for q in 1 + rng.randi() % 4:
							var p := c + Vector2(rng.randf(), rng.randf()) * stap
							var m := maxf(gh * ruig * 1.15, 0.22)
							if d < 3.0:
								rode.append([_plek(rng, p, m * 1.35, 1.0), Color(1, 1, 1)])
							elif rng.randf() < 0.5:
								geel.append([_plek(rng, p, m, 1.0), Color(1, 1, 1)])
							else:
								wit.append([_plek(rng, p, m, 1.0), Color(1, 1, 1)])
			if d > -2.6 and d < 0.7 and in_riet:
				var g := lake.land_grad(c.x, c.y).normalized()
				# geen riet voor terrassen, steigers en kades
				if _groen(c + g * (3.5 - d)) and _groen(c + g * (6.0 - d)):
					for q in 5:
						var p := c + Vector2(rng.randf(), rng.randf()) * stap
						var hoog := rng.randf_range(1.5, 2.3) * (1.0 + 0.18 * float(s["klimop"])) * lerpf(0.65, 1.0, smoothstep(1.0 - float(s["riet"]), 1.15 - float(s["riet"]), vlek))
						riet.append([_plek(rng, p, hoog, 1.0), (s["riet_kl"][0] as Color).lerp(s["riet_kl"][1], rng.randf())])
			elif d > -0.8 and d < 0.5 and rng.randf() < 0.3 + 0.7 * float(s["bloem"]):
				var p := c + Vector2(rng.randf(), rng.randf()) * stap
				bladen.append([_plek(rng, p, rng.randf_range(0.6, 0.95), 1.0), Color(1, 1, 1)])
			if d < -2.2 and d > -7.5 and ruis.get_noise_2d(c.x * 1.4 + 300.0, c.y * 1.4) > 0.42 - 0.6 * float(s["lelie"]):
				for q in 3:
					var p := c + Vector2(rng.randf(), rng.randf()) * stap
					var x := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.2)), Vector3(p.x, 0.05, p.y))
					lelies.append([x, Color(1, 1, 1).lerp(Color(0.75, 0.9, 0.6), rng.randf())])
	var gm := _spriet_mat(0.55, 0.9)
	# verder weg minder maar bredere sprieten: van opzij zie je het verschil niet
	var dichtbij := func(x: Array) -> bool: return x[0].origin.distance_to(midden) < 30.0
	var verder := func(x: Array) -> bool: return x[0].origin.distance_to(midden) >= 30.0
	_veel("gras", _pol(26, 0.20, 0.018, 0.9), gm, gras.filter(dichtbij), false)
	_veel("gras_ver", _pol(9, 0.24, 0.042, 0.9), gm, gras.filter(verder), false)
	var rm := _spriet_mat(0.05, 0.7)
	_veel("riet", _riet(s["pluim"], 11, 1.0), rm, riet.filter(dichtbij), true)
	_veel("riet_ver", _riet(s["pluim"], 5, 1.9), rm, riet.filter(verder), false)
	_veel("kattenstaart", _aar(Color(0.34, 0.075, 0.30)), gm, rode, false)
	_veel("boterbloem", _bloem(Color(0.95, 0.70, 0.03), 0.035), gm, geel, false)
	_veel("margriet", _bloem(Color(0.95, 0.95, 0.90), 0.045), gm, wit, false)
	_veel("lis", _lis(), _spriet_mat(0.08, 0.8), bladen, false)
	var lm := StandardMaterial3D.new()
	lm.vertex_color_use_as_albedo = true
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.roughness = 0.35
	_veel("waterlelie", _lelie(true), lm, lelies.filter(func(x: Array) -> bool: return x[1].b > 0.86), false)
	_veel("lelieblad", _lelie(false), lm, lelies.filter(func(x: Array) -> bool: return x[1].b <= 0.86), false)


func _plek(rng: RandomNumberGenerator, p: Vector2, hoog: float, breed: float) -> Transform3D:
	var y := OmgevingData.hoogte(p.x, p.y) if _main.lake.land_sdf(p.x, p.y) > 0.0 else -0.25
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(breed, hoog, breed)), Vector3(p.x, maxf(y, -0.25) - 0.03, p.y))


func _spriet_mat(zwaai: float, door: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("spriet.gdshader")
	m.set_shader_parameter("zwaai", zwaai)
	m.set_shader_parameter("door", door)
	return m


func _veel(naam: String, mesh: ArrayMesh, mat: Material, lijst: Array, schaduw: bool) -> void:
	telling[naam] = lijst.size()
	telling["driehoeken " + naam] = lijst.size() * mesh.surface_get_array_len(0) / 3
	if lijst.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = lijst.size()
	for i in lijst.size():
		mm.set_instance_transform(i, lijst[i][0])
		mm.set_instance_color(i, lijst[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.name = naam
	mi.multimesh = mm
	mi.material_override = mat
	mi.layers = 1 if naam in ["riet", "riet_ver", "lis"] else 32
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if schaduw else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	knoop.add_child(mi)


# ------------------------------------------------------------------ vormen (hoogte 1, de plek bepaalt de maat)

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## Gebogen spriet van voet p, richting r, hoogte h, uitwijking u, breedte b; kleur onder en boven.
static func _spriet(st: SurfaceTool, p: Vector3, r: Vector3, h: float, u: float, b: float, k0: Color, k1: Color, t0 := 0.0) -> void:
	var z := Vector3(-r.z, 0, r.x) * b * 0.5
	var n := (Vector3.UP * 0.75 + r * 0.45).normalized()
	var m := p + r * u * 0.32 + Vector3(0, h * 0.58, 0)
	var top := p + r * u + Vector3(0, h, 0)
	for q in [[p - z, 0.0], [p + z, 0.0], [m + z * 0.85, 0.58], [p - z, 0.0], [m + z * 0.85, 0.58], [m - z * 0.85, 0.58], [m - z * 0.85, 0.58], [m + z * 0.85, 0.58], [top, 1.0]]:
		st.set_color(k0.lerp(k1, q[1]))
		st.set_normal(n)
		st.set_uv(Vector2(u * 9.0, lerpf(t0, 1.0, q[1])))
		st.add_vertex(q[0])


static func _pol(n: int, straal_: float, b: float, buig: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var st := _st()
	for i in n:
		var r := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var h := rng.randf_range(0.45, 1.0)
		var kl := Color(1, 1, 1) * rng.randf_range(0.75, 1.2)
		_spriet(st, r * straal_ * sqrt(rng.randf()), Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU), h, rng.randf_range(0.04, 0.16) * buig, b * rng.randf_range(0.7, 1.3), kl * 0.8, kl * 1.15)
	return st.commit()


func _riet(pluim: Color, stengels: int, dik: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var st := _st()
	for i in stengels:
		var p := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * 0.42 * sqrt(rng.randf())
		var r := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var h := rng.randf_range(0.72, 1.0)
		var u := rng.randf_range(0.03, 0.14)
		var kl := Color(1, 1, 1) * rng.randf_range(0.8, 1.2)
		_spriet(st, p, r, h, u, 0.014 * dik, kl, kl)
		# lange bladeren, afwisselend links en rechts, met een knik omlaag
		for b in 5:
			var t := 0.25 + 0.14 * b + rng.randf() * 0.06
			var v := p + r * u * t * t + Vector3(0, h * t, 0)
			var br := r.rotated(Vector3.UP, PI * b + rng.randf_range(-0.7, 0.7))
			_blad(st, v, br, rng.randf_range(0.26, 0.42), 0.030 * dik, kl * 0.95, kl * 1.2, t)
		if i % 3 != 2:      # pluim
			var top := p + r * u + Vector3(0, h - 0.03, 0)
			for a in 3:
				var z := Vector3.RIGHT.rotated(Vector3.UP, a * PI / 3.0) * 0.035 * dik
				var pk := Color(pluim.r / 0.22, pluim.g / 0.30, pluim.b / 0.09) * 0.8
				for q in [top, top + z + r * 0.02 + Vector3(0, 0.05, 0), top + r * 0.07 + Vector3(0, 0.15, 0), top, top + r * 0.07 + Vector3(0, 0.15, 0), top - z + r * 0.02 + Vector3(0, 0.05, 0)]:
					st.set_color(pk)
					st.set_normal((Vector3.UP + r * 0.4).normalized())
					st.set_uv(Vector2(u, 1.0))
					st.add_vertex(q)
	return st.commit()


## Blad opzij van een stengel: omhoog en dan overhangend.
static func _blad(st: SurfaceTool, p: Vector3, r: Vector3, l: float, b: float, k0: Color, k1: Color, t: float) -> void:
	var z := Vector3(-r.z, 0, r.x) * b * 0.5
	var m := p + r * l * 0.5 + Vector3(0, l * 0.30, 0)
	var e := p + r * l + Vector3(0, l * 0.12, 0)
	for q in [[p - z * 0.6, k0], [p + z * 0.6, k0], [m + z, k1], [p - z * 0.6, k0], [m + z, k1], [m - z, k1], [m - z, k1], [m + z, k1], [e, k1]]:
		st.set_color(q[1])
		st.set_normal((Vector3.UP * 0.8 + r * 0.3).normalized())
		st.set_uv(Vector2(t * 7.0, t))
		st.add_vertex(q[0])


static func _bloem(kl: Color, r: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var st := _st()
	var gr := Color(0.10, 0.20, 0.04)
	for i in 5:
		var p := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
		var ri := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var h := rng.randf_range(0.75, 1.1)
		_spriet(st, p, ri, h, 0.05, 0.008, gr, gr)
		var top := p + ri * 0.05 + Vector3(0, h, 0)
		for a in 6:
			var u := Vector3.RIGHT.rotated(Vector3.UP, a * TAU / 6.0)
			var w := Vector3.RIGHT.rotated(Vector3.UP, (a + 1) * TAU / 6.0)
			for q in [top + Vector3(0, -0.01, 0), top + u * r + Vector3(0, 0.03, 0), top + w * r + Vector3(0, 0.03, 0)]:
				st.set_color(kl)
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(0, 1))
				st.add_vertex(q)
	return st.commit()


## Kattenstaart: hoge paarse aren.
static func _aar(kl: Color) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var st := _st()
	var gr := Color(0.11, 0.19, 0.05)
	for i in 6:
		var p := Vector3(rng.randf_range(-0.18, 0.18), 0, rng.randf_range(-0.18, 0.18))
		var ri := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var h := rng.randf_range(0.8, 1.35)
		_spriet(st, p, ri, h, 0.05, 0.012, gr, gr)
		for b in 6:
			_blad(st, p + Vector3(0, h * (0.12 + 0.08 * b), 0), ri.rotated(Vector3.UP, b * 2.4), 0.13, 0.03, gr, gr * 1.4, 0.4)
		for a in 3:
			var z := Vector3.RIGHT.rotated(Vector3.UP, a * PI / 3.0) * 0.026
			var v0 := p + ri * 0.02 + Vector3(0, h * 0.60, 0)
			var v1 := p + ri * 0.05 + Vector3(0, h * 1.04, 0)
			for q in [v0 - z, v0 + z, v1, v0 - z * 0.9, v0 + z * 0.9, v0 - Vector3(0, 0.04, 0)]:
				st.set_color(kl * rng.randf_range(0.8, 1.2))
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(0, 0.9))
				st.add_vertex(q)
	return st.commit()


## Gele lis: zwaardvormige bladeren met een paar gele bloemen.
static func _lis() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var st := _st()
	for i in 22:
		var r := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var kl := Color(0.10, 0.22, 0.05).lerp(Color(0.20, 0.32, 0.09), rng.randf())
		_spriet(st, r * rng.randf() * 0.16, r, rng.randf_range(0.6, 1.0), rng.randf_range(0.08, 0.28), 0.032, kl * 0.7, kl * 1.2)
	for i in 3:
		var top := Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(0.85, 1.05), rng.randf_range(-0.15, 0.15))
		for a in 3:
			var u := Vector3.RIGHT.rotated(Vector3.UP, a * TAU / 3.0 + i)
			_blad(st, top, u, 0.09, 0.06, Color(0.95, 0.72, 0.03), Color(0.98, 0.78, 0.05), 1.0)
	return st.commit()


## Drijvend blad met een inkeping, soms met een witte bloem.
static func _lelie(bloeit: bool) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for k in 5:
		var c := Vector3(rng.randf_range(-0.55, 0.55), 0.004 * k, rng.randf_range(-0.55, 0.55))
		var r := rng.randf_range(0.11, 0.19)
		var d := rng.randf() * TAU
		var kl := Color(0.045, 0.125, 0.03).lerp(Color(0.12, 0.20, 0.045), rng.randf())
		for a in 11:
			var u := Vector3.RIGHT.rotated(Vector3.UP, d + a * TAU * 0.94 / 11.0) * r
			var w := Vector3.RIGHT.rotated(Vector3.UP, d + (a + 1) * TAU * 0.94 / 11.0) * r
			for q in [c, c + u + Vector3(0, 0.008, 0), c + w + Vector3(0, 0.008, 0)]:
				st.set_color(kl if q == c else kl * 1.2)
				st.set_normal(Vector3.UP)
				st.add_vertex(q)
		if k == 0 and bloeit:
			for laag in 2:
				for a in 8:
					var u := Vector3.RIGHT.rotated(Vector3.UP, a * TAU / 8.0 + laag * 0.4)
					var z := Vector3(-u.z, 0, u.x) * 0.022
					var t := c + Vector3(0, 0.02, 0)
					var e := t + u * (0.085 - 0.03 * laag) + Vector3(0, 0.035 + 0.04 * laag, 0)
					for q in [t, t + u * 0.045 + z + Vector3(0, 0.02, 0), e, t, e, t + u * 0.045 - z + Vector3(0, 0.02, 0)]:
						st.set_color(Color(0.92, 0.90, 0.86) if laag == 0 else Color(0.95, 0.85, 0.55))
						st.set_normal(Vector3.UP)
						st.add_vertex(q)
	return st.commit()


# ------------------------------------------------------------------ huizen, grond en licht

const GEVEL_FUNC := "
float gladruis(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
"
## na de gewone gevel: echte baksteentinten, vuil, schaduw onder de goot en klimop
const GEVEL_NA := "
	float grof = gladruis(UV * 0.55 + v_pand.x * 90.0);
	float fijn_r = gladruis(UV * vec2(2.6, 1.7) + v_pand.x * 37.0);
	if (v_dak < 0.5) {
		float goot2 = v_maat.y;
		float muur = 1.0 - smoothstep(0.2, 0.5, ruw < 0.5 ? 1.0 : 0.0);
		if (v_kleur.r > v_kleur.b * 1.35) {
			// halfsteensverband: elke steen een eigen tint, een paar donker gebakken
			vec2 st = UV / vec2(0.215, 0.0625);
			st.x += 0.5 * mod(floor(st.y), 2.0);
			float hs = hash(floor(st) + v_pand.x * 17.0);
			float los = 1.0 - smoothstep(0.03, 0.12, max(w.x, w.y));
			vec3 oud = vec3(dot(c, vec3(0.35, 0.45, 0.20)));
			vec3 bak = mix(c, oud * vec3(1.55, 0.98, 0.72), 0.55);
			bak *= mix(1.0, mix(0.72, 1.22, hs), los * 0.8);
			bak = mix(bak, bak * vec3(0.55, 0.52, 0.58), step(0.90, hs) * los * 0.8);
			bak *= mix(0.80, 1.16, grof) * mix(0.90, 1.08, fijn_r);
			c = mix(c, bak, muur);
		} else {
			c *= mix(1.0, mix(0.86, 1.07, grof), muur);
		}
		c *= mix(1.0, 0.60, smoothstep(goot2 - 0.75, goot2 - 0.05, UV.y) * muur * step(2.0, goot2));
		float nat2 = 1.0 - smoothstep(0.0, 1.1, UV.y + 0.5 * fijn_r);
		c = mix(c, c * vec3(0.52, 0.58, 0.42), nat2 * 0.75 * muur);
		if (u_klimop > 0.0) {
			// klimop: groeit van onder af in banen omhoog en laat de ramen vrij
			float baan = gladruis(vec2(UV.x * 0.42 + v_pand.x * 61.0, 3.0));
			float top_k = goot2 * 1.05 * smoothstep(0.48, 0.80, baan) * u_klimop;
			float rand_k = top_k - UV.y + 1.1 * (gladruis(UV * 2.2) - 0.5) + 0.5 * (gladruis(UV * 9.0) - 0.5);
			float k = smoothstep(0.0, 0.10, rand_k) * muur * step(0.05, top_k);
			vec2 bc = UV * 9.0;
			vec2 bi = floor(bc);
			float bh = hash(bi + 5.0);
			float bl = 1.0 - smoothstep(0.25, 0.62, length(fract(bc) - 0.5 + 0.3 * (vec2(bh, hash(bi + 9.0)) - 0.5)));
			vec3 kg = mix(vec3(0.030, 0.070, 0.016), vec3(0.085, 0.165, 0.035), bh) * mix(0.45, 1.25, mix(0.6, bl, los_k(w))) * mix(0.7, 1.2, gladruis(UV * 1.3));
			c = mix(c, kg, k);
			ruw = mix(ruw, 0.55, k);
			licht *= 1.0 - k;
			n = normalize(n + (t * (bh - 0.5) + b * (hash(bi + 3.0) - 0.3)) * 0.9 * k * los_k(w));
		}
	} else {
		// dak: pannen niet allemaal even oud, mos in de lage hoeken
		vec2 pan = floor(UV / vec2(0.22, 0.30));
		float los = 1.0 - smoothstep(0.05, 0.25, max(w.x, w.y));
		c = mix(c, vec3(dot(c, vec3(0.4, 0.4, 0.2))) * vec3(1.35, 0.95, 0.78), 0.40);
		c *= mix(1.0, mix(0.72, 1.18, hash(pan + v_pand.x * 7.0)), los * 0.7) * mix(0.74, 1.12, grof);
		c = mix(c, vec3(0.075, 0.090, 0.030), smoothstep(0.58, 0.85, grof * 0.6 + fijn_r * 0.4) * 0.55);
	}
	ALBEDO = c;
"

func _huizen_en_grond(s: Dictionary) -> void:
	var gm: ShaderMaterial = Omgeving.gevel_mat
	var oud_g := gm.shader
	var sh := Shader.new()
	var code := oud_g.code
	code = code.replace("void vertex() {", GEVEL_FUNC + "\nuniform float u_klimop = 0.0;\nfloat los_k(vec2 w) { return 1.0 - smoothstep(0.03, 0.14, max(w.x, w.y)); }\nvoid vertex() {")
	code = code.replace("\tALBEDO = c;\n", GEVEL_NA)
	sh.code = code
	gm.shader = sh
	gm.set_shader_parameter("u_klimop", s["klimop"])
	var gr: ShaderMaterial = _main.world_builder.omgeving.grond_mat
	var oud_gr := gr.shader
	var sg := Shader.new()
	var k: Vector3 = s["grond"]
	sg.code = oud_gr.code.replace("vec3(0.105, 0.165, 0.045), vec3(0.070, 0.052, 0.028), vec3(0.060, 0.090, 0.028)",
		"vec3(%f, %f, %f), vec3(0.085, 0.070, 0.036), vec3(%f, %f, %f)" % [k.x, k.y, k.z, k.x * 0.7, k.y * 0.7, k.z * 0.7]).replace("k = mix(k, foto, 0.25);", "k = mix(k, foto, 0.12);").replace("vec3(0.130, 0.140, 0.075)", "vec3(%f, %f, %f)" % [k.x * 1.05, k.y * 0.92, k.z * 1.1])
	gr.shader = sg
	_oud["huizen"] = func() -> void:
		gm.shader = oud_g
		gr.shader = oud_gr


func _licht(s: Dictionary) -> void:
	var dag: RefCounted = _main.daylight
	var e: Environment = dag.atmosphere
	var oud := [e.tonemap_exposure, e.adjustment_saturation, e.adjustment_contrast, e.ambient_light_sky_contribution]
	_oud["licht"] = func() -> void:
		dag.golden_menu = false
		e.tonemap_exposure = oud[0]
		e.adjustment_saturation = oud[1]
		e.adjustment_contrast = oud[2]
	dag.period = -1
	dag.golden_menu = int(s["tijd"]) == 1      # het warme licht van het hoofdmenu
	dag.cloud_cover = s["wolk"]
	dag.sky_tick = 0.1
	var wind: float = _main.env.wind_speed
	dag.update(0.0001, _main.env, _main.water_sys, int(s["tijd"]))
	dag.sky_mat.set_shader_parameter("u_cover", s["wolk"])
	_main.sun.light_energy *= float(s["zon"])
	_main.sun.look_at_from_position(dag.direction * 40.0, Vector3.ZERO, Vector3.UP)
	e.tonemap_exposure = float(oud[0]) * float(s["belicht"])
	e.adjustment_saturation = s["verzadig"]
	e.adjustment_contrast = 1.07


## Het licht van nu, zoals het spel het standaard doet (golden hour).
static func licht_nu(main: Node) -> void:
	var dag: RefCounted = main.daylight
	dag.period = -1
	dag.cloud_cover = 0.36
	dag.sky_tick = 0.1
	dag.update(0.0001, main.env, main.water_sys, 1)
	main.sun.look_at_from_position(dag.direction * 40.0, Vector3.ZERO, Vector3.UP)
