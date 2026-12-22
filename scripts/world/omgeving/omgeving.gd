class_name Omgeving
extends Node3D
## Zet de echte omgeving neer (OmgevingData): grond met de echte hoogtes, wegen en paden, en de echte gebouwen met de skyline.
## De bomen staan in Bos. De grond is één plat rooster per tegel dat de shader optilt: dat kost bijna geen laadtijd en geheugen.

const TEGEL := 200.0
## [cellen per tegel, tot welke afstand (m)] van fijn naar grof
const TREDEN := [[100, 260.0], [50, 800.0], [20, 0.0]]

static var gevel_mat: ShaderMaterial = null      # Daylight zet hier het avondlicht in

var beelden := {}
var grond_mat: ShaderMaterial = null
var panden := 0


func _init() -> void:
	beelden = OmgevingData.beelden()


func bouw_grond(lake: LakeData, site: MaasgroepSite) -> void:
	grond_mat = ShaderMaterial.new()
	grond_mat.shader = load("res://shaders/omgeving/grond.gdshader")
	grond_mat.set_shader_parameter("t_fijn", _hoogte_beeld(lake, site))
	grond_mat.set_shader_parameter("t_grof", ImageTexture.create_from_image(Image.create_from_data(
		OmgevingData.GROF_N, OmgevingData.GROF_N, false, Image.FORMAT_RF, OmgevingData.grof.to_byte_array())))
	for naam in ["kleur", "soort", "lagen", "lagen_n"]:
		grond_mat.set_shader_parameter("t_" + naam, beelden[naam])
	var grond := Node3D.new()
	grond.name = "Ground"
	add_child(grond)
	var roosters: Array[ArrayMesh] = []
	for t in TREDEN:
		roosters.append(_rooster(int(t[0]), TEGEL))
	var n := int(OmgevingData.GROF_HALF / TEGEL)
	for j in range(-n, n):
		for i in range(-n, n):
			var binnen := maxi(maxi(i, -i - 1), maxi(j, -j - 1)) < 6      # binnen de fijne kaart
			var van := 0.0
			for t in (TREDEN.size() if binnen else 1):
				var mi := MeshInstance3D.new()
				mi.mesh = roosters[t] if binnen else roosters[TREDEN.size() - 1]
				mi.material_override = grond_mat
				mi.position = Vector3((i + 0.5) * TEGEL, 0.0, (j + 0.5) * TEGEL)
				mi.custom_aabb = AABB(Vector3(-TEGEL * 0.5, -8.0, -TEGEL * 0.5), Vector3(TEGEL, 20.0, TEGEL))
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if binnen:
					mi.visibility_range_begin = van
					mi.visibility_range_end = float(TREDEN[t][1])
					van = float(TREDEN[t][1])
				grond.add_child(mi)
	_verre_grond()


## Hoogtekaart voor het beeld. Op het scoutingterrein ligt de grond net onder de tegels, en in het haventje onder water.
static func _hoogte_beeld(lake: LakeData, site: MaasgroepSite) -> ImageTexture:
	var h := OmgevingData.fijn.duplicate()
	var n := OmgevingData.FIJN_N
	var mid := (site.origin + Vector2.ONE * OmgevingData.FIJN_HALF) / OmgevingData.FIJN_STAP
	for j in range(maxi(int(mid.y) - 45, 0), mini(int(mid.y) + 45, n)):
		for i in range(maxi(int(mid.x) - 45, 0), mini(int(mid.x) + 45, n)):
			var x := i * OmgevingData.FIJN_STAP - OmgevingData.FIJN_HALF
			var z := j * OmgevingData.FIJN_STAP - OmgevingData.FIJN_HALF
			h[j * n + i] = GrondMesh._hoogte(lake, site, x, z, lake.land_sdf(x, z))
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
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.25, 0.16)
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "FarGround"
	mi.mesh = m
	mi.material_override = mat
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
	var vlag := (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	for t: Dictionary in d["delen"]:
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
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if int(t["ver"]) == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stad.add_child(mi)
