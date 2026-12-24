class_name BoatMaterials
## Materials of the lelievlet (new 3D model): one reusable resource per kind of finish, in
## res://materials/<naam>.tres. Those files are made by tools/make_materials.gd from build() below
## (procedural fallbacks: noise wood grain, orange peel in the paint) and may be tweaked in the editor.
##
## Real CC0 maps: put them in res://materials/textures/<naam>/ as albedo.*, roughness.*, normal_gl.*
## (OpenGL normal map), ao.* or arm.* (Poly Haven AO/rough/metal packed), .jpg or .png. They replace
## the procedural textures automatically; see res://materials/LEESMIJ.md.
##
## The meshes have no UVs of their own: ModelData.get_part_surfaces() makes them in metres, with u
## along the grain. So uv1_scale = repeats per metre (x along the grain, y across it).

const MAP := "res://materials"

## palette index (ModelData) -> material name
const PALET := {
	0: "casco_rood", 1: "berghout_geel", 2: "casco_binnen", 3: "oregon_pine",
	7: "beslag", 8: "val", 9: "antifouling", 10: "staaldraad", 11: "blok",
	12: "doft", 13: "vlonder", 14: "beslag_rondhout", 15: "schoot",
}

## uv1_scale used once a real albedo map is in place (repeats per metre; a 1K wood set covers ~1-2 m)
const ECHTE_MAP_SCHAAL := {
	"oregon_pine": Vector3(0.8, 2.5, 1.0), "doft": Vector3(0.7, 1.5, 1.0),
	"vlonder": Vector3(0.6, 1.2, 1.0), "blok": Vector3(3.0, 3.0, 1.0),
	"casco_binnen": Vector3(1.0, 1.0, 1.0), "berghout_geel": Vector3(1.0, 1.0, 1.0),
}

static var _cache := {}


## Material for a palette index, or null if that index has no own material (caller falls back).
## Same material in another colour (e.g. the spar fittings in the colour of this boat's bak), cached per colour.
## Rompen in een andere kleur dan rood; WaterSystem geeft ze dezelfde golven en zon als casco_rood.
static var rompen: Array[ShaderMaterial] = []

## waterlijn: hoogte (m, in de boot) waaronder casco_rood antifouling wordt; NAN = die van de vlet.
## hoogte: hoogte (m, in de boot) van het draaipunt van een los onderdeel, zodat de waterlijn doorloopt op het roer.
static func in_kleur(naam: String, kleur: Color, waterlijn := NAN, hoogte := 0.0) -> Material:
	var key := "%s#%s#%s#%s" % [naam, kleur.to_html(false), waterlijn, hoogte]
	if _cache.has(key):
		return _cache[key]
	var m := haal(naam).duplicate()
	if m is BaseMaterial3D:
		(m as BaseMaterial3D).albedo_color = kleur
	elif naam == "casco_rood":
		(m as ShaderMaterial).set_shader_parameter("u_kleur", kleur)
		if not is_nan(waterlijn):
			(m as ShaderMaterial).set_shader_parameter("u_anti", waterlijn)
		(m as ShaderMaterial).set_shader_parameter("u_hoogte", hoogte)
		rompen.append(m)
	elif naam == "antislip":
		(m as ShaderMaterial).set_shader_parameter("u_kleur", kleur)
	_cache[key] = m
	return m


## Hetzelfde materiaal van in_kleur, maar dan in een andere kleur (waterlijn en hoogte blijven); null als m daar niet vandaan komt.
static func andere_kleur(m: Material, naam: String, oud: Color, nieuw: Color) -> Material:
	var begin := "%s#%s#" % [naam, oud.to_html(false)]
	for key: String in _cache.keys():
		if key.begins_with(begin) and _cache[key] == m:
			var deel := key.split("#")
			var n := in_kleur(naam, nieuw, float(deel[2]) if deel[2] != "nan" else NAN, float(deel[3]))
			if m is ShaderMaterial:
				(n as ShaderMaterial).set_shader_parameter("u_anti", (m as ShaderMaterial).get_shader_parameter("u_anti"))
			return n
	return null


static func voor_palet(index: int) -> Material:
	if not PALET.has(index):
		return null
	return haal(PALET[index])


## The shared material <naam>: the .tres if it exists, else built here; real maps applied on top.
static func haal(naam: String) -> Material:
	if _cache.has(naam):
		return _cache[naam]
	var pad := "%s/%s.tres" % [MAP, naam]
	var m: Material = load(pad) if ResourceLoader.exists(pad) else build(naam)
	if m is BaseMaterial3D:
		if naam == "beslag" and m.roughness_texture == null:
			# Mottled zinc, shared by every fitting. Imported maps take precedence.
			var zinc := Gradient.new()
			zinc.colors = PackedColorArray([Color(0.38, 0.38, 0.38), Color.WHITE])
			m.roughness_texture = _ruis_tex(_ruis(0.076, 136, 3), zinc)
			m.roughness = 0.51
			m.uv1_scale = Vector3(5, 5, 5)
			m.albedo_color = Color(0.72, 0.74, 0.76)
		if naam in ["oregon_pine", "doft", "vlonder"] and m.albedo_texture is NoiseTexture2D:
			# Add fine latewood fibres to the same seed in all three PBR channels.
			for tex in [m.albedo_texture, m.normal_texture, m.roughness_texture]:
				if tex is NoiseTexture2D and tex.noise is FastNoiseLite:
					tex.noise.fractal_octaves = 4
					tex.noise.fractal_gain = 0.38
			m.normal_scale = 0.16
			m.clearcoat_roughness = 0.36 if naam == "vlonder" else 0.21
		_echte_maps(naam, m)
	elif m is ShaderMaterial:
		var sm := m as ShaderMaterial
		var nor := _vind(naam, ["normal_gl", "normal", "nor_gl"])
		if nor == null and naam == "zeil" and sm.get_shader_parameter("u_weving") == null:
			sm.set_shader_parameter("u_weving", weving())
		if nor != null:
			sm.set_shader_parameter("u_weving" if naam == "zeil" else "u_huid", nor)
		var ruw := _vind(naam, ["roughness", "rough"])
		if ruw != null and naam == "zeil":
			sm.set_shader_parameter("u_ruw", ruw)
	_cache[naam] = m
	return m


static func _vind(naam: String, namen: Array) -> Texture2D:
	for n: String in namen:
		for ext: String in ["jpg", "png", "webp"]:
			var p := "%s/textures/%s/%s.%s" % [MAP, naam, n, ext]
			if ResourceLoader.exists(p):
				return load(p)
	return null


static func _echte_maps(naam: String, m: BaseMaterial3D) -> void:
	var alb := _vind(naam, ["albedo", "diff", "color"])
	if alb != null:
		m.albedo_texture = alb
		m.albedo_color = Color.WHITE
		m.uv1_scale = ECHTE_MAP_SCHAAL.get(naam, Vector3.ONE)
	var arm := _vind(naam, ["arm"])
	if arm != null:
		m.ao_enabled = true
		m.ao_texture = arm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness_texture = arm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.roughness = 1.0
	var ruw := _vind(naam, ["roughness", "rough"])
	if ruw != null:
		m.roughness_texture = ruw
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
		m.roughness = 1.0
	var ao := _vind(naam, ["ao"])
	if ao != null:
		m.ao_enabled = true
		m.ao_texture = ao
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	var nor := _vind(naam, ["normal_gl", "normal", "nor_gl"])
	if nor != null:
		m.normal_enabled = true
		m.normal_texture = nor


# ---------------------------------------------------------------- procedural definitions

static func _ruis(freq: float, seed_: int, octaven: int = 3) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.seed = seed_
	n.fractal_octaves = octaven
	return n


static func _ruis_tex(n: FastNoiseLite, kleuren: Gradient = null, normaal: bool = false, bult: float = 2.0) -> NoiseTexture2D:
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.noise = n
	t.generate_mipmaps = true
	if kleuren != null:
		t.color_ramp = kleuren
	if normaal:
		t.as_normal_map = true
		t.bump_strength = bult
	return t


## Wood: smooth noise through a banded ramp = year rings; stretched along the grain by uv1_scale.
static func _hout(basis: Color, licht: float, donker: float, lak: float, lak_ruw: float, ruw: float, seed_: int, schaal: Vector2) -> StandardMaterial3D:
	var g := Gradient.new()
	var stops := [0.0, 0.16, 0.27, 0.42, 0.55, 0.66, 0.8, 1.0]
	var tint := [licht, donker, licht, 1.0, donker, licht, 1.0, donker]
	g.offsets = PackedFloat32Array(stops)
	var cols := PackedColorArray()
	for f: float in tint:
		cols.append(Color(basis.r * f, basis.g * f, basis.b * f))
	g.colors = cols
	var n := _ruis(0.012, seed_, 2)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.albedo_texture = _ruis_tex(n, g)
	m.roughness = ruw
	var rg := Gradient.new()
	rg.offsets = PackedFloat32Array([0.0, 1.0])
	rg.colors = PackedColorArray([Color(0.7, 0.7, 0.7), Color(1.0, 1.0, 1.0)])
	m.roughness_texture = _ruis_tex(_ruis(0.012, seed_, 2), rg)
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	m.normal_enabled = true
	m.normal_texture = _ruis_tex(_ruis(0.012, seed_, 2), null, true, 3.0)
	m.normal_scale = 0.25
	m.clearcoat_enabled = lak > 0.0
	m.clearcoat = lak
	m.clearcoat_roughness = lak_ruw
	m.uv1_scale = Vector3(schaal.x, schaal.y, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


## Orange peel in the paint: fine noise as a very weak normal map (mipmaps flatten it far away).
static func _huid() -> NoiseTexture2D:
	return _ruis_tex(_ruis(0.06, 77, 2), null, true, 1.5)


static func _verf(kleur: Color, ruw: float, lak: float, lak_ruw: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = kleur
	m.metallic = 0.0
	m.roughness = ruw
	m.clearcoat_enabled = true
	m.clearcoat = lak
	m.clearcoat_roughness = lak_ruw
	m.normal_enabled = true
	m.normal_texture = _huid()
	m.normal_scale = 0.12
	m.uv1_scale = Vector3(3.0, 3.0, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


## Rope (shaders/lijn.gdshader): soort 0 = laid (3 strands), 1 = braided; slag = lay length (m).
static func _lijn(kleur: Color, soort: int, slag: float, ruw: float, glans: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/lijn.gdshader")
	m.set_shader_parameter("u_kleur", kleur)
	m.set_shader_parameter("u_soort", soort)
	m.set_shader_parameter("u_slag", slag)
	m.set_shader_parameter("u_ruw", ruw)
	m.set_shader_parameter("u_glans", glans)
	return m


## Same rope material for the unit cylinders of the moving ropes (along = vertex y times the scale).
static func lijn_cilinder(naam: String) -> Material:
	var key := naam + "#cil"
	if _cache.has(key):
		return _cache[key]
	var m := haal(naam).duplicate()
	if m is ShaderMaterial:
		(m as ShaderMaterial).set_shader_parameter("u_cilinder", true)
	_cache[key] = m
	return m


static func _effen(kleur: Color, ruw: float, metaal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = kleur
	m.roughness = ruw
	m.metallic = metaal
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


## Plain weave. Longitudinal and transverse yarns pass over and under
## alternately. Bake a periodic normal tile once, with mipmaps for distant sails.
static func _yarn(x: float, y: float) -> float:
	var top := 0.5 + 0.5 * cos(PI*x) * cos(PI*y)
	var warp := pow(maxf(0.0, 0.5 + 0.5*cos(TAU*x)), 0.65)
	var weft := pow(maxf(0.0, 0.5 + 0.5*cos(TAU*y)), 0.72)
	return lerpf(weft * 0.88, warp, top)


static func weving() -> ImageTexture:
	const N := 128
	var img := Image.create_empty(N, N, false, Image.FORMAT_RGB8)
	const STEP := 16.0 / N
	for j in N:
		for i in N:
			var x := i * STEP
			var y := j * STEP
			var dx := _yarn(x-STEP,y) - _yarn(x+STEP,y)
			var dy := _yarn(x,y-STEP) - _yarn(x,y+STEP)
			var v := Vector3(dx,dy,1.0).normalized()
			img.set_pixel(i,j,Color(v.x*0.5+0.5,v.y*0.5+0.5,v.z*0.5+0.5))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func build(naam: String) -> Material:
	match naam:
		"zeil":
			var z := ShaderMaterial.new()
			z.shader = load("res://shaders/zeil.gdshader")
			z.set_shader_parameter("u_weving", weving())
			return z
		"casco_rood":
			var s := ShaderMaterial.new()
			s.shader = load("res://shaders/casco.gdshader")
			s.set_shader_parameter("u_kleur", ModelData.COL_HULL)
			s.set_shader_parameter("u_huid", _huid())
			return s
		"casco_binnen":
			return _verf(ModelData.COL_BEIGE, 0.35, 0.9, 0.08)
		"antislip":  # verf met korrels erin, voor een dek waar je op loopt
			var k := ShaderMaterial.new()
			k.shader = load("res://shaders/antislip.gdshader")
			k.set_shader_parameter("u_korrel", _ruis_tex(_ruis(0.16, 95, 2), null, true, 6.0))
			k.set_shader_parameter("u_vlek", _ruis_tex(_ruis(0.012, 96, 4)))
			return k
		"berghout_geel":
			return _verf(ModelData.COL_STRIPE, 0.32, 0.9, 0.08)
		"antifouling":
			var a := _effen(ModelData.COL_BLACK, 0.55, 0.0)
			a.clearcoat_enabled = true
			a.clearcoat = 0.25
			a.clearcoat_roughness = 0.35
			return a
		"oregon_pine":  # mast, giek, gaffel, helmstok, roeren: honing/amber, blank gelakt
			return _hout(ModelData.COL_WOOD, 1.12, 0.78, 0.9, 0.12, 0.45, 11, Vector2(0.7, 7.0))
		"doft":  # warmbruin gelakt
			return _hout(ModelData.COL_THWART, 1.15, 0.72, 0.8, 0.15, 0.5, 23, Vector2(0.8, 7.0))
		"vlonder":  # donkerder, gebruikt: minder lak
			return _hout(ModelData.COL_FLOOR, 1.12, 0.7, 0.35, 0.3, 0.6, 37, Vector2(0.8, 7.0))
		"blok":  # houten blokken
			return _hout(ModelData.COL_BLOCK, 1.1, 0.75, 0.9, 0.12, 0.45, 41, Vector2(3.0, 18.0))
		"beslag_rondhout":  # staal op mast en giek, hoogglans geverfd in de kleur van de bak
			return _verf(ModelData.COL_SPARFIT, 0.3, 1.0, 0.06)
		"beslag":  # gegalvaniseerd / rvs
			return _effen(ModelData.COL_METAL, 0.28, 1.0)
		"staaldraad":
			return _effen(ModelData.COL_WIRE, 0.32, 1.0)
		"touw":
			return _effen(ModelData.COL_ROPE, 0.85, 0.0)
		"val":  # geslagen polypropyleen, licht bruin
			return _lijn(ModelData.COL_ROPE, 0, 0.024, 0.55, 0.35)
		"schoot":  # gevlochten schootlijn, wit met blauwe vakjes
			var sc := _lijn(ModelData.COL_SHEET, 1, 0.03, 0.6, 0.25)
			sc.set_shader_parameter("u_stippen", 0.22)
			return sc
		"marl":  # dun geslagen wit nylon
			return _lijn(Color(0.95, 0.94, 0.91), 0, 0.009, 0.42, 0.55)
	return null


## Names of all materials (for tools/make_materials.gd)
static func alle_namen() -> Array:
	var out := ["zeil", "marl", "touw"]
	for k: int in PALET:
		out.append(PALET[k])
	return out
