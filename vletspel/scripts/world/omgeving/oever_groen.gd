class_name OeverGroen
extends Node3D
## Riet, gras, bloemen en waterlelies langs de oever. Wat waar groeit, hoe hoog en hoe breed staat in data/omgeving/oever.png,
## ingetekend op de luchtfoto (tools/omgeving/maak_oever.py): niets op het strand, bij steigers, jachthavens en sluizen, en gras
## tot aan de beschoeiing waar dat in het echt ook zo is. Alleen uiterlijk: botsen en luwte veranderen niet.
## Er staan alleen vakken rond de camera. Uitrekenen gebeurt op een andere kern, de hoofddraad hangt één vak per beeld op.

const KAART := "oever.png"      # in de map van deze kaart
const VAK := 40.0
const HALF := 1200
const KIJK := 0.25                # s tussen twee keer kijken
const EXTRA := 40.0               # m verder weg gaat een vak weer weg
const DICHTBIJ := 12.0            # m, tot hier alle sprieten
const HALFVER := 40.0             # m, tot hier riet met bladeren
const VER_DEEL := 0.6              # zo veel van de rietpollen blijft ver weg over, die zijn dan breder
const GRAS_DEEL := 0.4            # gras en bloemen tot dit deel van de afstand
enum { NIETS, GRAS, RUIG, RIET, BOS }
const SOORTEN := ["riet", "gras", "paars", "geel", "wit", "lelie"]
const ZAAD := 31

var geladen := {}                 # Vector2i -> {"knoop": Node3D, "trede": int}
var _vakken := {}                 # Vector2i -> true: hier groeit iets
var _lake: LakeData
var _site: MaasgroepSite
var _kaal: Array
var _kaart: Image
var _bodem: Image
var _mesh := {}                   # naam -> [Mesh per trede]
var _mat := {}
var _ver := 0.0
var _dicht := 1.0
var _taak := -1
var _bezig := Vector2i.ZERO
var _uitkomst := {}
var _kijk_t := 0.0


## kaal = [[van, tot, straal], ...]: hier groeit niets (kades, vaargeul)
func setup(lake: LakeData, site: MaasgroepSite, kaal: Array, bodem: Image) -> void:
	name = "OeverGroen"
	_lake = lake
	_site = site
	_kaal = kaal
	_bodem = bodem
	_kaart = lees_kaart()
	var b := _kaart.get_data()
	for z in range(0, HALF * 2, 4):
		for x in range(0, HALF * 2, 4):
			if b[(z * HALF * 2 + x) * 3] > 0:
				_vakken[Vector2i(((Vector2(x, z) - Vector2.ONE * HALF) / VAK).floor())] = true
	_vormen()


func _ready() -> void:
	Grafisch.luister(_pas_beeld_toe)


static func lees_kaart() -> Image:
	var im: Image = (load(Kaart.map(OmgevingData.kaart) + KAART) as Texture2D).get_image()
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGB8)
	return im


func _pas_beeld_toe() -> void:
	var dicht := float(Grafisch.wil("oever_dicht"))
	_ver = float(Grafisch.wil("oever_ver"))
	for naam: String in _mat:
		if _mat[naam] is ShaderMaterial:
			_mat[naam].set_shader_parameter("ver", _ver if naam == "riet" else _ver * GRAS_DEEL)
	if dicht != _dicht:      # andere dichtheid: alles opnieuw
		_wacht_af()
		_dicht = dicht
		for k: Vector2i in geladen.keys():
			_weg(k)


func _wacht_af() -> void:
	if _taak >= 0:
		WorkerThreadPool.wait_for_task_completion(_taak)
		_taak = -1


func _exit_tree() -> void:
	_wacht_af()


func _process(dt: float) -> void:
	if _taak >= 0 and WorkerThreadPool.is_task_completed(_taak):
		_wacht_af()
		_hang(_bezig, _uitkomst)
		_kijk_t = 0.0      # meteen door met het volgende vak
	_kijk_t -= dt
	if _kijk_t > 0.0:
		return
	_kijk_t = KIJK
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		ververs(Vector2(cam.global_position.x, cam.global_position.z))


static func afstand(k: Vector2i, p: Vector2) -> float:
	return p.distance_to(p.clamp(Vector2(k) * VAK, (Vector2(k) + Vector2.ONE) * VAK))


func ververs(p: Vector2) -> void:
	for k: Vector2i in geladen.keys():
		var d := afstand(k, p)
		if d > _ver + EXTRA:
			_weg(k)
		else:
			_zet_trede(k, d)
	if _taak >= 0 or _ver <= 0.0:
		return
	var beste := _ver
	var keus := Vector2i.MAX
	var r := ceili(_ver / VAK)
	var hier := Vector2i((p / VAK).floor())
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var k := hier + Vector2i(i, j)
			if _vakken.has(k) and not geladen.has(k):
				var d := afstand(k, p)
				if d < beste:
					beste = d
					keus = k
	if keus != Vector2i.MAX:
		_bezig = keus
		_uitkomst = {}
		_taak = WorkerThreadPool.add_task(func() -> void: _uitkomst.merge(plant(keus)), false, "Oevergroen")


func _weg(k: Vector2i) -> void:
	(geladen[k]["knoop"] as Node).queue_free()
	geladen.erase(k)


func _hang(k: Vector2i, uit: Dictionary) -> void:
	var knoop := Node3D.new()
	knoop.position = Vector3(k.x * VAK, 0.0, k.y * VAK)
	for naam: String in uit:
		var b: PackedFloat32Array = uit[naam]
		if b.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _mesh[naam][0]
		mm.instance_count = b.size() / 16
		mm.buffer = b
		var mi := MultiMeshInstance3D.new()
		mi.name = naam
		mi.multimesh = mm
		mi.material_override = _mat[naam]
		# gras en bloemen tellen niet mee in de weerspiegeling van het water
		mi.layers = 1 if naam == "riet" else TerreinGroen.LAAG_KLEIN
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # schaduw zou het riet drie keer zo zwaar maken
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		knoop.add_child(mi)
	add_child(knoop)
	geladen[k] = {"knoop": knoop, "trede": -1}


func _zet_trede(k: Vector2i, d: float) -> void:
	var t := 0 if d < DICHTBIJ else 1 if d < HALFVER else 2
	if geladen[k]["trede"] == t:
		return
	geladen[k]["trede"] = t
	for mi: MultiMeshInstance3D in (geladen[k]["knoop"] as Node).get_children():
		mi.multimesh.mesh = _mesh[mi.name][mini(t, _mesh[mi.name].size() - 1)]
		mi.multimesh.visible_instance_count = int(mi.multimesh.instance_count * VER_DEEL) if t == 2 else -1
		mi.visible = mi.name == "riet" or d < _ver * GRAS_DEEL


## Alles in één vak: naam -> getallen voor een MultiMesh met kleur (16 per pol). Alleen rekenen: mag op een andere kern.
func plant(k: Vector2i) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k) + ZAAD
	var ruis := FastNoiseLite.new()
	ruis.seed = 9
	ruis.frequency = 0.05
	var uit := {}
	for naam: String in SOORTEN:
		uit[naam] = PackedFloat32Array()
	var hoek := Vector2(k) * VAK
	var kaal := _kaal.filter(func(v: Array) -> bool:
		var m := hoek + Vector2.ONE * VAK * 0.5
		return Geometry2D.get_closest_point_to_segment(m, v[0], v[1]).distance_to(m) < float(v[2]) + VAK)
	for j in int(VAK):
		for i in int(VAK):
			var c := hoek + Vector2(i + 0.5, j + 0.5)
			var px := Vector2i(c.floor()) + Vector2i(HALF, HALF)
			if px.x < 0 or px.y < 0 or px.x >= HALF * 2 or px.y >= HALF * 2:
				continue
			var w := _kaart.get_pixelv(px)
			var soort := w.r8
			if soort == NIETS:
				continue
			var s := _lake.land_sdf(c.x, c.y)
			var lelie := w.b8 >= 128
			var breed := (w.b8 & 127) * 0.1
			if s > breed + 2.0 or s < (-7.0 if lelie else -breed) or not _vrij(c, s, kaal):
				continue
			var hoog := w.g8 * 0.1
			var vlek := 0.5 + 0.9 * ruis.get_noise_2d(c.x, c.y)
			if soort == RIET and s > -0.6 * breed and s < 0.5 * breed:
				if vlek > 0.12:      # hier en daar een gat in de kraag
					for q in _aantal(rng, 5.0):
						_pol(uit["riet"], rng, c, hoek, hoog * rng.randf_range(0.75, 1.1) * lerpf(0.75, 1.0, smoothstep(0.12, 0.4, vlek)), 1.0,
							Color(0.15, 0.27, 0.07).lerp(Color(0.30, 0.38, 0.12), rng.randf()))
			elif s > 0.1 and soort != NIETS:
				var h := hoog
				var n := 8.0
				if soort == RIET:      # achter het riet nog een ruig strookje
					h = 0.35
					n = 5.0 * (1.0 - smoothstep(0.5 * breed + 0.6, 0.5 * breed + 1.8, s))
				elif s > breed:
					continue
				elif soort == BOS:
					n = 4.0
				for q in _aantal(rng, n):
					_pol(uit["gras"], rng, c, hoek, h * rng.randf_range(0.7, 1.25), clampf(h * 2.5, 0.7, 1.2),
						Color(0.12, 0.24, 0.035).lerp(Color(0.23, 0.33, 0.07), clampf(vlek * 0.6 + rng.randf() * 0.5, 0.0, 1.0)))
				if soort in [RUIG, RIET] and vlek > 0.5 and rng.randf() < 0.30 * _dicht:
					var naam: String = ["paars", "geel", "wit"][rng.randi() % 3]
					_pol(uit[naam], rng, c, hoek, maxf(h, 0.3) * (1.5 if naam == "paars" else 1.1), 1.0, Color.WHITE)
			elif lelie and s < -1.8 and ruis.get_noise_2d(c.x * 1.4 + 300.0, c.y * 1.4) > 0.12:
				for q in _aantal(rng, 1.6):
					_pol(uit["lelie"], rng, c, hoek, 1.0, rng.randf_range(0.7, 1.2), Color.WHITE.lerp(Color(0.75, 0.9, 0.6), rng.randf()), 0.05)
	uit["riet"] = _schud(uit["riet"], rng)
	return uit


## Pollen in willekeurige volgorde, zodat ver weg een deel weg kan zonder kale plek.
static func _schud(b: PackedFloat32Array, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var rij := range(b.size() / 16)
	for i in range(rij.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = rij[i]
		rij[i] = rij[j]
		rij[j] = t
	var uit := PackedFloat32Array()
	for i: int in rij:
		uit.append_array(b.slice(i * 16, i * 16 + 16))
	return uit


## Geheel aantal dat gemiddeld op n uitkomt, minder bij een lager beeldniveau.
func _aantal(rng: RandomNumberGenerator, n: float) -> int:
	return int(n * _dicht + rng.randf())


## Geen steiger, strand, kade, terrein van Maasgroep 18, weg of gebouw.
func _vrij(c: Vector2, s: float, kaal: Array) -> bool:
	if _site != null:
		if _site.contains(c.x, c.y, 10.0):
			return false
		for r: Vector2 in [Vector2.ZERO, Vector2(0.9, 0), Vector2(-0.9, 0), Vector2(0, 0.9), Vector2(0, -0.9)]:
			if not is_nan(_site.havens.deck_h(c.x + r.x, c.y + r.y)):
				return false
	for v: Array in kaal:
		if Geometry2D.get_closest_point_to_segment(c, v[0], v[1]).distance_to(c) < v[2]:
			return false
	if _lake.is_beach(c.x, c.y, s):
		return false
	if s > 0.3 and _bodem != null:      # gras, bosgrond, planten, onverhard pad, erf of sloot (BGT)
		return _bodem.get_pixelv(Vector2i((c + Vector2.ONE * HALF) * 2.0)).r8 in [0, 1, 2, 9, 13]
	return true


func _pol(b: PackedFloat32Array, rng: RandomNumberGenerator, c: Vector2, hoek: Vector2, hoog: float, breed: float, kl: Color, y := NAN) -> void:
	var p := c + Vector2(rng.randf() - 0.5, rng.randf() - 0.5)
	if is_nan(y):
		y = maxf(OmgevingData.hoogte(p.x, p.y) if _lake.land_sdf(p.x, p.y) > 0.0 else -0.25, -0.25) - 0.03
	var a := rng.randf() * TAU
	b.append_array([cos(a) * breed, 0.0, sin(a) * breed, p.x - hoek.x, 0.0, hoog, 0.0, y, -sin(a) * breed, 0.0, cos(a) * breed, p.y - hoek.y, kl.r, kl.g, kl.b, 1.0])


func aantal(naam: String) -> int:
	var n := 0
	for k: Vector2i in geladen:
		var mi: MultiMeshInstance3D = geladen[k]["knoop"].get_node_or_null(naam)
		n += mi.multimesh.instance_count if mi != null else 0
	return n


func _vormen() -> void:
	_mesh = {"riet": [OeverVormen.riet(8, 4, 1.25, 4), OeverVormen.riet(4, 2, 2.4, 2), OeverVormen.riet(3, 1, 4.6, 1)],
		"gras": [OeverVormen.gras(22, 0.018), OeverVormen.gras(8, 0.042)],
		"paars": [OeverVormen.aar(Color(0.34, 0.075, 0.30))], "geel": [OeverVormen.bloem(Color(0.95, 0.70, 0.03), 0.035)],
		"wit": [OeverVormen.bloem(Color(0.95, 0.95, 0.90), 0.045)], "lelie": [OeverVormen.lelie()]}
	for naam: String in ["riet", "gras"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/omgeving/oever.gdshader")
		m.set_shader_parameter("zwaai", 0.05 if naam == "riet" else 0.55)
		m.set_shader_parameter("door", 0.7 if naam == "riet" else 0.9)
		m.set_shader_parameter("goud_kleur", Vector3(1.42, 0.94, 1.2) if naam == "riet" else Vector3(1.7, 1.05, 1.75))
		_mat[naam] = m
	for naam: String in ["paars", "geel", "wit"]:
		_mat[naam] = _mat["gras"]
	var l := StandardMaterial3D.new()
	l.vertex_color_use_as_albedo = true
	l.cull_mode = BaseMaterial3D.CULL_DISABLED
	l.roughness = 0.35
	_mat["lelie"] = l
