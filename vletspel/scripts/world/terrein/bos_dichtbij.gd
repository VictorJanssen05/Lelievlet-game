class_name BosDichtbij
extends Node3D
## Volledige bomen rond de camera: dezelfde terreinbomen als op de foto's van het bos (Bos), met echte takken,
## losse bladeren (TreeGen Studio, zie tools/bomen) en schaduw. Ze staan precies waar het kaartje stond en vloeien daar binnen een paar meter
## in over (shaders/terrein/bos_overgang.gdshaderinc). Straal en schaduw: beeldinstellingen bos_dichtbij en bos_schaduw.

const LAAG := 32            # laag 6: niet in de weerspiegeling van het water, die toont de kaartjes
const MARGE := 1.5          # overgang tussen boom en kaartje, in meters; kort, want half doorzichtig valt meer op dan een wissel
const STAP := 2.0           # pas na zoveel meter lopen of varen opnieuw kijken welke bomen dichtbij staan
## Hoe verder weg, hoe lichter het model: vanaf dit deel van de straal, <soort>_<trede>.res
const TREDEN := [0.0, 0.3, 0.6]
const MODELLEN := Bos.MAP + "modellen/"

var _bos: Bos
var _soorten: Array = []        # per soort {"model": [Mesh per trede], "stam": ShaderMaterial, "blad": ShaderMaterial}
var _stam_mat: Array[ShaderMaterial] = []
var _blad_mat: Array[ShaderMaterial] = []
var _actief := {}               # sleutel -> Node3D
var _vrij := {}                 # soort -> [Node3D, ...] om opnieuw te gebruiken
var _laatst := Vector3.INF
var _straal := 0.0
var _schaduw := false
var _laden := false             # de modellen laden in de achtergrond; tot dan staan er kaartjes


func _init(bos: Bos) -> void:
	_bos = bos
	name = "BosDichtbij"


func _ready() -> void:
	for naam: String in Bos.SOORTEN:
		var stam := ShaderMaterial.new()
		stam.shader = load("res://shaders/terrein/bosstam.gdshader")
		stam.set_shader_parameter("t_kleur", load(MODELLEN + naam + "_schors.jpg"))
		stam.set_shader_parameter("t_normaal", load(MODELLEN + naam + "_schors_n.jpg"))
		_stam_mat.append(stam)
		var blad := ShaderMaterial.new()
		blad.shader = load("res://shaders/terrein/bosblad.gdshader")
		blad.set_shader_parameter("t_blad", load(MODELLEN + naam + "_blad.webp"))
		_blad_mat.append(blad)
	for m in _materialen():
		m.set_shader_parameter("u_marge", MARGE)
	Grafisch.luister(_pas_beeld_toe)


func _materialen() -> Array[ShaderMaterial]:
	var uit := _bos.mats.duplicate()
	uit.append_array(_stam_mat)
	uit.append_array(_blad_mat)
	return uit


func _pas_beeld_toe() -> void:
	_straal = Grafisch.wil("bos_dichtbij")
	_schaduw = Grafisch.wil("bos_schaduw")
	if _straal > 0.0 and _soorten.is_empty() and not _laden:
		_laden = true
		for pad in _paden():
			ResourceLoader.load_threaded_request(pad)
	var klaar := not _soorten.is_empty()
	for m in _materialen():
		m.set_shader_parameter("u_dichtbij", _straal if _straal > 0.0 and klaar else -1000.0)
	for m in _stam_mat:
		m.set_shader_parameter("relief", 1.0 if Grafisch.wil("detail") else 0.0)
	for n: Node3D in _actief.values():
		_zet_schaduw(n)
	_laatst = Vector3.INF


static func _paden() -> Array[String]:
	var uit: Array[String] = []
	for naam: String in Bos.SOORTEN:
		for t in TREDEN.size():
			uit.append(MODELLEN + "%s_%d.res" % [naam, t])
	return uit


## Alle modellen binnen? Dan kunnen de bomen neergezet worden.
func _klaar() -> void:
	var paden := _paden()
	for pad in paden:
		if ResourceLoader.load_threaded_get_status(pad) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
	_laden = false
	for i in Bos.SOORTEN.size():
		var modellen: Array[Mesh] = []
		for t in TREDEN.size():
			modellen.append(ResourceLoader.load_threaded_get(paden[i * TREDEN.size() + t]))
		_vrij[i] = []
		_soorten.append({"model": modellen, "stam": _stam_mat[i], "blad": _blad_mat[i]})
		_blad_mat[i].set_shader_parameter("kroon", modellen[0].get_aabb().get_center().y * 1.1)
	_pas_beeld_toe()


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	for m in _materialen():
		m.set_shader_parameter("u_oog", p)
	if _soorten.is_empty():
		if _laden:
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
		for deel in 2:      # de boom zelf, en het lichtste model voor alleen de schaduw
			var g := MeshInstance3D.new()
			g.mesh = _soorten[soort]["model"][-1]
			g.set_surface_override_material(0, _soorten[soort]["stam"])
			g.set_surface_override_material(1, _soorten[soort]["blad"])
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if deel == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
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
	var kl: Color = boom[5]
	var soortkleur: Vector3 = Bos.SOORTEN.values()[soort]
	for g: MeshInstance3D in n.get_children():
		g.set_instance_shader_parameter("tint", soortkleur * Vector3(kl.r, kl.g, kl.b))
	n.set_meta("trede", -1)
	n.visible = true
	return n


func _trede(n: Node3D, soort: int, deel: float) -> void:
	var t := 0
	for i in TREDEN.size():
		if deel >= TREDEN[i]:
			t = i
	if n.get_meta("trede") == t:
		return
	n.set_meta("trede", t)
	(n.get_child(0) as MeshInstance3D).mesh = _soorten[soort]["model"][t]
	_zet_schaduw(n)


## Schaduw is het duurste: alleen de bomen vlakbij.
func _zet_schaduw(n: Node3D) -> void:
	(n.get_child(1) as Node3D).visible = _schaduw and int(n.get_meta("trede")) <= 1


## Voor tests en metingen.
func aantal() -> int:
	return _actief.size()
