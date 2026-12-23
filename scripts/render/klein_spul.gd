class_name KleinSpul
extends Node
## Kleine dingen (bolders, lampen, stukken touw, beslag) tellen alleen mee in de schaduw en in de weerspiegeling van het
## water zolang je dicht genoeg bij bent om dat te zien. Zelf blijven ze gewoon in beeld. In de haven scheelt dat honderden
## tekenopdrachten per beeld, want de zon tekent alles tot vier keer en de spiegeling nog een keer.
## De romp van een andere boot (113.000 driehoeken) werpt op afstand schaduw met een grove versie van zichzelf.
## Andere grote dingen, je eigen boot en alles wat toch al geen schaduw had blijven zoals ze zijn.

const MAX_MAAT := 2.4        # m (diagonaal), groter doet niet mee
const SCHADUW := 60.0        # schaduw tot zoveel keer de eigen maat: 0,3 m tot 18 m
const SPIEGEL := 50.0        # spiegeling idem; die is half zo scherp en golft
const BESLAG := 30.0         # m, het beslag van een andere vlet (vfit: 142.000 driehoeken, romp en mast blijven)
const ROMPEN := ["vhull", "vhull_lo"]
const ROMP := 30.0           # m, verder weg werpt een andere boot schaduw met een grove romp
const ROMP_DRIEHOEKEN := 3000
const PER_BEELD := 200       # zoveel dingen per beeld nakijken

var _rompen: Array = []      # [MeshInstance3D, grove romp die alleen schaduw geeft]
static var _grof := {}       # mesh -> grove mesh
var _dingen: Array = []      # [GeometryInstance3D, schaduw tot (m), spiegeling tot (m), midden (lokaal)]; 0 m = blijft zoals het is
var _i := 0


## Zoek alles onder wortel op. Pas als de wereld op zijn plek staat.
func erbij(wortel: Node) -> void:
	if not is_instance_valid(wortel) or not wortel.is_inside_tree():
		return
	var ver := float(Grafisch.wil("zicht"))
	for n in wortel.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not (g is MeshInstance3D or g is MultiMeshInstance3D):
			continue
		if g is MeshInstance3D and ((g as MeshInstance3D).mesh == null or (g as MeshInstance3D).mesh is ImmediateMesh):
			continue
		if String(g.name) in ROMPEN:
			if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				_rompen.append([g, _schaduwromp(g)])
			continue
		var maat := (g.global_transform * g.get_aabb()).size.length()
		var beslag := g.name == "vfit"
		if maat < 0.01 or (maat > MAX_MAAT and not beslag):
			continue
		var schaduw := (BESLAG if beslag else maat * SCHADUW) * ver if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON else 0.0
		var spiegel := (BESLAG if beslag else maat * SPIEGEL) * ver if g.layers == 1 else 0.0
		if schaduw > 0.0 or spiegel > 0.0:
			_dingen.append([g, schaduw, spiegel, g.get_aabb().get_center()])


## Ook alles wat er later bij komt, zoals een vlet die een andere ligplaats krijgt.
func volg(wortel: Node) -> void:
	erbij(wortel)
	wortel.child_entered_tree.connect(func(n: Node) -> void: erbij.call_deferred(n))


func aantal() -> int:
	return _dingen.size()


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		werk_bij(cam.global_position, PER_BEELD)


func werk_bij(oog: Vector3, hoeveel: int) -> void:
	_kijk_rompen(oog)
	for _k in mini(hoeveel, _dingen.size()):
		if _i >= _dingen.size():
			_i = 0
		var d: Array = _dingen[_i]
		if not is_instance_valid(d[0]):
			_dingen[_i] = _dingen[-1]
			_dingen.pop_back()
			if _dingen.is_empty():
				return
			continue
		_i += 1
		var g: GeometryInstance3D = d[0]
		var af := (g.global_transform * (d[3] as Vector3)).distance_to(oog)
		if d[1] > 0.0:
			var aan := g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if aan != _dichtbij(af, d[1], aan):
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if aan else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if d[2] > 0.0:
			var aan := g.layers == 1
			if aan != _dichtbij(af, d[2], aan):
				g.layers = TerreinGroen.LAAG_KLEIN if aan else 1      # die laag ziet de spiegelcamera niet


func _kijk_rompen(oog: Vector3) -> void:
	for i in range(_rompen.size() - 1, -1, -1):
		if not is_instance_valid(_rompen[i][0]):
			_rompen.remove_at(i)      # de grove romp zat eronder en is mee weg
			continue
		var romp: MeshInstance3D = _rompen[i][0]
		var schaduw: MeshInstance3D = _rompen[i][1]
		var dichtbij := _dichtbij(romp.global_position.distance_to(oog), ROMP, not schaduw.visible)
		if dichtbij == schaduw.visible:
			schaduw.visible = not dichtbij
			romp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if dichtbij else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _schaduwromp(romp: MeshInstance3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Schaduw"
	mi.mesh = grof(romp.mesh as ArrayMesh)
	mi.material_override = StandardMaterial3D.new()
	(mi.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	mi.layers = TerreinGroen.LAAG_KLEIN      # de camera moet de laag zien, anders geeft hij geen schaduw
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.visible = false
	romp.add_child(mi)
	return mi


## Zelfde vorm met hooguit ROMP_DRIEHOEKEN. Zonder kleur, naden en normalen kan Godot veel verder versimpelen dan bij de
## gewone LOD's (die blijven bij een romp steken op ongeveer 20.000).
static func grof(bron: ArrayMesh) -> ArrayMesh:
	if bron == null or DisplayServer.get_name() == "headless":
		return bron      # tests en de server tekenen niets
	if _grof.has(bron):
		return _grof[bron]
	var punten := PackedVector3Array()
	for s in bron.get_surface_count():
		var arr := bron.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if arr[Mesh.ARRAY_INDEX] == null:
			punten.append_array(v)
		else:
			for i: int in arr[Mesh.ARRAY_INDEX]:
				punten.append(v[i])
	var st := SurfaceTool.new()
	var los := []
	los.resize(Mesh.ARRAY_MAX)
	los[Mesh.ARRAY_VERTEX] = punten
	st.create_from_arrays(los)
	st.index()
	st.generate_normals()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	im.generate_lods(180.0, 180.0, [])
	var idx: PackedInt32Array = im.get_surface_arrays(0)[Mesh.ARRAY_INDEX]
	for l in im.get_surface_lod_count(0):
		if idx.size() <= ROMP_DRIEHOEKEN * 3:
			break
		idx = im.get_surface_lod_indices(0, l)
	var uit_arr := []
	uit_arr.resize(Mesh.ARRAY_MAX)
	uit_arr[Mesh.ARRAY_VERTEX] = im.get_surface_arrays(0)[Mesh.ARRAY_VERTEX]
	uit_arr[Mesh.ARRAY_INDEX] = idx
	var uit := ArrayMesh.new()
	uit.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, uit_arr)
	_grof[bron] = uit
	return uit


## Een tiende speling, anders knippert het op de grens.
static func _dichtbij(af: float, grens: float, nu: bool) -> bool:
	return af < (grens * 1.1 if nu else grens)
