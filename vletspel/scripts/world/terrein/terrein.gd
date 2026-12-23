class_name Terrein
extends Node3D
## Zet het terrein van Maasgroep 18 in elkaar: materialen, tegels en gras, gebouwen, bomen en losse spullen.
## Deze node staat in de assen van de goedgekeurde 3D-schets: X = d (het water op), Z = a - SCHETS_A, y = 0 op de tegels.
## Hoeveel details er komen bepaalt Grafisch (beeldkwaliteit). Gebouwd door MaasgroepBuilder.

const INHAM := Vector4(-14.0, 0.0, 6.5, 10.5)    # d0, d1, z0, z1 van het haventje

const Laadscherm := preload("res://scripts/ui/laadscherm.gd")
var mats: TerreinMaterialen
var grond_mat: ShaderMaterial


func bouw(site: MaasgroepSite, lake: LakeData, materialen: TerreinMaterialen) -> void:
	name = "TerreinMaasgroep"
	mats = materialen
	transform = Transform3D(Basis.IDENTITY, Vector3(0, MaasgroepSite.QUAY_H, MaasgroepSite.SCHETS_A))
	var wereld := site.site_xform() * transform
	RenderingServer.global_shader_parameter_set("terrein_mat", Projection(wereld))
	RenderingServer.global_shader_parameter_set("terrein_inv", Projection(wereld.affine_inverse()))
	var ruis := FastNoiseLite.new()
	ruis.seed = 3
	ruis.frequency = 0.05
	var masker := TerreinGroen.masker(ruis)
	var mt := ImageTexture.create_from_image(masker)
	_grond(mt)
	await Laadscherm.adem("Scoutingterrein bouwen")
	Hoofdgebouw.new().maak(self, mats)
	await Laadscherm.adem("Scoutingterrein bouwen")
	Bijgebouwen.new().maak(self, mats)
	await Laadscherm.adem("Scoutingterrein bouwen")
	Erf.new().maak(self, mats, grond_mat, wereld)
	await Laadscherm.adem("Scoutingterrein bouwen")
	_helling_en_poort()
	if int(Grafisch.wil("sprieten")) > 0:
		var gm := ShaderMaterial.new()
		gm.shader = load("res://shaders/terrein/gras.gdshader")
		gm.set_shader_parameter("t_mask", mt)
		gm.set_shader_parameter("t_ruis", mats.ruis)
		gm.set_shader_parameter("gebied", TerreinGroen.GEBIED)
		TerreinGroen.gras(self, gm, masker)
		await Laadscherm.adem("Scoutingterrein bouwen")
		if Grafisch.wil("bloemen"):
			TerreinGroen.bloemetjes(self, masker, ruis)
		_onkruid()
	await Laadscherm.adem("Scoutingterrein bouwen")
	TerreinGroen.bomen(self, wereld, mats.ruis, func(x: float, z: float) -> float:
		if x > MaasgroepSite.D0:
			return 0.0
		var p := wereld * Vector3(x, 0, z)
		return lake.ground_h(p.x, p.z, lake.land_sdf(p.x, p.z)) - MaasgroepSite.QUAY_H - 0.1)
	await Laadscherm.adem("Scoutingterrein bouwen")
	_model("picknicktafel", Vector3(-32.0, 0.0, -0.6), 0.0)
	_model("vuurplaats", Vector3(-33.0, 0.0, 6.6), 0.6)
	_model("vuurplaats", Vector3(-4.3, 0.0, -19.8), 0.0, 1.5)     # Stella Maris
	if Grafisch.wil("spiegel"):
		var rp := ReflectionProbe.new()
		rp.position = Vector3(-27, 2.2, 1.5)
		rp.size = Vector3(26, 14, 26)
		rp.max_distance = 60.0
		rp.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		rp.update_mode = ReflectionProbe.UPDATE_ONCE
		add_child(rp)


## Terreinplaat met tegels en grasvelden, met het haventje uitgespaard.
func _grond(masker: Texture2D) -> void:
	var g := ShaderMaterial.new()
	g.shader = load("res://shaders/terrein/grond.gdshader")
	for q in [["t_tegel", "grindbeton_kleur"], ["t_tegel_n", "grindbeton_normaal"], ["t_gras", "grasgrond_kleur"], ["t_gras_n", "grasgrond_normaal"]]:
		g.set_shader_parameter(q[0], TerreinMaterialen.tex(q[1] + ".jpg"))
	g.set_shader_parameter("t_mask", masker)
	g.set_shader_parameter("t_ruis", mats.ruis)
	g.set_shader_parameter("gebied", TerreinGroen.GEBIED)
	g.set_shader_parameter("spriet", 1.0 if int(Grafisch.wil("sprieten")) > 0 else 0.0)
	g.set_shader_parameter("gras_ver", maxf(Grafisch.wil("gras_ver"), 1.0))
	g.set_shader_parameter("fijn", Grafisch.wil("detail"))
	grond_mat = g
	var w := MaasgroepSite.WALL_T
	var z0 := MaasgroepSite.A0 - MaasgroepSite.SCHETS_A
	var z1 := MaasgroepSite.A1 - MaasgroepSite.SCHETS_A
	for v in [[MaasgroepSite.D0, -w, z0, INHAM.z - w], [MaasgroepSite.D0, -w, INHAM.w + w, z1], [MaasgroepSite.D0, INHAM.x - w, INHAM.z - w, INHAM.w + w]]:
		var bm := BoxMesh.new()
		bm.size = Vector3(v[1] - v[0], 1.5, v[3] - v[2])
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = g
		mi.position = Vector3((v[0] + v[1]) * 0.5, -0.75, (v[2] + v[3]) * 0.5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _helling_en_poort() -> void:
	var b := TerreinBouwer.new()
	var m := mats.m
	# betonnen botenhelling het water in, met twee rails voor de kar
	var kop: float = INHAM.x
	var eind := MaasgroepSite.SLIP_EIND
	var diep := MaasgroepSite.slip_h(eind) - MaasgroepSite.QUAY_H
	var schuin := Vector3(MaasgroepSite.SLIP_STEIL, 1, 0).normalized()
	b.vlak([Vector3(kop, 0.0, INHAM.z), Vector3(kop, 0.0, INHAM.w), Vector3(eind, diep, INHAM.w), Vector3(eind, diep, INHAM.z)], schuin, m.beton)
	b.doos(-20.8, kop, -0.3, 0.012, INHAM.z, INHAM.w, m.beton)
	var roest := TerreinMaterialen.std(Color(0.30, 0.17, 0.11), 0.75, 0.5)
	for k in [-1.0, 1.0]:
		var z: float = MaasgroepSite.SLIP_A - MaasgroepSite.SCHETS_A + MaasgroepSite.SLIP_SPOOR * k
		# U-profiel: twee staande randen waar het wiel tussen loopt
		for r in [-0.11, 0.11]:
			b.balk(Vector3(MaasgroepSite.VLAGGENMAST_D, 0.02, z + r), Vector3(kop, 0.02, z + r), 0.02, 0.05, roest)
			b.balk(Vector3(kop, 0.02, z + r), Vector3(eind, diep + 0.02, z + r), 0.02, 0.05, roest)
	# het Langepad langs de poort, en de poort zelf (opengeslagen vleugels)
	b.doos(-52.0, -48.6, -0.02, 0.01, -14.0, 32.0, m.asfalt)
	b.doos(-48.6, -47.0, -0.02, 0.008, 6.4, 9.6, m.asfalt)
	for z in [6.35, 9.65]:
		b.doos(-47.08, -46.92, 0, 2.35, z - 0.08, z + 0.08, m.staal)
		for y in [0.15, 1.95]:
			b.doos(-46.9, -45.4, y - 0.025, y + 0.025, z - 0.02, z + 0.02, m.staal)
		for i in 13:
			b.doos(-46.88 + i * 0.12, -46.86 + i * 0.12, 0.15, 1.95, z - 0.01, z + 0.01, m.staal)
	# lantaarnpaal bij de poort
	b.buis(Vector3(-48.0, 0, 3.4), Vector3(-48.0, 5.6, 3.4), 0.07, 0.05, m.zink)
	b.doos(-48.2, -47.3, 5.55, 5.68, 3.28, 3.52, m.zink)
	b.doos(-47.12, -47.06, 1.36, 1.74, 4.15, 6.25, m.bord)
	b.klaar(self)
	var l := Label3D.new()
	l.text = "Scouting Maasgroep 18"
	l.font_size = 72
	l.pixel_size = 0.0021
	l.modulate = Color(0.92, 0.90, 0.82)
	l.outline_modulate = Color(0.08, 0.12, 0.08)
	l.shaded = true
	l.position = Vector3(-47.14, 1.55, 5.2)
	l.rotation.y = -PI * 0.5
	add_child(l)


func _onkruid() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var p := []
	for i in 420:
		match rng.randi() % 5:
			0: p.append(Vector3(rng.randf_range(-39, -30.4), 0, -3.24))
			1: p.append(Vector3(rng.randf_range(-26.2, -23), 0, -4.14))
			2: p.append(Vector3(-20.78, 0, rng.randf_range(-2.2, 1.2)))
			3: p.append(Vector3(rng.randf_range(-47, -36.5), 0, 9.95))
			4: p.append(Vector3(rng.randf_range(-47, -40.7), 0, 4.06))
	TerreinGroen.onkruid(self, p, rng)


func _model(naam: String, pos: Vector3, draai: float, maat := 1.0) -> void:
	var sc: PackedScene = load("res://assets/terrein/%s/%s.gltf" % [naam, naam])
	if sc == null:
		return
	var n: Node3D = sc.instantiate()
	n.position = pos
	n.rotation.y = draai
	n.scale = Vector3.ONE * maat
	add_child(n)
