class_name OnderGroei
extends Node3D
## Begroeiing van het land zelf: varens, brandnetels, hoog gras en lage struiken op bosgrond, en kort gras op de grasvelden.
## Wat waar groeit volgt uit de soort ondergrond (BGT, elke 0,5 m): paden, erven, stranden, steigers, havens en sluizen blijven
## vrij. Alleen uiterlijk. Net als bij OeverGroen staan er alleen vakken rond de camera, uitgerekend op een andere kern.

enum Wat { KRUIDEN, GAZON }
enum { GRAS = 0, BOSGROND = 1, PLANTEN = 2, ERF = 9 }      # soorten uit beeld.bin
const VAK := [20.0, 10.0]          # m per vak: kruiden, gazon
const HALF := 1200
const KIJK := 0.2                  # s tussen twee keer kijken
const EXTRA := 12.0                # m verder weg gaat een vak weer weg
## Per plant: vanaf deze afstand (m) de volgende, lichtere vorm
const TREDEN := {"gazon": [5.0, 16.0], "madelief": [5.0, 16.0], "hazelaar": [6.0], "vlier": [6.0]}
const STRUIKEN := {"hazelaar": 6, "vlier": 7}      # nummer in Bos.SOORTEN
const KRUIDEN := ["adelaarsvaren", "wijfjesvaren", "fluitenkruid", "boskortsteel", "kropaar", "kattenstaart", "margriet", "lis"]      # tools/bomen

var geladen := {}                  # Vector2i -> {"knoop": Node3D, "d": float}
var _wat: Wat
var _vak: float
var _lake: LakeData
var _site: MaasgroepSite
var _kaal: Array
var _bodem: PackedByteArray
var _mesh := {}
var _mat := {}
var _maten := {}                   # maten van de struiken (assets/bos/maten.json)
var _ver := 0.0
var _taak := -1
var _bezig := Vector2i.ZERO
var _uitkomst := {}
var _kijk_t := 0.0


## kaal = [[van, tot, straal], ...]: hier groeit niets (kades, vaargeul). bodem = OmgevingData.soort_beeld
func setup(wat: Wat, lake: LakeData, site: MaasgroepSite, kaal: Array, bodem: Image) -> void:
	_wat = wat
	_vak = VAK[wat]
	name = "Gazon" if wat == Wat.GAZON else "OnderGroei"
	_lake = lake
	_site = site
	_kaal = kaal
	var im: Image = bodem
	if im.get_format() != Image.FORMAT_R8:
		im = im.duplicate()
		im.convert(Image.FORMAT_R8)
	_bodem = im.get_data()
	_vormen()


func _ready() -> void:
	Grafisch.luister(_pas_beeld_toe)


func _pas_beeld_toe() -> void:
	_ver = float(Grafisch.wil("gras_ver" if _wat == Wat.GAZON else "ondergroei_ver"))
	for m: ShaderMaterial in _mat.values():
		m.set_shader_parameter("ver", maxf(_ver, 1.0))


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
		_kijk_t = 0.0
	_kijk_t -= dt
	if _kijk_t > 0.0:
		return
	_kijk_t = KIJK
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		ververs(cam.global_position)


func afstand(k: Vector2i, p: Vector2) -> float:
	return p.distance_to(p.clamp(Vector2(k) * _vak, (Vector2(k) + Vector2.ONE) * _vak))


func ververs(oog: Vector3) -> void:
	var p := Vector2(oog.x, oog.z)
	var ver := _ver if oog.y < _ver else 0.0      # hoog in de lucht zie je het niet
	for k: Vector2i in geladen.keys():
		var d := afstand(k, p)
		if d > ver + EXTRA or ver <= 0.0:
			(geladen[k]["knoop"] as Node).queue_free()
			geladen.erase(k)
		else:
			_zet_trede(k, d)
	if _taak >= 0 or ver <= 0.0:
		return
	var beste := ver
	var keus := Vector2i.MAX
	var r := ceili(ver / _vak)
	var hier := Vector2i((p / _vak).floor())
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var k := hier + Vector2i(i, j)
			if not geladen.has(k):
				var d := afstand(k, p)
				if d < beste:
					beste = d
					keus = k
	if keus != Vector2i.MAX:
		_bezig = keus
		_uitkomst = {}
		_taak = WorkerThreadPool.add_task(func() -> void: _uitkomst.merge(plant(keus)), false, "Ondergroei")


func _hang(k: Vector2i, uit: Dictionary) -> void:
	var knoop := Node3D.new()
	knoop.position = Vector3(k.x * _vak, 0.0, k.y * _vak)
	for naam: String in uit:
		var b: PackedFloat32Array = uit[naam]
		if b.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if naam in STRUIKEN:
			mm.use_custom_data = true
		else:
			mm.use_colors = true
		mm.mesh = _mesh[naam][-1]
		mm.instance_count = b.size() / 16
		mm.buffer = b
		var mi := MultiMeshInstance3D.new()
		mi.name = naam
		mi.multimesh = mm
		if not naam in STRUIKEN:      # die hebben per vorm eigen materialen
			mi.material_override = _mat[naam]
		mi.layers = TerreinGroen.LAAG_KLEIN      # niet in de weerspiegeling van het water
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		knoop.add_child(mi)
	add_child(knoop)
	geladen[k] = {"knoop": knoop}


func _zet_trede(k: Vector2i, d: float) -> void:
	for mi: MultiMeshInstance3D in (geladen[k]["knoop"] as Node).get_children():
		var t := 0
		for grens: float in TREDEN.get(str(mi.name), []):
			if d > grens:
				t += 1
		var m: Mesh = _mesh[str(mi.name)][t]
		if mi.multimesh.mesh != m:
			mi.multimesh.mesh = m


func _soort(x: int, z: int) -> int:      # halve meters vanaf de hoek van de kaart
	if x < 0 or z < 0 or x >= HALF * 4 or z >= HALF * 4:
		return -1
	return _bodem[z * HALF * 4 + x]


## Alles in één vak: naam -> getallen voor een MultiMesh met kleur (16 per plant). Alleen rekenen: mag op een andere kern.
func plant(k: Vector2i) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k) + 77 + _wat
	var ruis := FastNoiseLite.new()
	ruis.seed = 21
	ruis.frequency = 0.06
	var uit := {}
	for naam: String in _mesh:
		uit[naam] = PackedFloat32Array()
	var hoek := Vector2(k) * _vak
	var midden := hoek + Vector2.ONE * _vak * 0.5
	var kaal := _kaal.filter(func(v: Array) -> bool:
		return Geometry2D.get_closest_point_to_segment(midden, v[0], v[1]).distance_to(midden) < float(v[2]) + _vak)
	for j in int(_vak):
		for i in int(_vak):
			var c := hoek + Vector2(i + 0.5, j + 0.5)
			var gx := int(floorf(c.x + HALF)) * 2
			var gz := int(floorf(c.y + HALF)) * 2
			var s := _soort(gx, gz)
			var goed := [GRAS, ERF] if _wat == Wat.GAZON else [BOSGROND, PLANTEN, GRAS]
			if not s in goed or not vrij(c, kaal):
				continue
			var rand := false      # grenst aan iets anders, zoals een pad
			for r: Vector2i in [Vector2i(-2, 0), Vector2i(3, 0), Vector2i(0, -2), Vector2i(0, 3), Vector2i(1, 1)]:
				var b := _soort(gx + r.x, gz + r.y)
				rand = rand or (b != s and not (s <= PLANTEN and b <= PLANTEN and b >= 0))
			if _wat == Wat.GAZON:
				if rand and _soort(gx + 1, gz + 1) != s:
					continue
				var fris := 0.5 + 0.5 * ruis.get_noise_2d(c.x * 0.7, c.y * 0.7)
				var kl := Color(0.105, 0.160, 0.036).lerp(Color(0.145, 0.185, 0.048), fris)
				var naam := "madelief" if s == GRAS and ruis.get_noise_2d(c.x * 1.3 + 90.0, c.y * 1.3) > 0.22 and _mesh.has("madelief") else "gazon"
				_zet(uit[naam], c, hoek, rng.randi() % 4 * PI * 0.5, 1.02, rng.randf_range(0.8, 1.2), kl)
				continue
			var plek := ruis.get_noise_2d(c.x, c.y)
			var plek2 := ruis.get_noise_2d(c.x * 0.8 + 400.0, c.y * 0.8)
			var los := c + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4))
			var tint := Color(0.85, 0.92, 0.9).lerp(Color(1.15, 1.08, 0.9), rng.randf()) * rng.randf_range(0.85, 1.1)
			if s == GRAS:      # overgang van grasveld naar bos: een zoom van hoger gras en bloemen
				if _bij_bos(gx, gz) and rng.randf() < 0.7:
					var w := rng.randf()
					_zet(uit["fluitenkruid" if w < 0.12 else "margriet" if w < 0.22 else "kropaar" if w < 0.32 else "boskortsteel"], los, hoek, rng.randf() * TAU, rng.randf_range(0.5, 0.8), rng.randf_range(0.4, 0.7), tint)
				continue
			if rand:      # langs een pad alleen laag
				if rng.randf() < 0.8:
					_zet(uit["boskortsteel"], los, hoek, rng.randf() * TAU, 0.6, rng.randf_range(0.25, 0.45), tint)
				continue
			for q in 2:      # overal een laag van gras en varens, zodat er geen kale grond is
				var p := c + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
				var varen := plek2 > 0.05 and rng.randf() < 0.6
				_zet(uit["wijfjesvaren" if varen else "boskortsteel"], p, hoek, rng.randf() * TAU, rng.randf_range(0.8, 1.2), rng.randf_range(0.4, 0.75), tint * 0.9)
			var water := _lake.land_sdf(c.x, c.y)
			var wal := smoothstep(6.0, 2.0, water)      # bos tot aan het water: meer struiken langs de rand
			if water < 2.2 and rng.randf() < 0.5:
				var w := rng.randf()
				_zet(uit["kattenstaart" if w < 0.12 else "lis" if w < 0.4 else "boskortsteel"], los, hoek, rng.randf() * TAU, 0.8, rng.randf_range(0.5, 0.95), tint)
			elif rng.randf() < 0.02 + 0.10 * smoothstep(0.0, 0.4, plek) + 0.05 * wal:
				var naam: String = "hazelaar" if plek2 > 0.0 else "vlier"
				var h := rng.randf_range(1.0, 2.2) / float(_maten[naam]["hoog"])
				var draai := rng.randf()
				_zet(uit[naam], los, hoek, draai * TAU, h * rng.randf_range(0.95, 1.25), h, Color(STRUIKEN[naam], draai, 0.0), tint.g)
			elif plek2 > 0.02 and rng.randf() < 0.6:
				_zet(uit["adelaarsvaren" if plek > 0.1 else "wijfjesvaren"], los, hoek, rng.randf() * TAU, rng.randf_range(0.9, 1.3), rng.randf_range(0.6, 1.0), tint)
			elif rng.randf() < 0.75:
				var w := rng.randf()
				_zet(uit["fluitenkruid" if w < 0.14 else "kropaar" if w < 0.22 else "boskortsteel"], los, hoek, rng.randf() * TAU, 0.8, rng.randf_range(0.35, 0.75), tint)
	return uit


func _bij_bos(gx: int, gz: int) -> bool:
	for r: Vector2i in [Vector2i(-3, 0), Vector2i(4, 0), Vector2i(0, -3), Vector2i(0, 4)]:
		if _soort(gx + r.x, gz + r.y) in [BOSGROND, PLANTEN]:
			return true
	return false


## Geen water, strand, steiger, kade of terrein van Maasgroep 18.
func vrij(c: Vector2, kaal: Array) -> bool:
	var s := _lake.land_sdf(c.x, c.y)
	if s < 0.8 or _lake.is_beach(c.x, c.y, s):
		return false
	if _site != null and (_site.contains(c.x, c.y, 1.0) or not is_nan(_site.havens.deck_h(c.x, c.y))):
		return false
	for v: Array in kaal:
		if Geometry2D.get_closest_point_to_segment(c, v[0], v[1]).distance_to(c) < v[2]:
			return false
	return true


func _zet(b: PackedFloat32Array, p: Vector2, hoek: Vector2, a: float, breed: float, hoog: float, kl: Color, vier := 1.0) -> void:
	# mee met de helling van de grond
	var y := OmgevingData.hoogte(p.x, p.y)
	var hx := OmgevingData.hoogte(p.x + 0.5, p.y) - OmgevingData.hoogte(p.x - 0.5, p.y)
	var hz := OmgevingData.hoogte(p.x, p.y + 0.5) - OmgevingData.hoogte(p.x, p.y - 0.5)
	var cx := cos(a) * breed
	var sx := sin(a) * breed
	b.append_array([cx, 0.0, sx, p.x - hoek.x, cx * hx - sx * hz, hoog, sx * hx + cx * hz, y - 0.01, -sx, 0.0, cx, p.y - hoek.y, kl.r, kl.g, kl.b, vier])


func aantal(naam: String) -> int:
	var n := 0
	for k: Vector2i in geladen:
		var mi: MultiMeshInstance3D = geladen[k]["knoop"].get_node_or_null(naam)
		n += mi.multimesh.instance_count if mi != null else 0
	return n


func _vormen() -> void:
	if _wat == Wat.GAZON:
		_mesh = {"gazon": [OnderGroeiVormen.gazon(420, 0.009), OnderGroeiVormen.gazon(130, 0.020), OnderGroeiVormen.gazon(36, 0.045)]}
		if Grafisch.wil("bloemen"):
			_mesh["madelief"] = [OnderGroeiVormen.gazon(420, 0.009, 9), OnderGroeiVormen.gazon(130, 0.020, 9), OnderGroeiVormen.gazon(36, 0.045, 5)]
		var g := ShaderMaterial.new()
		g.shader = load("res://shaders/omgeving/gazon.gdshader")
		_mat = {"gazon": g, "madelief": g}
		return
	for naam: String in KRUIDEN:
		_mesh[naam] = [load(BosDichtbij.MODELLEN + naam + ".res")]
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/omgeving/onder_groei.gdshader")
		m.set_shader_parameter("t_plant", load(BosDichtbij.MODELLEN + naam + ".webp"))
		_mat[naam] = m
	# struiken: dichtbij het model met losse blaadjes, verder weg de foto's van het bos
	_maten = JSON.parse_string(FileAccess.get_file_as_string(Bos.MAP + "maten.json"))
	for naam: String in STRUIKEN:
		var d: Dictionary = _maten[naam]
		var vol: ArrayMesh = load(BosDichtbij.MODELLEN + naam + "_laag.res")
		var stam := ShaderMaterial.new()
		stam.shader = load("res://shaders/terrein/bosstam.gdshader")
		stam.set_shader_parameter("t_kleur", load(BosDichtbij.MODELLEN + naam + "_schors.jpg"))
		stam.set_shader_parameter("t_normaal", load(BosDichtbij.MODELLEN + naam + "_schors_n.jpg"))
		var blad := ShaderMaterial.new()
		blad.shader = load("res://shaders/terrein/bosblad.gdshader")
		blad.set_shader_parameter("t_blad", load(BosDichtbij.MODELLEN + naam + "_blad.webp"))
		blad.set_shader_parameter("kroon", float(d["hoog"]) * 0.55)
		for m: ShaderMaterial in [stam, blad]:
			m.set_shader_parameter("u_dichtbij", 1e6)      # nooit doorzichtig worden
		vol.surface_set_material(0, stam)
		vol.surface_set_material(1, blad)
		var kaart := ShaderMaterial.new()
		kaart.shader = load("res://shaders/terrein/boomkaart.gdshader")
		kaart.set_shader_parameter("t_kleur", load(Bos.MAP + "kleur.webp"))
		kaart.set_shader_parameter("t_vorm", load(Bos.MAP + "vorm.webp"))
		kaart.set_shader_parameter("u_rand", Bos.randen(_maten))
		kaart.set_shader_parameter("u_schaal", Vector2.ONE * float(d["maat"]))
		var foto := Bos._kaart()
		foto.surface_set_material(0, kaart)
		foto.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 8, 8))
		_mesh[naam] = [vol, foto]
