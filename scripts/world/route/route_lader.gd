class_name RouteLader
extends Node3D
## Zet de oevers van de vaarroute neer (grond, kades, bruggen, huizen, bomen): vakken van 250 m uit data/route/vak_*.bin, alleen
## rond de camera. Wat ver weg is gaat weer uit het geheugen. Lezen en opbouwen gebeurt op een andere kern; de hoofddraad
## hangt daarna per beeld één onderdeel in de scène, zodat het spel niet hapert.

const LADEN := 650.0          # m van de camera tot het vak (maal de beeldinstelling "zicht")
const EXTRA := 200.0          # m verder weg gaat een vak weer weg
const KIJK := 0.25            # s tussen twee keer kijken
const TREDEN := [[125, 260.0], [50, 0.0]]      # [cellen per vak, tot welke afstand]

var geladen := {}             # Vector2i -> Node3D
var _alle := {}               # Vector2i -> bestand
var _omgeving: Omgeving
var _bos: Bos
var _sier: Sier
var _maat := 250.0
var _ox := 50.0
var _roosters: Array[ArrayMesh] = []
var _taak := -1
var _bezig := Vector2i.ZERO
var _uitkomst := {}
var _wacht: Array = []        # [vak-node, onderdeel] nog in de scène te hangen
var _bomen_bekend := {}       # vak -> true: staat al bij BosDichtbij
var _bomen_beeld := {}        # vak -> kaartjes die BosVolgorde sorteert
var _kijk_t := 0.0
var _kaart: Image
var _kaart_tex: ImageTexture
var _van := Vector2i.ZERO


func setup(omgeving: Omgeving, bos: Bos) -> void:
	name = "RouteLader"
	_omgeving = omgeving
	_bos = bos
	_sier = omgeving.get_node_or_null("Sier")
	_maat = float(Vaarroute.route["vak"])
	_ox = float(Vaarroute.route["vak_x"])
	var tot := Vector2i(-9999, -9999)
	_van = Vector2i(9999, 9999)
	for v: Array in Vaarroute.route["vakken"]:
		var k := Vector2i(int(v[0]), int(v[1]))
		_alle[k] = Vaarroute.MAP + "vak_%d_%d.bin" % [k.x, k.y]
		_van = _van.min(k)
		tot = tot.max(k)
	for t: Array in TREDEN:
		_roosters.append(Omgeving._rooster(int(t[0]), _maat))
	var n := tot - _van + Vector2i.ONE
	_kaart = Image.create_empty(n.x, n.y, false, Image.FORMAT_R8)
	_kaart_tex = ImageTexture.create_from_image(_kaart)
	for m: ShaderMaterial in [omgeving.grond_mat, omgeving.verre_mat]:
		m.set_shader_parameter("t_route_vak", _kaart_tex)
		m.set_shader_parameter("u_route_vak", Vector4(_hoek(_van).x, _hoek(_van).y, n.x * _maat, n.y * _maat))
		m.set_shader_parameter("t_route_sdf", Vaarroute.sdf_beeld())
		m.set_shader_parameter("u_route_sdf", Vaarroute.sdf_xf())


func _hoek(k: Vector2i) -> Vector2:
	return Vector2(_ox + k.x * _maat, k.y * _maat)


func afstand(k: Vector2i, p: Vector2) -> float:
	return p.clamp(_hoek(k), _hoek(k) + Vector2.ONE * _maat).distance_to(p)


static func laadafstand() -> float:
	return maxf(LADEN * float(Grafisch.wil("zicht")), 400.0)


func _process(dt: float) -> void:
	if _taak >= 0 and WorkerThreadPool.is_task_completed(_taak):
		WorkerThreadPool.wait_for_task_completion(_taak)
		_taak = -1
		_klaar()
	if not _wacht.is_empty():
		var w: Array = _wacht.pop_front()
		if is_instance_valid(w[0]):
			(w[0] as Node3D).add_child(w[1])
		else:
			(w[1] as Node).free()
	_kijk_t -= dt
	if _kijk_t > 0.0:
		return
	_kijk_t = KIJK
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		ververs(Vector2(cam.global_position.x, cam.global_position.z))


func ververs(p: Vector2) -> void:
	var r := laadafstand()
	for k: Vector2i in geladen.keys():
		if afstand(k, p) > r + EXTRA:
			_weg(k)
	if _taak >= 0 or p.x > Vaarroute.RAND_X + r:
		return
	var beste := r
	var keus := Vector2i.ZERO
	for k: Vector2i in _alle:
		if not geladen.has(k):
			var d := afstand(k, p)
			if d < beste:
				beste = d
				keus = k
	if beste < r:
		_bezig = keus
		_uitkomst = {}
		_taak = WorkerThreadPool.add_task(_bouw.bind(keus, _uitkomst), false, "Vak van de vaarroute")


func _weg(k: Vector2i) -> void:
	if _bomen_beeld.has(k):
		_bos.volgorde.eraf(_bomen_beeld[k])
		_bomen_beeld.erase(k)
	(geladen[k] as Node3D).queue_free()
	geladen.erase(k)
	Vaarroute.zet_hoogte(k, PackedFloat32Array())
	_zet_kaart(k, 0.0)


func _zet_kaart(k: Vector2i, v: float) -> void:
	_kaart.set_pixelv(k - _van, Color(v, 0.0, 0.0))
	_kaart_tex.update(_kaart)


func _klaar() -> void:
	if not _uitkomst.has("vak"):
		_alle.erase(_bezig)      # niet te lezen: niet blijven proberen
		return
	var vak: Node3D = _uitkomst["vak"]
	add_child(vak)
	geladen[_bezig] = vak
	Vaarroute.zet_hoogte(_bezig, _uitkomst["hoogte"])
	_zet_kaart(_bezig, 1.0)
	for n: Node in _uitkomst["later"]:
		_wacht.append([vak, n])
	if _uitkomst.has("volgorde") and _bos.volgorde != null:
		_bomen_beeld[_bezig] = _uitkomst["volgorde"][0]
		_bos.volgorde.erbij(_uitkomst["volgorde"][0], _hoek(_bezig), _uitkomst["volgorde"][1])
	if not _bomen_bekend.has(_bezig):
		_bomen_bekend[_bezig] = true
		for v: Vector2i in _uitkomst["bomen"]:
			if not _bos.bomen.has(v):
				_bos.bomen[v] = []
			_bos.bomen[v].append_array(_uitkomst["bomen"][v])
	_uitkomst = {}


## Op een andere kern: alles van één vak maken, nog buiten de scène.
func _bouw(k: Vector2i, uit: Dictionary) -> void:
	var d := OmgevingData.lees(_alle[k])
	if d.is_empty():
		return
	var vak := Node3D.new()
	vak.name = "Vak_%d_%d" % [k.x, k.y]
	var later: Array[Node] = []
	var ver := clampf(float(Grafisch.wil("zicht")), 0.5, 1.3)
	var sier := []
	uit["bomen"] = {}
	for deel: Dictionary in d["delen"]:
		match str(deel["deel"]):
			"grond":
				uit["hoogte"] = deel["hoogte"]
				_grond(vak, k, deel, ver)
			"vast":
				var mi := Omgeving._pand_mesh(vak, deel, true)
				mi.visibility_range_end = 900.0 * ver
			"panden":
				var houder := Node3D.new()
				Omgeving._pand_mesh(houder, deel, true)
				later.append(houder)
			"sier":
				sier.append(deel)
			"bomen":
				var b := _bos.extra(deel["pos"], deel["k"], _hoek(k), _maat)
				uit["bomen"] = b["bomen"]
				if not (b["beeld"] as Array).is_empty():
					later.append(b["beeld"][0])
					uit["volgorde"] = b["beeld"]
	if not sier.is_empty() and _sier != null:
		var s := _sier.zelfde()
		s.zet_delen(sier)
		later.append(s)
	uit["later"] = later
	uit["vak"] = vak


func _grond(vak: Node3D, k: Vector2i, deel: Dictionary, ver: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = _omgeving.grond_mat.shader
	var h: PackedFloat32Array = deel["hoogte"]
	var n := roundi(sqrt(h.size()))
	var soort := Image.new()
	soort.load_png_from_buffer(deel["soort"])
	var kleur := Image.new()
	kleur.load_webp_from_buffer(deel["kleur"])
	kleur.generate_mipmaps()
	mat.set_shader_parameter("u_vak", true)
	mat.set_shader_parameter("u_hoek", _hoek(k))
	mat.set_shader_parameter("u_maat", _maat)
	mat.set_shader_parameter("t_fijn", ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RF, h.to_byte_array())))
	mat.set_shader_parameter("t_soort", ImageTexture.create_from_image(soort))
	mat.set_shader_parameter("t_kleur", ImageTexture.create_from_image(kleur))
	mat.set_shader_parameter("t_lagen", _omgeving.beelden["lagen"])
	mat.set_shader_parameter("t_lagen_n", _omgeving.beelden["lagen_n"])
	var van := 0.0
	for t in TREDEN.size():
		var mi := MeshInstance3D.new()
		mi.mesh = _roosters[t]
		mi.material_override = mat
		var m := _hoek(k) + Vector2.ONE * _maat * 0.5
		mi.position = Vector3(m.x, 0.0, m.y)
		mi.custom_aabb = AABB(Vector3(-_maat * 0.5, -8.0, -_maat * 0.5), Vector3(_maat, 24.0, _maat))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_begin = van
		mi.visibility_range_end = float(TREDEN[t][1]) * ver
		van = float(TREDEN[t][1]) * ver
		vak.add_child(mi)


## Voor tests: wacht tot alles rond p er staat.
func laad_nu(p: Vector2) -> void:
	for i in _alle.size() + 1:
		ververs(p)
		if _taak < 0:
			break
		WorkerThreadPool.wait_for_task_completion(_taak)
		_taak = -1
		_klaar()
	while not _wacht.is_empty():
		var w: Array = _wacht.pop_front()
		(w[0] as Node3D).add_child(w[1])


func _exit_tree() -> void:
	if _taak >= 0:
		WorkerThreadPool.wait_for_task_completion(_taak)
		_taak = -1
		if _uitkomst.has("vak"):
			(_uitkomst["vak"] as Node).free()
			for n: Node in _uitkomst["later"]:
				n.free()
	for w: Array in _wacht:
		(w[1] as Node).free()
	_wacht.clear()
	Vaarroute.wis_hoogtes()
