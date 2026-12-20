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
	7: "beslag", 8: "touw", 9: "antifouling", 10: "staaldraad", 11: "blok",
	12: "doft", 13: "vlonder",
}

## uv1_scale used once a real albedo map is in place (repeats per metre; a 1K wood set covers ~1-2 m)
const ECHTE_MAP_SCHAAL := {
	"oregon_pine": Vector3(0.8, 2.5, 1.0), "doft": Vector3(0.7, 1.5, 1.0),
	"vlonder": Vector3(0.6, 1.2, 1.0), "blok": Vector3(3.0, 3.0, 1.0),
	"casco_binnen": Vector3(1.0, 1.0, 1.0), "berghout_geel": Vector3(1.0, 1.0, 1.0),
}

static var _cache := {}


## Material for a palette index, or null if that index has no own material (caller falls back).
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
		_echte_maps(naam, m)
	elif m is ShaderMaterial:
		var nor := _vind(naam, ["normal_gl", "normal"])
		if nor != null:
			(m as ShaderMaterial).set_shader_parameter("u_huid", nor)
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


static func _effen(kleur: Color, ruw: float, metaal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = kleur
	m.roughness = ruw
	m.metallic = metaal
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


static func build(naam: String) -> Material:
	match naam:
		"casco_rood":
			var s := ShaderMaterial.new()
			s.shader = load("res://shaders/casco.gdshader")
			s.set_shader_parameter("u_kleur", ModelData.COL_HULL)
			s.set_shader_parameter("u_huid", _huid())
			return s
		"casco_binnen":
			return _verf(ModelData.COL_BEIGE, 0.35, 0.9, 0.08)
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
		"beslag":  # gegalvaniseerd / rvs
			return _effen(ModelData.COL_METAL, 0.28, 1.0)
		"staaldraad":
			return _effen(ModelData.COL_WIRE, 0.32, 1.0)
		"touw":
			return _effen(ModelData.COL_ROPE, 0.85, 0.0)
	return null


## Names of all materials (for tools/make_materials.gd)
static func alle_namen() -> Array:
	var out := []
	for k: int in PALET:
		out.append(PALET[k])
	return out
