class_name PontonBeeld
extends Node3D
## De drie oefenpontons van de zeilschool in beeld, naar de foto's van Victor. Waar ze liggen, hoe groot ze zijn en hoe ze
## draaien, zegt Pontons. Elk model ligt met de lange kant langs +X en y = 0 op het water.
##   groot    zwart kunststof (HDPE), lichte roostervloer, twee roestige spudpalen met een lier
##   banden   twee ronde stalen drijvers, stalen roosters, geverfde autobanden om op te mikken
##   klein    stalen bak met schuine koppen, twee bolders op elke hoek, houten mast
## Alle drie hebben een mast met de Nederlandse vlag, een zwarte bol en een toplicht dat in de schemering en 's nachts brandt.

const BANDEN := [Color(0.62, 0.07, 0.10), Color(0.93, 0.80, 0.10), Color(0.03, 0.03, 0.03), Color(0.80, 0.78, 0.74), Color(0.03, 0.36, 0.25),
	Color(0.05, 0.42, 0.85), Color(0.03, 0.03, 0.03), Color(0.80, 0.78, 0.74), Color(0.03, 0.36, 0.25), Color(0.62, 0.07, 0.10), Color(0.93, 0.80, 0.10)]
const BAND_R := 0.32
const MAP := "res://assets/pontons/"      # modellen en texturen van Poly Haven

var _pontons: Pontons
var _wind := NAN
var _tm: TerreinMaterialen
var _modellen: Array[Node3D] = []
var _vlaggen: Array[Node3D] = []
var _lampen: Array[Node3D] = []


func bouw(p: Pontons, tm: TerreinMaterialen) -> void:
	name = "Pontons"
	_pontons = p
	_tm = tm
	for i in Pontons.LIJST.size():
		var d := Pontons.LIJST[i]
		var g := Node3D.new()
		g.name = "Ponton_" + str(d["soort"])
		var tb := TerreinBouwer.new()
		match d["soort"]:
			"groot": _groot(g, tb, d["lang"] * 0.5, d["breed"] * 0.5, d["dek"])
			"banden": _banden(g, tb, d["lang"] * 0.5, d["breed"] * 0.5, d["dek"])
			"klein": _klein(g, tb, d["lang"] * 0.5, d["breed"] * 0.5, d["dek"])
		tb.klaar(g)
		g.position = Vector3(d["plek"].x, 0.0, d["plek"].y)
		add_child(g)
		_modellen.append(g)


func werk_bij(t := 0.0, wind_vec := Vector2.RIGHT) -> void:
	var nacht := Omgeving.lamp_mat != null and Omgeving.lamp_mat.emission_energy_multiplier > 0.0
	for l in _lampen:
		l.visible = nacht
	if _pontons.wind != _wind and not is_nan(_pontons.wind):
		_wind = _pontons.wind
		for n in _modellen:
			n.rotation.y = Pontons.yaw(_wind)
	for v in _vlaggen:
		v.global_rotation.y = -atan2(wind_vec.y, wind_vec.x) + sin(t * 1.3 + v.position.x) * 0.10


# ---------------------------------------------------------------- materialen

func _schil(verf: Color, roestig: float, ruw: float, metaal := 0.0) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/pontons/drijver.gdshader")
	s.set_shader_parameter("t_ruis", _tm.ruis)
	s.set_shader_parameter("t_roest", load(MAP + "rust_coarse_01_diff_1k.jpg"))
	s.set_shader_parameter("t_roest_arm", load(MAP + "rust_coarse_01_arm_1k.jpg"))
	s.set_shader_parameter("t_verf", load(MAP + "green_metal_rust_diff_1k.jpg"))
	s.set_shader_parameter("verf", verf)
	s.set_shader_parameter("roestig", roestig)
	s.set_shader_parameter("ruw", ruw)
	s.set_shader_parameter("metaal", metaal)
	return s


func _rooster(kleur: Color, maas: float, spijl: float, paneel: Vector2, metaal: float, ruw: float) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/pontons/rooster.gdshader")
	s.set_shader_parameter("t_ruis", _tm.ruis)
	s.set_shader_parameter("kleur", kleur)
	s.set_shader_parameter("maas", maas)
	s.set_shader_parameter("spijl", spijl)
	s.set_shader_parameter("paneel", paneel)
	s.set_shader_parameter("metaal", metaal)
	s.set_shader_parameter("ruw", ruw)
	return s


# ---------------------------------------------------------------- de drie pontons

func _groot(g: Node3D, tb: TerreinBouwer, l: float, b: float, h: float) -> void:
	var zwart := _schil(Color(0.028, 0.030, 0.034), 0.0, 0.42)
	var kunst := Schepen._m(Color(0.03, 0.032, 0.036), 0.5)
	var paal := _schil(Color(0.24, 0.11, 0.06), 0.9, 0.8)
	tb.doos(-l, l, 0.10, h - 0.02, -b, b, zwart)
	tb.doos(-l + 0.35, l - 0.35, -0.55, 0.10, -b + 0.25, b - 0.25, zwart)
	tb.doos(-l + 0.09, l - 0.09, h - 0.02, h, -b + 0.09, b - 0.09, _rooster(Color(0.47, 0.45, 0.41), 0.04, 0.42, Vector2(l * 2.0 / 6.0, b), 0.0, 0.9))
	for z: float in [-1.0, 1.0]:      # opstaande rand met klemmen
		tb.balk(Vector3(-l, h, z * (b - 0.045)), Vector3(l, h, z * (b - 0.045)), 0.09, 0.05, kunst)
		for k in 14:
			var x := lerpf(-l + 0.7, l - 0.7, k / 13.0)
			tb.balk(Vector3(x - 0.16, h + 0.045, z * (b - 0.05)), Vector3(x + 0.16, h + 0.045, z * (b - 0.05)), 0.07, 0.07, kunst)
			tb.doos(x - 0.05, x + 0.05, h - 0.18, h, z * b - 0.02, z * b + 0.02, kunst)
		for x: float in [-l + 0.3, -l * 0.34, l * 0.34, l - 0.3]:
			_bolder(tb, Vector3(x, h, z * (b - 0.28)), 0.085, 0.27, kunst)
	for x: float in [-1.0, 1.0]:
		tb.balk(Vector3(x * (l - 0.045), h, -b), Vector3(x * (l - 0.045), h, b), 0.09, 0.05, kunst)
		# spudpaal: staat in de bodem en steekt door een koker in het dek
		var sx := x * (l - 2.3)
		tb.buis(Vector3(sx, -3.0, 0.0), Vector3(sx, h + 2.05, 0.0), 0.14, 0.14, paal, 18)
		tb.buis(Vector3(sx, h + 2.05, 0.0), Vector3(sx, h + 2.11, 0.0), 0.21, 0.21, paal, 18)
		for k in 4:      # driehoekige schoren rond de koker
			var r := Vector3.RIGHT.rotated(Vector3.UP, PI * 0.5 * k + PI * 0.25)
			tb.balk(Vector3(sx, h, 0) + r * 0.36, Vector3(sx, h + 0.42, 0) + r * 0.18, 0.05, 0.12, kunst)
		tb.buis(Vector3(sx, h, 0.0), Vector3(sx, h + 0.42, 0.0), 0.19, 0.18, kunst, 16)
		tb.doos(sx - x * 0.56 - 0.13, sx - x * 0.56 + 0.13, h, h + 0.40, -0.15, 0.15, kunst)      # lier
		tb.buis(Vector3(sx - x * 0.56, h + 0.50, -0.13), Vector3(sx - x * 0.56, h + 0.50, 0.13), 0.11, 0.11, _tm.m.zink, 14)
		tb.balk(Vector3(sx - x * 0.56, h + 0.50, 0.15), Vector3(sx - x * 0.36, h + 0.50, 0.15), 0.03, 0.03, _tm.m.zink)
	_stootwil(tb, Vector3(-l - 0.12, h - 0.42, b - 0.7), Vector3(-l - 0.12, h - 0.40, b - 1.4), 0.12, _tm.m.tonblauw)
	_stootwil(tb, Vector3(-l - 0.20, h - 0.12, -b * 0.3), Vector3(-l - 0.20, h - 0.42, -b * 0.3), 0.20, Schepen._m(Color(0.12, 0.13, 0.15), 0.6))
	_bank(tb, Vector3(l * 0.32, h, 0.5))
	_mast(g, tb, Vector3(-0.6, h, 0.0), 4.7, _tm.m.zink, 0.045, kunst)


func _banden(g: Node3D, tb: TerreinBouwer, l: float, b: float, h: float) -> void:
	var roest := _schil(Color(0.15, 0.20, 0.17), 0.80, 0.6)
	var staal := _schil(Color(0.20, 0.21, 0.20), 0.35, 0.6, 0.3)
	var groen := _schil(Color(0.04, 0.22, 0.20), 0.30, 0.55)
	var r := 0.42
	var zb := b - r - 0.14      # de band steekt buiten de drijver uit
	for z: float in [-1.0, 1.0]:
		tb.buis(Vector3(-l, 0.02, z * zb), Vector3(l, 0.02, z * zb), r, r, roest, 28)
		for x: float in [-1.0, 1.0]:      # dichte koppen, iets bol
			tb.buis(Vector3(x * l, 0.02, z * zb), Vector3(x * (l + 0.06), 0.02, z * zb), r, r * 0.7, roest, 28)
			_bolder(tb, Vector3(x * (l - 0.32), r, z * zb), 0.10, 0.36, groen)
			_bolder(tb, Vector3(x * l * 0.36, r, z * (zb + 0.05)), 0.08, 0.30, roest)
		tb.balk(Vector3(-l + 0.6, h - 0.08, z * (zb + 0.08)), Vector3(l - 0.6, h - 0.08, z * (zb + 0.08)), 0.07, 0.10, staal)
	for k in 8:      # dwarsliggers
		var x := lerpf(-l + 0.65, l - 0.65, k / 7.0)
		tb.balk(Vector3(x, h - 0.09, -zb), Vector3(x, h - 0.09, zb), 0.08, 0.12, staal)
	tb.doos(-l + 0.6, l - 0.6, h - 0.035, h, -zb - 0.12, zb + 0.12, _rooster(Color(0.30, 0.32, 0.33), 0.033, 0.20, Vector2(1.0, 1.52), 0.55, 0.55))
	var tafel: Node3D = (load("res://assets/terrein/picknicktafel/picknicktafel.gltf") as PackedScene).instantiate()
	tafel.position = Vector3(0.4, h, -0.2)
	g.add_child(tafel)
	_mast(g, tb, Vector3(-2.7, h, 0.9), 4.6, _tm.m.zink, 0.045, staal)
	# autobanden aan beide lange kanten, allemaal een andere kleur
	var los: Node = (load(MAP + "autoband.gltf") as PackedScene).instantiate()
	var band: Mesh = (los.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	los.free()
	var maat := BAND_R / (band.get_aabb().size.x * 0.5)
	var hart := band.get_aabb().get_center()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = band
	mm.instance_count = BANDEN.size() * 2
	for i in mm.instance_count:
		var k := i % BANDEN.size()
		var z := -1.0 if i < BANDEN.size() else 1.0
		var x := lerpf(-l + 0.95, l - 0.75, k / float(BANDEN.size() - 1)) + sin(i * 2.4) * 0.09
		var kip := Basis(Vector3.RIGHT, -z * 0.12) * Basis(Vector3.BACK, i * 1.3) * Basis.from_scale(Vector3.ONE * maat)      # hangt tegen de bolle drijver
		mm.set_instance_transform(i, Transform3D(kip, Vector3(x, 0.20 + sin(i * 1.7) * 0.03, z * (b - 0.09)) - kip * hart))
		mm.set_instance_color(i, (BANDEN[k] as Color).srgb_to_linear())
		tb.buis(Vector3(x, 0.20 + BAND_R * 0.8, z * (b - 0.10)), Vector3(x, 0.41, z * (zb + 0.12)), 0.008, 0.008, _tm.m.touw, 5)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/pontons/band.gdshader")
	m.set_shader_parameter("t_ruis", _tm.ruis)
	for t: Array in [["t_kleur", "diff"], ["t_arm", "arm"], ["t_nor", "nor_gl"]]:
		m.set_shader_parameter(t[0], load(MAP + "old_tyre_%s_1k.jpg" % t[1]))
	mi.material_override = m
	g.add_child(mi)


func _klein(g: Node3D, tb: TerreinBouwer, l: float, b: float, h: float) -> void:
	var staal := _schil(Color(0.085, 0.092, 0.098), 0.16, 0.55, 0.2)
	var rand := _schil(Color(0.11, 0.12, 0.13), 0.10, 0.5, 0.2)
	var y0 := -0.35
	var in_ := 0.75      # de koppen lopen schuin naar binnen
	for z: float in [-1.0, 1.0]:
		tb.vlak([Vector3(-l, h, z * b), Vector3(l, h, z * b), Vector3(l - in_, y0, z * b), Vector3(-l + in_, y0, z * b)], Vector3(0, 0, z), staal)
		tb.balk(Vector3(-l, h, z * (b - 0.04)), Vector3(l, h, z * (b - 0.04)), 0.10, 0.08, rand)
		tb.balk(Vector3(-l + 0.3, h - 0.16, z * b), Vector3(l - 0.3, h - 0.16, z * b), 0.05, 0.05, rand)
	for x: float in [-1.0, 1.0]:
		tb.vlak([Vector3(x * l, h, -b), Vector3(x * l, h, b), Vector3(x * (l - in_), y0, b), Vector3(x * (l - in_), y0, -b)], Vector3(x * 0.76, -0.65, 0.0).normalized(), staal)
		tb.balk(Vector3(x * (l - 0.04), h, -b), Vector3(x * (l - 0.04), h, b), 0.10, 0.08, rand)
		for z: float in [-1.0, 1.0]:      # verstevigde hoeken en een bolder op elke hoek
			tb.balk(Vector3(x * (l - 0.02), h - 0.05, z * (b - 0.13)), Vector3(x * (l - 0.38), h - 0.42, z * (b - 0.13)), 0.28, 0.05, rand)
			_bolder(tb, Vector3(x * (l - 0.32), h, z * (b - 0.30)), 0.10, 0.30, staal)
	tb.doos(-l + 0.08, l - 0.08, h - 0.05, h, -b + 0.08, b - 0.08, staal)
	for x: float in [-1.0, 1.0]:      # ankerlijnen
		tb.buis(Vector3(x * (l - 0.3), h + 0.12, -x * (b - 0.3)), Vector3(x * (l + 1.7), -0.5, -x * (b + 0.4)), 0.016, 0.016, _tm.m.touw, 6)
	_mast(g, tb, Vector3(-l * 0.25, h, 0.0), 5.2, _tm.m.mastlak, 0.075, rand)


# ---------------------------------------------------------------- onderdelen

## Mast met een ra: aan de ene kant de vlag, aan de andere de zwarte bol, bovenin het toplicht.
func _mast(g: Node3D, tb: TerreinBouwer, voet: Vector3, hoog: float, m: Material, r: float, voet_m: Material) -> void:
	var top := voet + Vector3.UP * hoog
	tb.buis(voet, voet + Vector3.UP * 0.75, 0.17, 0.08, voet_m, 4)
	tb.buis(voet, top, r, r * 0.8, m, 14)
	var ra := voet + Vector3.UP * (hoog - 0.95)
	var arm := Vector3(0.85, 0.0, 0.0)
	tb.buis(ra - arm, ra + arm, r * 0.62, r * 0.62, m, 10)
	for s: float in [-1.0, 1.0]:
		tb.balk(ra + arm * 0.25 * s, ra - Vector3.UP * 0.25, 0.02, 0.05, m)
		var eind := ra + arm * 0.96 * s
		tb.buis(eind, voet + Vector3(0.05 * s, 1.0, 0.0), 0.007, 0.007, _tm.m.touw, 4)
	tb.buis(top, top + Vector3.UP * 0.07, 0.075, 0.075, _tm.m.mastgroen, 14)      # voet van het toplicht
	var bol := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.22
	bm.height = 0.44
	bol.mesh = bm
	bol.material_override = _tm.m.mastzwart
	bol.position = ra - arm * 0.96 - Vector3.UP * 0.55
	g.add_child(bol)
	_vlag(g, ra + arm * 0.96 - Vector3.UP * 0.75)
	_toplicht(g, top + Vector3.UP * 0.07)


func _vlag(g: Node3D, p: Vector3) -> void:
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/terrein/vlag.gdshader")
	var k := [Color.html("#ae1c28"), Color.html("#ffffff"), Color.html("#21468b")]
	for i in 3:
		fm.set_shader_parameter("k%d" % i, k[i])
	fm.set_shader_parameter("breed", 1.35)
	var doek := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(1.35, 0.9)
	q.orientation = PlaneMesh.FACE_Z
	q.subdivide_width = 14
	q.subdivide_depth = 6
	doek.mesh = q
	doek.material_override = fm
	doek.position.x = 0.69
	var spil := Node3D.new()
	spil.position = p
	spil.add_child(doek)
	g.add_child(spil)
	_vlaggen.append(spil)


## Wit rondom schijnend licht: een glazen bus, en als het schemert een gloed die ook van ver te zien is en een zwak schijnsel op dek.
func _toplicht(g: Node3D, p: Vector3) -> void:
	var glas := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.065
	c.bottom_radius = 0.065
	c.height = 0.16
	glas.mesh = c
	glas.material_override = _tm.m.lampglas
	glas.position = p + Vector3.UP * 0.08
	g.add_child(glas)
	var aan := Node3D.new()
	aan.position = glas.position
	aan.visible = false
	aan.add_child(Betonning.gloed(Color(1.0, 0.96, 0.85)))
	var o := OmniLight3D.new()
	o.light_color = Color(1.0, 0.94, 0.82)
	o.light_energy = 1.6
	o.omni_range = 9.0
	o.shadow_enabled = false
	o.distance_fade_enabled = true
	o.distance_fade_begin = 120.0
	aan.add_child(o)
	g.add_child(aan)
	_lampen.append(aan)


func _bolder(tb: TerreinBouwer, p: Vector3, r: float, h: float, m: Material) -> void:
	tb.buis(p, p + Vector3.UP * h, r, r, m, 14)
	tb.buis(p + Vector3.UP * h, p + Vector3.UP * (h + 0.03), r * 1.2, r * 1.1, m, 14)
	tb.buis(p + Vector3(-r * 1.8, h * 0.68, 0), p + Vector3(r * 1.8, h * 0.68, 0), r * 0.3, r * 0.3, m, 8)


func _stootwil(tb: TerreinBouwer, a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var l := (b - a) * 0.22
	tb.buis(a, a + l, r * 0.35, r, m, 14)
	tb.buis(a + l, b - l, r, r, m, 14)
	tb.buis(b - l, b, r, r * 0.35, m, 14)
	tb.buis(a, a + Vector3(0.18, 0.42, 0.0), 0.012, 0.012, _tm.m.touw, 5)


func _bank(tb: TerreinBouwer, p: Vector3) -> void:
	var m: Material = _tm.m.vers_hout
	for k in 3:
		tb.balk(p + Vector3(-0.85, 0.44, -0.18 + k * 0.17), p + Vector3(0.85, 0.44, -0.18 + k * 0.17), 0.14, 0.035, m)
		tb.balk(p + Vector3(-0.85, 0.60 + k * 0.15, 0.30 + k * 0.03), p + Vector3(0.85, 0.60 + k * 0.15, 0.30 + k * 0.03), 0.03, 0.11, m)
	for x: float in [-0.78, 0.78]:
		tb.balk(p + Vector3(x, 0.0, -0.22), p + Vector3(x, 0.42, -0.22), 0.06, 0.06, m)
		tb.balk(p + Vector3(x, 0.0, 0.24), p + Vector3(x, 0.98, 0.38), 0.06, 0.06, m)
