class_name TerreinMaterialen
extends RefCounted
## Alle materialen van het terrein: foto-textures (CC0, zie assets/terrein/LICENTIES.md) met vuil, lekstrepen en
## slijtage in de shaders van shaders/terrein/. `m` is een Dictionary naam -> Material.

const MAP := "res://assets/terrein/"

var m := {}
var ruis: Texture2D
var lek: Texture2D


static func tex(naam: String) -> Texture2D:
	return load(MAP + naam)


func _init() -> void:
	ruis = tex("ruis.png")
	lek = tex("lek.jpg")
	var kiezel := Color(0.97, 1.01, 1.07)
	m.kiezel = wand("grindbeton", 1.3, kiezel, {"vuil_onder": 0.75, "vuil_boven": 0.38, "nrm": 1.3})
	m.plint = wand("beton", 2.4, Color(0.80, 0.82, 0.84), {"vuil_onder": 0.9})
	m.beton = wand("beton", 3.0, Color(1.05, 1.03, 0.98), {"vuil_onder": 0.0})
	m.planken = wand("planken", 2.2, Color.WHITE, {"vuil_onder": 0.5})
	m.planken_bruin = wand("planken", 2.6, Color(0.95, 0.74, 0.56), {"vuil_onder": 0.6, "vuil_boven": 0.2, "top_y": 3.2})
	m.dek = wand("planken", 1.6, Color(1.05, 1.06, 1.04), {})
	m.beschoeiing = wand("planken", 1.8, Color(0.62, 0.52, 0.42), {})
	m.golf_groen = wand("golfplaat", 2.4, Color(0.80, 0.68, 1.22), {"arm": false, "ruw": 0.6, "vuil_onder": 0.6, "vuil_boven": 0.3})
	# hout
	m.rood = hout(Color(0.42, 0.115, 0.095), {"ruw": 0.60, "nerf": 1.0, "slijt": 0.12, "plank": 0.215, "naad": 0.55})
	m.roodlat = hout(Color(0.46, 0.115, 0.10), {"ruw": 0.62, "nerf": 1.0, "slijt": 0.2})
	m.deurdeel = hout(Color(0.40, 0.115, 0.095), {"ruw": 0.60, "nerf": 1.1, "slijt": 0.22, "plank": 0.11, "naad": 1.0})
	m.deurrood = hout(Color(0.36, 0.115, 0.11), {"ruw": 0.72, "nerf": 1.1, "slijt": 0.35, "vuil_onder": 0.6})
	m.kozijn = hout(Color(0.29, 0.15, 0.115), {"ruw": 0.78, "nerf": 1.4, "slijt": 0.45})
	m.bruinplaat = hout(Color(0.30, 0.085, 0.055), {"ruw": 0.75, "nerf": 0.9, "slijt": 0.2, "plank": 0.14, "naad": 0.9})
	m.wit = hout(Color(0.80, 0.80, 0.77), {"ruw": 0.6, "nerf": 0.5, "slijt": 0.12, "kaal": Color(0.5, 0.47, 0.42)})
	m.bord = hout(Color(0.34, 0.17, 0.075), {"ruw": 0.7, "nerf": 1.6, "slijt": 0.15})
	m.paal = hout(Color(0.26, 0.19, 0.13), {"ruw": 0.9, "nerf": 1.6, "slijt": 0.5, "vuil_onder": 0.0})
	m.deurgroen = hout(Color(0.10, 0.28, 0.18), {"ruw": 0.7, "nerf": 0.8, "slijt": 0.25, "plank": 0.18, "naad": 1.0})
	m.loodsgroen = hout(Color(0.035, 0.115, 0.080), {"ruw": 0.7, "nerf": 0.7, "slijt": 0.2, "plank": 0.18, "naad": 1.0})
	m.rondhout = hout(Color(0.33, 0.235, 0.15), {"ruw": 0.9, "nerf": 1.6, "slijt": 0.45})
	m.vers_hout = hout(Color(0.60, 0.43, 0.24), {"ruw": 0.85, "nerf": 1.3, "slijt": 0.2})
	m.oud_hout = hout(Color(0.40, 0.40, 0.30), {"ruw": 0.95, "nerf": 1.8, "slijt": 0.6})
	m.mastlak = hout(Color(0.46, 0.225, 0.075), {"ruw": 0.38, "nerf": 1.3, "slijt": 0.25})
	# plaatwerk en glad
	m.dak_mos = wand("", 1, Color(0.33, 0.36, 0.30), {"ruw": 0.9})
	m.grijsbeton = wand("grindbeton", 0.8, Color(0.86, 0.86, 0.80), {"vuil_onder": 0.3, "nrm": 1.2})
	m.roest = std(Color(0.26, 0.13, 0.085), 0.85, 0.2)
	m.tonblauw = std(Color(0.02, 0.14, 0.62), 0.4)
	m.touw = std(Color(0.66, 0.63, 0.55), 0.95)
	m.mastzwart = std(Color(0.045, 0.05, 0.05), 0.7)
	m.mastgroen = std(Color(0.10, 0.17, 0.15), 0.6)
	m.geel = std(Color(0.85, 0.62, 0.04), 0.5)
	m.betonplex = std(Color(0.13, 0.08, 0.06), 0.55)
	m.karton = std(Color(0.52, 0.36, 0.20), 0.95)
	m.oranje = std(Color(0.95, 0.24, 0.03), 0.6)
	m.dak = wand("", 1, Color(0.285, 0.33, 0.35), {"ruw": 0.42})
	m.eterniet = wand("", 1, Color(0.47, 0.50, 0.53), {"ruw": 0.85})
	m.wittent = std(Color(0.90, 0.90, 0.88), 0.7)
	m.dakonder = std(Color(0.55, 0.56, 0.56), 0.8)
	m.naad = std(Color(0.30, 0.30, 0.29), 0.95)
	m.donker = std(Color(0.07, 0.07, 0.07), 0.9)
	m.kop = std(Color(0.45, 0.10, 0.09), 0.5, 0.3)
	m.pijp = std(Color(0.80, 0.80, 0.77), 0.5)
	m.rvs = std(Color(0.62, 0.62, 0.60), 0.42, 0.8)
	m.zink = std(Color(0.70, 0.72, 0.74), 0.45, 0.75)
	m.staal = std(Color(0.10, 0.11, 0.11), 0.5, 0.6)
	m.vloer = std(Color(0.55, 0.46, 0.36), 0.5)
	m.binnen = std(Color(0.66, 0.60, 0.52), 0.9)
	m.gordijn = std(Color(0.80, 0.83, 0.81), 0.85)
	m.lampglas = std(Color(0.95, 0.95, 0.92), 0.15)
	m.zonnepaneel = std(Color(0.018, 0.022, 0.035), 0.10, 0.2)
	m.glasdicht = std(Color(0.12, 0.15, 0.17), 0.04, 0.3)
	m.rubber = std(Color(0.03, 0.03, 0.03), 0.9)
	m.asfalt = wand("beton", 3.5, Color(0.36, 0.36, 0.37), {})
	var g := ShaderMaterial.new()
	g.shader = load("res://shaders/terrein/glas.gdshader")
	m.glas = g


## Muurmateriaal: texture in terrein-assen, zonder UV's. `maat` = meters per herhaling.
func wand(naam: String, maat: float, tint: Color, o := {}) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/terrein/wand.gdshader")
	var arm := bool(o.get("arm", true))
	s.set_shader_parameter("met_tex", naam != "")
	s.set_shader_parameter("met_arm", arm)
	s.set_shader_parameter("fijn", naam != "" and bool(Grafisch.wil("detail")))
	if naam != "":
		s.set_shader_parameter("t_col", tex(naam + "_kleur.jpg"))
		s.set_shader_parameter("t_nrm", tex(naam + "_normaal.jpg"))
		if arm:
			s.set_shader_parameter("t_arm", tex(naam + "_arm.jpg"))
	s.set_shader_parameter("maat", maat)
	s.set_shader_parameter("tint", tint)
	s.set_shader_parameter("t_ruis", ruis)
	s.set_shader_parameter("t_lek", lek)
	for k in o:
		if k != "arm":
			s.set_shader_parameter(k, o[k])
	return s


## Geschilderd hout met nerf; werkt op de UV's van TerreinBouwer.
func hout(tint: Color, o := {}) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/terrein/hout.gdshader")
	s.set_shader_parameter("tint", tint)
	s.set_shader_parameter("t_ruis", ruis)
	for k in o:
		s.set_shader_parameter(k, o[k])
	return s


static func std(c: Color, ruw: float, metaal := 0.0) -> StandardMaterial3D:
	var s := StandardMaterial3D.new()
	s.albedo_color = c
	s.roughness = ruw
	s.metallic = metaal
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	return s


## Afgeschuinde randen per houtsoort (m), voor TerreinBouwer.facet.
func facetten() -> Dictionary:
	if not Grafisch.wil("detail"):
		return {}
	return {m.kozijn: 0.007, m.deurrood: 0.006, m.wit: 0.006, m.bord: 0.012, m.roodlat: 0.008, m.deurgroen: 0.006, m.paal: 0.012}
