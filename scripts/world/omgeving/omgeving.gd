class_name Omgeving
extends Node3D
## Zet de echte omgeving neer (OmgevingData): grond met de echte hoogtes, wegen en paden, en de echte gebouwen met de skyline.
## De bomen staan in Bos. De grond is één plat rooster per tegel dat de shader optilt: dat kost bijna geen laadtijd en geheugen.

const TEGEL := 200.0
## [cellen per tegel, tot welke afstand (m)] van fijn naar grof
const TREDEN := [[100, 260.0], [50, 800.0], [20, 0.0]]

static var gevel_mat: ShaderMaterial = null      # Daylight zet hier het avondlicht in
static var lamp_mat: StandardMaterial3D = null    # en hier de straatlantaarns

const Laadscherm := preload("res://scripts/ui/laadscherm.gd")
var beelden := {}
var grond_mat: ShaderMaterial = null
var verre_mat: ShaderMaterial = null      # met gaten waar de vaarroute ligt (RouteLader)
var panden := 0
var _ver: Array = []      # open water buiten de kaart (LakeData.ver_beeld)


func _init() -> void:
	beelden = OmgevingData.beelden()


func bouw_grond(lake: LakeData, site: MaasgroepSite) -> void:
	var wal := Walkant.new()
	grond_mat = ShaderMaterial.new()
	grond_mat.shader = load("res://shaders/omgeving/grond.gdshader")
	grond_mat.set_shader_parameter("t_fijn", _hoogte_beeld(lake, site, wal))
	grond_mat.set_shader_parameter("t_grof", ImageTexture.create_from_image(Image.create_from_data(
		OmgevingData.GROF_N, OmgevingData.GROF_N, false, Image.FORMAT_RF, OmgevingData.grof.to_byte_array())))
	lake.droog_naar(grond_mat)
	_ver = lake.ver_beeld()
	if not _ver.is_empty():
		grond_mat.set_shader_parameter("t_ver", _ver[0])
		grond_mat.set_shader_parameter("u_ver", _ver[1])
	for naam in ["kleur", "soort", "lagen", "lagen_n"]:
		grond_mat.set_shader_parameter("t_" + naam, beelden[naam])
	var grond := Node3D.new()
	grond.name = "Ground"
	add_child(grond)
	var roosters: Array[ArrayMesh] = []
	for t in TREDEN:
		roosters.append(_rooster(int(t[0]), TEGEL))
	# op een lager niveau wordt de grond eerder grof (alleen het beeld: lopen rekent met OmgevingData.hoogte)
	var ver := clampf(float(Grafisch.wil("zicht")), 0.5, 1.3)
	var n := int(OmgevingData.FIJN_HALF / TEGEL)
	for j in range(-n, n):
		for i in range(-n, n):
			var van := 0.0
			for t in TREDEN.size():
				var mi := _tegel(grond, roosters[t], i, j, TEGEL)
				mi.visibility_range_begin = van
				mi.visibility_range_end = float(TREDEN[t][1]) * ver
				van = float(TREDEN[t][1]) * ver
	# buiten de fijne kaart: grote tegels met een punt om de 10 m
	var groot := _rooster(40, TEGEL * 2.0)
	for j in range(-5, 5):
		for i in range(-5, 5):
			if maxi(maxi(i, -i - 1), maxi(j, -j - 1)) >= 3:
				_tegel(grond, groot, i, j, TEGEL * 2.0)
	wal.bouw(grond, site, grond_mat)
	_verre_grond()


func _tegel(ouder: Node3D, mesh: Mesh, i: int, j: int, maat: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = grond_mat
	mi.position = Vector3((i + 0.5) * maat, 0.0, (j + 0.5) * maat)
	mi.custom_aabb = AABB(Vector3(-maat * 0.5, -8.0, -maat * 0.5), Vector3(maat, 20.0, maat))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ouder.add_child(mi)
	return mi


## Hoogtekaart voor het beeld. Op het scoutingterrein ligt de grond net onder de tegels, en in het haventje onder water.
static func _hoogte_beeld(lake: LakeData, site: MaasgroepSite, wal: Walkant) -> ImageTexture:
	var h := OmgevingData.fijn.duplicate()
	var n := OmgevingData.FIJN_N
	var mid := (site.origin + Vector2.ONE * OmgevingData.FIJN_HALF) / OmgevingData.FIJN_STAP
	for j in range(maxi(int(mid.y) - 45, 0), mini(int(mid.y) + 45, n)):
		for i in range(maxi(int(mid.x) - 45, 0), mini(int(mid.x) + 45, n)):
			var x := i * OmgevingData.FIJN_STAP - OmgevingData.FIJN_HALF
			var z := j * OmgevingData.FIJN_STAP - OmgevingData.FIJN_HALF
			h[j * n + i] = GrondMesh._hoogte(lake, site, x, z, lake.land_sdf(x, z))
	wal.verlaag(h, site, lake)
	return ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RF, h.to_byte_array()))


## Plat rooster met een rok rondom, zodat er tussen tegels van verschillende fijnheid geen spleet zit.
static func _rooster(cellen: int, maat: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	var n := cellen + 3
	for j in n:
		for i in n:
			var a := clampi(i - 1, 0, cellen)
			var b := clampi(j - 1, 0, cellen)
			var rok := 1.0 if (i == 0 or j == 0 or i == n - 1 or j == n - 1) else 0.0
			v.append(Vector3(a * maat / cellen - maat * 0.5, -rok, b * maat / cellen - maat * 0.5))
	for j in n - 1:
		for i in n - 1:
			var k := j * n + i
			idx.append_array([k, k + 1, k + n, k + 1, k + n + 1, k + n])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Voorbij de echte hoogtes: vlak land tot aan de horizon, onder de skyline.
func _verre_grond() -> void:
	var a := OmgevingData.GROF_HALF
	var b := 16000.0
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for r in [a, b]:
		v.append_array([Vector3(-r, 0, -r), Vector3(r, 0, -r), Vector3(r, 0, r), Vector3(-r, 0, r)])
	for i in 4:
		var j := (i + 1) % 4
		idx.append_array([i, i + 4, j + 4, i, j + 4, j])
	var nor := PackedVector3Array()
	nor.resize(8)
	nor.fill(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	verre_mat = ShaderMaterial.new()
	verre_mat.shader = load("res://shaders/route/verre_grond.gdshader")
	if not _ver.is_empty():
		verre_mat.set_shader_parameter("t_ver", _ver[0])
		verre_mat.set_shader_parameter("u_ver", _ver[1])
	var mi := MeshInstance3D.new()
	mi.name = "FarGround"
	mi.mesh = m
	mi.material_override = verre_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func bouw_gebouwen() -> void:
	var d := OmgevingData.lees("gebouwen.bin")
	if d.is_empty():
		return
	panden = int(d["kop"]["panden"])
	gevel_mat = ShaderMaterial.new()
	gevel_mat.shader = load("res://shaders/omgeving/gevel.gdshader")
	gevel_mat.set_shader_parameter("t_lagen", beelden["lagen"])
	gevel_mat.set_shader_parameter("t_lagen_n", beelden["lagen_n"])
	var stad := Node3D.new()
	stad.name = "Stad"
	add_child(stad)
	for t: Dictionary in d["delen"]:
		if int(t["ver"]) == 1 and OmgevingData.kaart == Kaart.PLAS:
			Iconen.verf(t)
		_pand_mesh(stad, t, int(t["ver"]) == 0)
	if OmgevingData.kaart == Kaart.PLAS:
		var iconen := Iconen.new()      # Erasmusbrug, Willemsbrug, De Hef, Euromast, Maastoren
		iconen.name = "Iconen"
		add_child(iconen)
		iconen.bouw(gevel_mat)
	await Laadscherm.adem()
	bouw_kleine_werken()
	await Laadscherm.adem()
	var sier := Sier.new()
	sier.name = "Sier"
	add_child(sier)
	sier.bouw(beelden["lagen"], beelden["lagen_n"])


static func _pand_mesh(ouder: Node3D, t: Dictionary, schaduw: bool) -> MeshInstance3D:
	var vlag := (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = OmgevingData.vec3(t["pos"])
	arr[Mesh.ARRAY_NORMAL] = OmgevingData.vec3(t["nor"])
	arr[Mesh.ARRAY_TEX_UV] = OmgevingData.vec2(t["uv"])
	arr[Mesh.ARRAY_TEX_UV2] = OmgevingData.vec2(t["uv2"])
	arr[Mesh.ARRAY_CUSTOM0] = t["k0"]
	arr[Mesh.ARRAY_CUSTOM1] = t["k1"]
	arr[Mesh.ARRAY_INDEX] = t["idx"]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, vlag)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = gevel_mat
	mi.position = Vector3(float(t["x"]), 0.0, float(t["z"]))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if schaduw else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ouder.add_child(mi)
	return mi


## Steigers, bruggetjes, beschoeiing, hekken en straatlantaarns (BGT).
func bouw_kleine_werken() -> void:
	var d := OmgevingData.lees("bouwwerken.bin")
	if d.is_empty():
		return
	var ouder := Node3D.new()
	ouder.name = "KleineWerken"
	add_child(ouder)
	for t: Dictionary in d["delen"]:
		if t["soort"] == "vast":
			var mi := _pand_mesh(ouder, t, false)
			mi.visibility_range_end = 900.0 * float(Grafisch.wil("zicht"))
		elif t["soort"] == "strepen":
			_strepen(ouder, t["lijn"])
		else:
			_lampen(ouder, t["pos"])


const STREEP_VER := 160.0
const STREEP_VAK := 150.0

## Onderbroken middenstreep op de asfaltwegen, alleen van dichtbij te zien.
func _strepen(ouder: Node3D, l: PackedFloat32Array) -> void:
	var vlak := PlaneMesh.new()
	vlak.size = Vector2(1.0, 0.1)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/omgeving/streep.gdshader")
	vlak.material = mat
	var vakken := {}
	for i in range(0, l.size(), 6):
		var a := Vector3(l[i], OmgevingData.hoogte(l[i], l[i + 1]) + 0.02, l[i + 1])
		var b := Vector3(l[i + 3], OmgevingData.hoogte(l[i + 3], l[i + 4]) + 0.02, l[i + 4])
		var k := Vector2i(floori(a.x / STREEP_VAK), floori(a.z / STREEP_VAK))
		if not vakken.has(k):
			vakken[k] = []
		var z := (b - a).cross(Vector3.UP).normalized()
		vakken[k].append(Transform3D(Basis(b - a, z.cross((b - a).normalized()), z), (a + b) * 0.5))
	for k: Vector2i in vakken:
		var hart := Vector3((k.x + 0.5) * STREEP_VAK, 0.0, (k.y + 0.5) * STREEP_VAK)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = vlak
		mm.instance_count = vakken[k].size()
		for i in vakken[k].size():
			mm.set_instance_transform(i, (vakken[k][i] as Transform3D).translated(-hart))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = hart
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = STREEP_VER + STREEP_VAK * 0.5
		ouder.add_child(mi)


const LAMP_VAK := 300.0

func _lampen(ouder: Node3D, pos: PackedFloat32Array) -> void:
	var mast := CylinderMesh.new()
	mast.top_radius = 0.045
	mast.bottom_radius = 0.075
	mast.height = 1.0
	mast.radial_segments = 6
	mast.rings = 0
	mast.cap_bottom = false
	var kop := SphereMesh.new()
	kop.radius = 0.2
	kop.height = 0.3
	kop.radial_segments = 8
	kop.rings = 4
	var mast_mat := StandardMaterial3D.new()
	mast_mat.albedo_color = Color(0.20, 0.23, 0.22)
	mast_mat.roughness = 0.6
	lamp_mat = StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(0.75, 0.75, 0.72)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.72, 0.42)
	lamp_mat.emission_energy_multiplier = 0.0
	mast.material = mast_mat
	kop.material = lamp_mat
	var vakken := {}
	for i in pos.size() / 4:
		var k := Vector2i(floori(pos[i * 4] / LAMP_VAK), floori(pos[i * 4 + 2] / LAMP_VAK))
		if not vakken.has(k):
			vakken[k] = []
		vakken[k].append(i)
	for k: Vector2i in vakken:
		for deel in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mast if deel == 0 else kop
			mm.instance_count = vakken[k].size()
			for q in vakken[k].size():
				var i: int = vakken[k][q] * 4
				var h := pos[i + 3]
				var voet := Vector3(pos[i], pos[i + 1], pos[i + 2])
				mm.set_instance_transform(q, Transform3D(Basis.from_scale(Vector3(1, h, 1)), voet + Vector3(0, h * 0.5, 0)) if deel == 0
					else Transform3D(Basis.IDENTITY, voet + Vector3(0, h, 0)))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = (450.0 if deel == 0 else 1500.0) * float(Grafisch.wil("zicht"))
			ouder.add_child(mi)
