class_name BosDichtbij
extends Node3D
## Volledige bomen rond de camera: dezelfde terreinbomen als op de foto's van het bos (Bos), met echte takken,
## losse bladeren en schaduw. Ze staan precies waar het kaartje stond en vloeien daar binnen een paar meter
## in over (shaders/terrein/bos_overgang.gdshaderinc). Straal en schaduw: beeldinstellingen bos_dichtbij en bos_schaduw.

const LAAG := 32            # laag 6: niet in de weerspiegeling van het water, die toont de kaartjes
const MARGE := 6.0          # overgang tussen boom en kaartje, in meters
const STAP := 2.0           # pas na zoveel meter lopen of varen opnieuw kijken welke bomen dichtbij staan
## Hoe verder weg, hoe minder maar grotere bladeren en kalere takken:
## [vanaf deel van de straal, deel van de bladeren, bladgrootte, takken dunner dan dit niveau weglaten].
## Een volle terreinboom heeft 40.000 bladeren en 50.000 driehoeken aan takken; dat kan niet honderd keer.
const TREDEN := [[0.0, 0.45, 1.35, 0], [0.3, 0.14, 2.2, 1], [0.6, 0.07, 3.0, 2]]

var _bos: Bos
var _soorten: Array = []        # per soort {stam: [Mesh per trede], blad: [MultiMesh per trede], hoog: float}
var _stam_mat := ShaderMaterial.new()
var _blad_mat := ShaderMaterial.new()
var _actief := {}               # sleutel -> Node3D
var _vrij := {}                 # soort -> [Node3D, ...] om opnieuw te gebruiken
var _laatst := Vector3.INF
var _straal := 0.0
var _schaduw := false
var _taak := -1                 # opbouwen van de soorten loopt in de achtergrond; tot dan staan er kaartjes
var _uitkomst: Array = []       # wat de achtergrondtaak oplevert


func _init(bos: Bos) -> void:
	_bos = bos
	name = "BosDichtbij"


func _ready() -> void:
	_stam_mat.shader = load("res://shaders/terrein/bosstam.gdshader")
	_stam_mat.set_shader_parameter("t_kleur", TerreinMaterialen.tex("schors_kleur.jpg"))
	_stam_mat.set_shader_parameter("t_normaal", TerreinMaterialen.tex("schors_normaal.jpg"))
	_blad_mat.shader = load("res://shaders/terrein/bosblad.gdshader")
	_blad_mat.set_shader_parameter("t_blad", TerreinMaterialen.tex("blad.png"))
	_blad_mat.set_shader_parameter("t_ruis", TerreinMaterialen.tex("ruis.png"))
	for m in _materialen():
		m.set_shader_parameter("u_marge", MARGE)
	Grafisch.luister(_pas_beeld_toe)


func _materialen() -> Array[ShaderMaterial]:
	var uit := _bos.mats.duplicate()
	uit.append_array([_stam_mat, _blad_mat])
	return uit


func _pas_beeld_toe() -> void:
	_straal = Grafisch.wil("bos_dichtbij")
	_schaduw = Grafisch.wil("bos_schaduw")
	if _straal > 0.0 and _soorten.is_empty() and _taak < 0:
		_taak = WorkerThreadPool.add_task(_vormen.bind(_uitkomst), false, "Bomen dichtbij opbouwen")
	var klaar := not _soorten.is_empty()
	for m in _materialen():
		m.set_shader_parameter("u_dichtbij", _straal if _straal > 0.0 and klaar else -1000.0)
	_stam_mat.set_shader_parameter("relief", 1.0 if Grafisch.wil("detail") else 0.0)
	for n: Node3D in _actief.values():
		_zet_schaduw(n)
	_laatst = Vector3.INF


func _exit_tree() -> void:
	if _taak >= 0:
		WorkerThreadPool.wait_for_task_completion(_taak)
		_taak = -1


## Elke soort één keer opbouwen; alle bomen van die soort delen daarna dezelfde stam en bladeren.
## Draait in de achtergrond (een paar seconden): alleen rekenen, geen videokaart, anders kan het spel vastlopen.
static func _vormen(uit: Array) -> void:
	for naam: String in Bos.SOORTEN:
		var o := Bos.opties(naam)
		var v := TerreinGroen.boom_vorm(o, 1.0)
		var bladeren: Array = v["bladeren"]
		var extra: Array = v["extra"]
		var buffers: Array[PackedFloat32Array] = []
		for t in TREDEN:
			# de bladeren zijn al geschud: het begin is een eerlijk deel. Per blad 12 getallen plaats en stand, 4 extra.
			var n := ceili(bladeren.size() * float(t[1]))
			var b := PackedFloat32Array()
			b.resize(n * 16)
			for i in n:
				var x: Transform3D = bladeren[i]
				var e: Color = extra[i]
				b[i * 16] = x.basis.x.x; b[i * 16 + 1] = x.basis.y.x; b[i * 16 + 2] = x.basis.z.x; b[i * 16 + 3] = x.origin.x
				b[i * 16 + 4] = x.basis.x.y; b[i * 16 + 5] = x.basis.y.y; b[i * 16 + 6] = x.basis.z.y; b[i * 16 + 7] = x.origin.y
				b[i * 16 + 8] = x.basis.x.z; b[i * 16 + 9] = x.basis.y.z; b[i * 16 + 10] = x.basis.z.z; b[i * 16 + 11] = x.origin.z
				b[i * 16 + 12] = e.r; b[i * 16 + 13] = e.g; b[i * 16 + 14] = e.b; b[i * 16 + 15] = e.a
			buffers.append(b)
		var takken: Array[ImporterMesh] = []
		for t in TREDEN:
			o["kaal"] = t[3]
			# takken op afstand vereenvoudigen: Godot kiest zelf de versie die bij de grootte op het scherm past
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, TerreinGroen.boom_vorm(o, 1.0)["takken"])
			im.generate_lods(25.0, 60.0, [])
			takken.append(im)
		uit.append({"buffers": buffers, "takken": takken, "hoog": float(o["hoog"]), "schors": o.get("schors", Vector3(1.2, 1.15, 1.0)) * 1.25})


## Klaar in de achtergrond: nu de onderdelen voor de videokaart maken (een paar milliseconden).
func _klaar() -> void:
	WorkerThreadPool.wait_for_task_completion(_taak)
	_taak = -1
	var blad := TerreinGroen._blad_simpel()
	for u: Dictionary in _uitkomst:
		var treden: Array[MultiMesh] = []
		for b: PackedFloat32Array in u["buffers"]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = blad
			mm.instance_count = b.size() / 16
			mm.buffer = b
			treden.append(mm)
		var stammen: Array[Mesh] = []
		for im: ImporterMesh in u["takken"]:
			stammen.append(im.get_mesh())
		_vrij[_soorten.size()] = []
		_soorten.append({"stam": stammen, "blad": treden, "hoog": u["hoog"], "schors": u["schors"]})
	_uitkomst.clear()
	_pas_beeld_toe()


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	for m in _materialen():
		m.set_shader_parameter("u_oog", p)
	if _soorten.is_empty():
		if _taak >= 0 and WorkerThreadPool.is_task_completed(_taak):
			_klaar()
		return
	if _straal <= 0.0:
		if not _actief.is_empty():
			_ververs(p)
		return
	if p.distance_to(_laatst) >= STAP:
		_laatst = p
		_ververs(p)


func _ververs(p: Vector3) -> void:
	var r := _straal + MARGE if _straal > 0.0 else -1.0
	var nu := {}
	var a := Vector2i((Vector2(p.x - r, p.z - r) / Bos.VAK).floor())
	var b := Vector2i((Vector2(p.x + r, p.z + r) / Bos.VAK).floor())
	for vx in range(a.x, b.x + 1):
		for vz in range(a.y, b.y + 1):
			var k := Vector2i(vx, vz)
			if not _bos.bomen.has(k):
				continue
			var lijst: Array = _bos.bomen[k]
			for i in lijst.size():
				var boom: Array = lijst[i]
				var voet: Vector3 = boom[0]
				var d := Vector2(voet.x - p.x, voet.z - p.z).length()
				if d < r:
					nu[Vector3i(vx, vz, i)] = [boom, d]
	for sleutel in _actief.keys():
		if not nu.has(sleutel):
			var n: Node3D = _actief[sleutel]
			n.visible = false
			_vrij[n.get_meta("soort")].append(n)
			_actief.erase(sleutel)
	for sleutel in nu:
		var boom: Array = nu[sleutel][0]
		var n: Node3D = _actief.get(sleutel)
		if n == null:
			n = _pak(boom)
			_actief[sleutel] = n
		_trede(n, boom[1], nu[sleutel][1] / maxf(_straal, 1.0))


func _pak(boom: Array) -> Node3D:
	var soort: int = boom[1]
	var n: Node3D
	if _vrij[soort].is_empty():
		n = Node3D.new()
		n.set_meta("soort", soort)
		var stam := MeshInstance3D.new()
		stam.material_override = _stam_mat
		var blad := MultiMeshInstance3D.new()
		blad.material_override = _blad_mat
		for g: GeometryInstance3D in [stam, blad]:
			g.layers = LAAG
			g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			n.add_child(g)
		add_child(n)
	else:
		n = _vrij[soort].pop_back()
	var voet: Vector3 = boom[0]
	var s: float = boom[2]
	var breed: float = s * float(boom[3])
	n.transform = Transform3D(Basis(Vector3.UP, float(boom[4]) * TAU).scaled(Vector3(breed, s, breed)), voet)
	var stam: MeshInstance3D = n.get_child(0)
	var blad: MultiMeshInstance3D = n.get_child(1)
	var kl: Color = boom[5]
	var soortkleur: Vector3 = Bos.opties(Bos.SOORTEN.keys()[soort])["kleur"]
	stam.set_instance_shader_parameter("voet", voet)
	stam.set_instance_shader_parameter("tint", _soorten[soort]["schors"])
	blad.set_instance_shader_parameter("voet", voet)
	blad.set_instance_shader_parameter("kroon", voet + Vector3(0, float(_soorten[soort]["hoog"]) * 0.75 * s, 0))
	blad.set_instance_shader_parameter("tint", soortkleur * Vector3(kl.r, kl.g, kl.b))
	n.set_meta("trede", -1)
	n.visible = true
	return n


func _trede(n: Node3D, soort: int, deel: float) -> void:
	var t := 0
	for i in TREDEN.size():
		if deel >= TREDEN[i][0]:
			t = i
	if n.get_meta("trede") == t:
		return
	n.set_meta("trede", t)
	var blad: MultiMeshInstance3D = n.get_child(1)
	blad.multimesh = _soorten[soort]["blad"][t]
	(n.get_child(0) as MeshInstance3D).mesh = _soorten[soort]["stam"][t]
	blad.set_instance_shader_parameter("groot", TREDEN[t][2])
	_zet_schaduw(n)


## Schaduw is het duurste: alleen de bomen vlakbij met bladeren, iets verder alleen de takken.
func _zet_schaduw(n: Node3D) -> void:
	var t: int = n.get_meta("trede")
	var aan := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var uit := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(n.get_child(0) as GeometryInstance3D).cast_shadow = aan if _schaduw and t <= 1 else uit
	(n.get_child(1) as GeometryInstance3D).cast_shadow = aan if _schaduw and t == 0 else uit


## Voor tests en metingen.
func aantal() -> int:
	return _actief.size()
