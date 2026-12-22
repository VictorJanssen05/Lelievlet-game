class_name ThorBuilder
extends RefCounted
## Sleepboot Thor uit het 3D-model (data/thor.bin), met verf in RAL-kleuren, gelakt hout, een draaiende schroef, een
## werkend roer, een deur die open kan en een stuurstand (stuurwiel, handel, toerenteller, kompas).
## Assen: +X = boeg, +Y = omhoog, +Z = stuurboord; 0 = zwaartepunt op de waterlijn.

const ROOD := Color("#bb1e10")        # RAL 3020 verkeersrood: romp
const IVOOR := Color("#e6d2b5")       # RAL 1015 licht ivoor: opbouw
const DEK := Color("#e9e0d2")         # RAL 9001 crèmewit: dek, met antislip
const ONDER := Color("#808076")       # RAL 7023 betongrijs: antifouling
const VLOER := Color("#928e85")       # RAL 7030 steengrijs: kuipvloer, met antislip
const ZWART := Color("#0e0e10")       # RAL 9005 gitzwart: sleepbeting
const WIT := Color("#f1ede1")         # RAL 9010 zuiver wit
const GEEL := Color("#f9a900")        # RAL 1003 signaalgeel
const KUSSEN := Color("#1f3855")      # donkerblauw kunstleer

## Stuurstand (boot-lokaal, m): stuurwiel op het dashboard, plek en ooghoogte van de stuurman
const WIEL := Vector3(0.545, 0.80, 0.53)
const WIEL_R := 0.19
const HANDEL := Vector3(0.70, 1.02, 0.85)
const STUURPLEK := Vector3(0.27, 0.06, 0.53)
const OOG := Vector3(0.36, 1.71, 0.53)   # net boven de roede van de klapramen
## De deur in de achterwand van de kajuit
const WAND_X := -0.21
const DEUR_Z := [-1.02, -0.35]
const DEUR_OPEN := deg_to_rad(-105.0)

var g := Node3D.new()
var deur := Node3D.new()
var schroef := Node3D.new()
var roer := Node3D.new()
var _wiel := Node3D.new()
var _handel := Node3D.new()
var _naald: Node3D
var _roos: Node3D
var _mats := {}
## andere verf (Stella Maris): materiaalnaam -> kleur; dan ook zonder naam op het bord
var _verf_anders := {}


func build(verf_anders := {}) -> Node3D:
	_verf_anders = verf_anders
	g.name = "Thor" if verf_anders.is_empty() else "Sleper"
	g.add_to_group(BoatBuilder.GROEP)     # de watershader houdt het meer buiten de romp
	g.set_meta("thor", true)
	_materialen()
	for naam: String in _verf_anders:
		(_mats[naam] as StandardMaterial3D).albedo_color = _verf_anders[naam]
	if not _verf_anders.is_empty():
		_mats["letter"] = _mats["mahonie"]      # het is niet de Thor: naambord blank
	_deel("vast", g)
	for d: Array in [["deur", deur], ["schroef", schroef], ["roer", roer]]:
		(d[1] as Node3D).name = str(d[0]).capitalize()
		(d[1] as Node3D).position = ThorData.draaipunt(d[0])
		g.add_child(d[1])
		_deel(d[0], d[1])
	_stuurstand()
	return g


func _deel(naam: String, ouder: Node3D) -> void:
	var am := ThorData.mesh(naam)
	# glas apart: dat werpt geen schaduw
	var dicht := ArrayMesh.new()
	var glas := ArrayMesh.new()
	for i in am.get_surface_count():
		var doel := glas if am.surface_get_name(i) == "glas" else dicht
		doel.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, am.surface_get_arrays(i))
		doel.surface_set_material(doel.get_surface_count() - 1, _mats[am.surface_get_name(i)])
	for m: ArrayMesh in [dicht, glas]:
		if m.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = MeshLod.maak(m)
		if m == glas:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ouder.add_child(mi)


# ------------------------------------------------------------------ verf en hout
static func _ruis(freq: float, sterkte: float, oct := 2) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = freq
	n.fractal_octaves = oct
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = sterkte
	t.generate_mipmaps = true
	t.noise = n
	return t


## Hoogglans scheepslak op staal: egale kleur, blanke laag erover en een heel lichte rolstructuur.
static func _verf(c: Color, ruw: float, lak: float, huid: Texture2D, schaal: float, sterkte: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = ruw
	if lak > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = lak
		m.clearcoat_roughness = 0.10
	if huid != null:
		m.normal_enabled = true
		m.normal_texture = huid
		m.normal_scale = sterkte
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * schaal
	return m


static func _hout(bron: String, tint: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = (load(bron) as StandardMaterial3D).duplicate()
	m.albedo_color = tint
	return m


static func _metaal(c: Color, ruw: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = 1.0
	m.roughness = ruw
	return m


static func _lamp(c: Color, licht: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.15
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = licht
	return m


func _materialen() -> void:
	var huid := _ruis(0.02, 1.5)
	var korrel := _ruis(0.22, 6.0, 3)
	_mats = {
		"rood": _verf(ROOD, 0.32, 0.9, huid, 1.2, 0.10),
		"ivoor": _verf(IVOOR, 0.38, 0.7, huid, 1.2, 0.10),
		"wit": _verf(WIT, 0.35, 0.7, null, 1.0, 0.0),
		"zwart": _verf(ZWART, 0.40, 0.6, huid, 1.2, 0.10),
		"geel": _verf(GEEL, 0.35, 0.5, null, 1.0, 0.0),
		"onder": _verf(ONDER, 0.85, 0.0, huid, 2.0, 0.35),
		"dek": _verf(DEK, 0.88, 0.0, korrel, 3.0, 0.7),
		"vloer": _verf(VLOER, 0.88, 0.0, korrel, 3.0, 0.7),
		"kussen": _verf(KUSSEN, 0.62, 0.0, korrel, 6.0, 0.25),
		"mahonie": _hout("res://materials/doft.tres", Color(1.25, 0.95, 0.80)),
		"teak": _hout("res://materials/oregon_pine.tres", Color(0.80, 0.72, 0.62)),
		"berghout": _hout("res://materials/oregon_pine.tres", Color(0.66, 0.52, 0.40)),
		"letter": _verf(WIT, 0.4, 0.4, null, 1.0, 0.0),
		"alu": _metaal(Color(0.80, 0.81, 0.83), 0.38),
		"rvs": _metaal(Color(0.74, 0.75, 0.77), 0.22),
		"brons": _metaal(Color(0.78, 0.55, 0.27), 0.30),
		"lamp_groen": _lamp(Color(0.05, 0.62, 0.30), 0.35),
		"lamp_rood": _lamp(Color(0.80, 0.04, 0.03), 0.35),
		"lamp_wit": _lamp(Color(1.0, 0.93, 0.78), 0.35),
	}
	(_mats["berghout"] as StandardMaterial3D).clearcoat = 0.3
	(_mats["berghout"] as StandardMaterial3D).clearcoat_roughness = 0.4
	(_mats["teak"] as StandardMaterial3D).clearcoat_enabled = false
	var glas := StandardMaterial3D.new()
	glas.albedo_color = Color(0.62, 0.78, 0.76, 0.16)
	glas.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glas.roughness = 0.03
	glas.metallic_specular = 0.8
	_mats["glas"] = glas


# ------------------------------------------------------------------ stuurstand
func _stuurstand() -> void:
	var b := TerreinBouwer.new()
	var v := BouwVormen.new(b, _mats["zwart"], true)
	# wiel: draait om de X-as, staat een beetje achterover
	_wiel.position = WIEL
	_wiel.rotation.z = 0.25
	g.add_child(_wiel)
	v.ring(Vector3.ZERO, Vector3.RIGHT, WIEL_R, 0.014, _mats["mahonie"], 28)
	b.buis(Vector3(-0.015, 0, 0), Vector3(0.10, 0, 0), 0.032, 0.026, _mats["rvs"], 16)
	for k in 6:
		var a := TAU * k / 6.0
		var d := Vector3(0, cos(a), sin(a))
		b.buis(Vector3.ZERO, d * (WIEL_R + 0.055), 0.009, 0.011, _mats["mahonie"], 10)
	b.klaar(_wiel)
	# handel op het dashboard
	_handel.position = HANDEL
	g.add_child(_handel)
	b.buis(Vector3.ZERO, Vector3(0, 0.13, 0), 0.008, 0.008, _mats["rvs"], 10)
	b.buis(Vector3(0, 0.12, 0), Vector3(0, 0.17, 0), 0.020, 0.018, _mats["rood"], 14)
	b.klaar(_handel)
	b.buis(HANDEL + Vector3(0, -0.03, -0.03), HANDEL + Vector3(0, -0.03, 0.03), 0.045, 0.045, _mats["zwart"], 18)
	# toerenteller, schuin naar de stuurman toe
	var n := Vector3(-0.80, 0.60, 0.0)
	var tel := Vector3(0.66, 1.06, 0.53)
	b.buis(tel - n * 0.09, tel, 0.075, 0.075, _mats["zwart"], 24)
	b.buis(tel, tel + n * 0.002, 0.066, 0.066, _mats["wit"], 24)
	_naald = Node3D.new()
	_naald.position = tel + n * 0.006
	_naald.basis = Basis(n, Vector3(0.60, 0.80, 0.0), Vector3(0, 0, 1))
	g.add_child(_naald)
	var nb := TerreinBouwer.new()
	nb.doos(-0.001, 0.002, -0.01, 0.055, -0.003, 0.003, _mats["rood"])
	nb.klaar(_naald, false)
	# kompas met een roos die op het noorden blijft staan
	var kom := Vector3(0.80, 1.045, 0.53 - 0.24)
	b.buis(kom - Vector3(0, 0.04, 0), kom, 0.085, 0.078, _mats["zwart"], 24)
	_roos = Node3D.new()
	_roos.position = kom + Vector3(0, 0.004, 0)
	g.add_child(_roos)
	nb.buis(Vector3.ZERO, Vector3(0, 0.002, 0), 0.070, 0.070, _mats["wit"], 24)
	nb.doos(-0.006, 0.006, 0.002, 0.004, -0.062, 0.0, _mats["rood"])
	nb.doos(-0.004, 0.004, 0.002, 0.004, 0.0, 0.055, _mats["zwart"])
	nb.klaar(_roos, false)
	b.klaar(g)


## Stand van dit beeld. deur_f: 0 = dicht, 1 = open; draai = hoek van de schroefas (rad).
func toon(roer_hoek: float, lever: float, rpm: float, yaw: float, deur_f: float, draai: float) -> void:
	roer.rotation.y = roer_hoek
	_wiel.rotation = Vector3(wiel_hoek(roer_hoek), 0.0, 0.25)
	_handel.rotation.z = -lever * 0.75
	_naald.rotation = Vector3.ZERO
	_naald.basis = Basis(Vector3(-0.80, 0.60, 0.0), Vector3(0.60, 0.80, 0.0), Vector3(0, 0, 1)) * Basis(Vector3.RIGHT, lerpf(-2.2, 2.2, clampf(rpm / 3000.0, 0.0, 1.0)))
	_roos.rotation.y = -yaw
	deur.rotation.y = DEUR_OPEN * smoothstep(0.0, 1.0, deur_f)
	schroef.rotation.x = draai


## Stuurwiel: anderhalve slag van midden tot hard over; naar stuurboord = met de klok mee voor de stuurman.
static func wiel_hoek(roer_hoek: float) -> float:
	return roer_hoek / ThorPhysics.RUDDER_MAX * 1.5 * TAU


## Halve breedte van de binnenkant van de romp, voor de watershader (geen meerwater in de boot).
static func masker() -> Dictionary:
	var m: Dictionary = ThorData.kop()["masker"]
	var rijen: Array = m["b"]
	var ny: int = rijen[0].size()
	var img := Image.create(rijen.size(), ny, false, Image.FORMAT_RF)
	for x in rijen.size():
		for y in ny:
			img.set_pixel(x, y, Color(rijen[x][y], 0, 0))
	var dx := float(m["dx"])
	var dy := float(m["dy"])
	return {"tex": ImageTexture.create_from_image(img),
		"box": Vector4(float(m["x0"]) - dx * 0.5, float(m["y0"]) - dy * 0.5, dx * rijen.size(), dy * ny)}
