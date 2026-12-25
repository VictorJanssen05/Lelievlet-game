class_name WorldBuilder
extends Node3D
## Builds the entire Kralingse Plas world: vertex-colored terrain, swaying MultiMesh trees & reeds,
## villas/flats/Rotterdam skyline + Euromast, De Ster & De Lelie windmills, Maasgroep 18 marina
## with moored vlets & Dutch flag, Pannenkoekhuis De Nachtegaal, 4 AI sailing vlets, and 7 swans.

const Laadscherm := preload("res://scripts/ui/laadscherm.gd")
const MAX_REEDS := 3000
const GROUND_SEG := 260

var env: EnvState
var lake: LakeData
var boat_builder: BoatBuilder

var sway_mats: Array[ShaderMaterial] = []
var mills: Array = []          # [{node, rotor}]
var moored: Array[Node3D] = []
var rekendraad: Rekendraad = null      # hier rekenen de AI-boten op, als main hem geeft
var ai_boats: Array = []       # [{b, sk: AISkipper, st, vel}]
## De AI-zeilboten als windverstoorders voor de boot van de speler ([{x, z, yaw}]).
func ai_fleet() -> Array:
	var uit: Array = []
	for a_d in ai_boats:
		var ph: BoatPhysics4 = a_d["sk"].phys
		uit.append({"x": ph.pos.x, "z": ph.pos.z, "yaw": ph.yaw})
	return uit


var player_fleet: Dictionary = {}   # {x, z, yaw} of the player's boat (main.gd), for the AI's dirty wind
var swans: Array = []          # [{node, x, z, a}]
var site: MaasgroepSite = null          # indeling terrein Maasgroep 18 (kade, steigers, gebouwen)
var site_builder: MaasgroepBuilder = null
var bos: Bos = null
var omgeving: Omgeving = null            # de echte plas uit open gegevens (tools/omgeving)


func build_all(env_state: EnvState, lake_data: LakeData, builder: BoatBuilder, shore_only := false, na_grond := Callable()) -> void:
	env = env_state
	lake = lake_data
	boat_builder = builder
	site = Kaart.site(lake)

	_build_terrain()
	await Laadscherm.adem()
	if na_grond.is_valid():
		await na_grond.call()
	_build_vegetation(shore_only)
	await Laadscherm.adem()
	await _build_buildings()
	if lake.kaart == Kaart.PLAS:
		_build_windmills()
	await Laadscherm.adem()
	if shore_only:
		return
	await _build_marina()
	if lake.route != null:
		var sluis := SluisBouw.new()
		sluis.bouw()
		if omgeving != null and omgeving.grond_mat != null:
			sluis.wegdek(omgeving.grond_mat)
		add_child(sluis)
	elif lake.kaart == Kaart.PLAS:
		var sluis := Sluis.new()
		sluis.bouw(lake)
		add_child(sluis)
	if lake.route != null and omgeving != null:
		var sluizen := RouteSluizen.new()
		sluizen.bouw(env, lake.route)
		add_child(sluizen)
		var lader := RouteLader.new()
		lader.setup(omgeving, bos)
		add_child(lader)
	await _build_ai_and_swans()


func _build_terrain() -> void:
	if OmgevingData.klaar():
		omgeving = Omgeving.new()
		omgeving.name = "Omgeving"
		add_child(omgeving)
		omgeving.bouw_grond(lake, site)
		return
	# grof raster met fijne vakjes langs de oever (scherpe waterlijn), zie GrondMesh
	var g := GrondMesh.bouw(lake, site)
	var verts: PackedVector3Array = g["verts"]
	var cols: PackedColorArray = g["cols"]
	var indices: PackedInt32Array = g["indices"]

	var norms := _compute_smooth_normals(verts, indices)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = indices
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")
	mat.set_shader_parameter("t_gras", TerreinMaterialen.tex("grasgrond_kleur.jpg"))
	mat.set_shader_parameter("u_gras", 1.0 if Grafisch.wil("detail") else 0.0)

	# In tegels, zodat alleen de grond die in beeld is getekend wordt (het was een mesh van 2400 m).
	var ground := Node3D.new()
	ground.name = "Ground"
	add_child(ground)
	for deel in grond_tegels(arr):
		var mi := MeshInstance3D.new()
		mi.mesh = deel
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ground.add_child(mi)

	# Far outer ground ring (1150 .. 9000 m)
	var ring_verts := PackedVector3Array()
	var ring_norms := PackedVector3Array()
	var ring_idx := PackedInt32Array()
	var segs := 64
	for i in range(segs + 1):
		var a := TAU * float(i) / float(segs)
		var ca := cos(a)
		var sa := sin(a)
		ring_verts.append(Vector3(ca * 1150.0, 0.55, sa * 1150.0))
		ring_verts.append(Vector3(ca * 9000.0, 0.55, sa * 9000.0))
		ring_norms.append(Vector3.UP)
		ring_norms.append(Vector3.UP)
	for i in range(segs):
		var k := i * 2
		ring_idx.append_array([k, k + 2, k + 1, k + 1, k + 2, k + 3])
	var r_arr := []
	r_arr.resize(Mesh.ARRAY_MAX)
	r_arr[Mesh.ARRAY_VERTEX] = ring_verts
	r_arr[Mesh.ARRAY_NORMAL] = ring_norms
	r_arr[Mesh.ARRAY_INDEX] = ring_idx
	var r_mesh := ArrayMesh.new()
	r_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r_arr)
	var far_mat := StandardMaterial3D.new()
	far_mat.albedo_color = Color(0.14, 0.22, 0.11)
	far_mat.roughness = 0.95
	far_mat.cull_mode = BaseMaterial3D.CULL_DISABLED   # de ring was van bovenaf onzichtbaar (je zag er water)
	var far := MeshInstance3D.new()
	far.name = "FarGround"
	far.mesh = r_mesh
	far.material_override = far_mat
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(far)


const GROND_TEGEL := 200.0     # m

## Zelfde punten, normalen en kleuren, alleen de driehoeken verdeeld over vierkante tegels.
static func grond_tegels(arr: Array) -> Array[ArrayMesh]:
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var per := {}
	for t in range(0, indices.size(), 3):
		var c := (verts[indices[t]] + verts[indices[t + 1]] + verts[indices[t + 2]]) / 3.0
		var k := Vector2i(floori(c.x / GROND_TEGEL), floori(c.z / GROND_TEGEL))
		if not per.has(k):
			per[k] = [{}, PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
		var d: Array = per[k]
		for q in 3:
			var o := indices[t + q]
			if not d[0].has(o):
				d[0][o] = d[1].size()
				d[1].append(verts[o]); d[2].append(norms[o]); d[3].append(cols[o])
			d[4].append(d[0][o])
	var uit: Array[ArrayMesh] = []
	for d: Array in per.values():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = d[1]
		a[Mesh.ARRAY_NORMAL] = d[2]
		a[Mesh.ARRAY_COLOR] = d[3]
		a[Mesh.ARRAY_INDEX] = d[4]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		uit.append(m)
	return uit


## Kleine dingen (bolders, lampen, kratten) niet tekenen als ze in beeld nog maar een paar pixels groot zijn.
const KLEIN := 4.0            # m, grotere dingen blijven altijd staan
const KLEIN_VER := 220.0      # x de eigen grootte

static func kleine_dingen(wortel: Node) -> int:
	var tel := 0
	var fijn: bool = Grafisch.niveau() >= Grafisch.Niveau.HOOG
	for n in wortel.find_children("*", "MeshInstance3D", true, false):
		var g := n as MeshInstance3D
		if g.mesh == null or g.mesh is ImmediateMesh or g.visibility_range_end > 0.0:
			continue
		var maat := (g.global_transform * g.get_aabb()).get_longest_axis_size()
		if maat <= 0.0 or maat >= KLEIN:
			continue
		g.visibility_range_end = maxf(45.0, maat * KLEIN_VER) * float(Grafisch.wil("zicht"))
		if not fijn and maat < 0.25:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tel += 1
	return tel


static func _compute_smooth_normals(verts: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var n := verts.size()
	var norms := PackedVector3Array()
	norms.resize(n)
	for i in range(n):
		norms[i] = Vector3.ZERO
	var t_cnt := indices.size() / 3
	for t in range(t_cnt):
		var i0 := indices[t * 3]
		var i1 := indices[t * 3 + 1]
		var i2 := indices[t * 3 + 2]
		var fn := (verts[i2] - verts[i0]).cross(verts[i1] - verts[i0])
		norms[i0] += fn
		norms[i1] += fn
		norms[i2] += fn
	for i in range(n):
		norms[i] = norms[i].normalized() if norms[i].length_squared() > 1e-8 else Vector3.UP
	return norms


func _make_sway_mat(amount: float, shader: String = "res://shaders/sway.gdshader") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(shader)
	m.set_shader_parameter("u_amount", amount)
	m.set_shader_parameter("u_sway_t", 0.0)
	sway_mats.append(m)
	return m


## Strook van een punt op het land tot in het water: [van, tot, halve breedte].
func _zicht(p: Vector2) -> Array:
	var g := lake.land_grad(p.x, p.y).normalized()
	return [p, p - g * (lake.land_sdf(p.x, p.y) + 10.0), 24.0]


func _build_vegetation(shore_only := false) -> void:
	# Open plekken: van de molens en het pannenkoekenhuis recht naar het water, zodat je ze vanaf de plas ziet
	var vrij: Array = []
	if lake.kaart == Kaart.PLAS:
		for mp in lake.poi.get("mills", [[566.1, 860.6], [653.6, 888.6]]):
			vrij.append(_zicht(lake.place_on_land(float(mp[0]), float(mp[1]), 6.0)))
		var pk: Array = lake.poi.get("pannenkoek", [800.5, -346.4])
		vrij.append(_zicht(lake.place_on_land(float(pk[0]), float(pk[1]), 20.0)))
	# Sluis Kralingseverlaat: de kolk en de vaargeul ervoor blijven open (geen bomen over het water)
	var sl: Dictionary = lake.poi.get("sluis", {})
	if not sl.is_empty():
		var bu := Vector2(sl["as"][0][0], sl["as"][0][1])
		var bi := Vector2(sl["as"][1][0], sl["as"][1][1])
		vrij.append([bu - (bi - bu).normalized() * 15.0, bi + (bi - bu).normalized() * 60.0, 9.0])
	if lake.route != null:
		vrij.append_array(Vaarroute.vaargeul())
	vrij.append_array(site.havens.kaal())
	bos = Bos.new()
	bos.zet(self, lake, site, vrij, _make_sway_mat(0.010, "res://shaders/terrein/boomkaart.gdshader"))
	sway_mats.append_array(bos.mats.slice(1))      # de eerste zit er al in
	if not shore_only:
		add_child(BosDichtbij.new(bos))
	# Hier eindigde de toevalsreeks van de oude bomen: zo blijven riet, huizen, zwanen en AI-vletten staan waar ze stonden
	env.reset_rng(1559787123)
	if omgeving != null and not omgeving.beelden.is_empty():
		# riet, gras en bloemen op de echte plekken
		var kaal := site.havens.kaal()
		if lake.route != null:
			kaal.append_array(Vaarroute.vaargeul())
		var groen := OeverGroen.new()
		groen.setup(lake, site, kaal, OmgevingData.soort_beeld)
		add_child(groen)
		var meubels := Meubels.new()
		meubels.bouw(lake, site)
		add_child(meubels)
		if lake.kaart == Kaart.PLAS:
			Uitkijktoren.bouw(self)
		for wat in [OnderGroei.Wat.KRUIDEN, OnderGroei.Wat.GAZON]:
			var onder := OnderGroei.new()
			onder.setup(wat, lake, site, kaal, OmgevingData.soort_beeld)
			add_child(onder)
		env.reset_rng(1749660578)      # en hier die van het oude riet hieronder
		return

	# ---- Shoreline Reeds (Riet), alleen in de vorige omgeving (--oude-plas) ----
	var r_verts := PackedVector3Array()
	var r_cols := PackedColorArray()
	var r_norms := PackedVector3Array()
	var r_indices := PackedInt32Array()
	for _b in range(9):
		var a := env.rnd() * TAU
		var rad := env.rnd() * 0.5
		var h := 1.5 + env.rnd() * 0.9
		var lean := (env.rnd() - 0.5) * 0.4
		var bx := cos(a) * rad
		var bz := sin(a) * rad
		var w := 0.035
		var ca := cos(a + 1.57) * w
		var sa := sin(a + 1.57) * w
		# Tapered, bowed blades. One batch; leave the shoreline RNG untouched.
		var base := Vector3(bx, 0.0, bz)
		var mid := base + Vector3(lean * 0.22, h * 0.62, lean * 0.11)
		var tip := base + Vector3(lean + bx * 0.45, h, lean * 0.5 + bz * 0.45)
		var half_width := Vector3(ca, 0, sa)
		var n := Vector3(cos(a), 0.54, sin(a)).normalized()
		var points := [base - half_width, base + half_width, mid - half_width * 0.62, mid + half_width * 0.62, tip]
		var green := Color(0.14, 0.27, 0.085).lerp(Color(0.46, 0.41, 0.16), rad * 1.8)
		for j in [0, 1, 2, 2, 1, 3, 2, 3, 4]:
			r_indices.append(r_verts.size() + j)
		for idx in points.size():
			r_verts.append(points[idx])
			r_cols.append(green * 0.44 if idx < 2 else (green if idx < 4 else Color(0.67, 0.59, 0.29)))
			r_norms.append(n)
	var reed_arr := []
	reed_arr.resize(Mesh.ARRAY_MAX)
	reed_arr[Mesh.ARRAY_VERTEX] = r_verts
	reed_arr[Mesh.ARRAY_NORMAL] = r_norms
	reed_arr[Mesh.ARRAY_INDEX] = r_indices
	reed_arr[Mesh.ARRAY_COLOR] = r_cols
	var reed_mesh := ArrayMesh.new()
	reed_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, reed_arr)
	reed_mesh.surface_set_material(0, _make_sway_mat(0.03))

	var reed_xforms: Array[Transform3D] = []
	var shore_n := lake.lake_shore.size()
	var sx0 := float(lake.start_point["x"])
	var sz0 := float(lake.start_point["z"])
	if shore_n > 0:
		var rt := 0
		while reed_xforms.size() < MAX_REEDS and rt < MAX_REEDS * 30:
			rt += 1
			var sp := lake.lake_shore[int(floorf(env.rnd() * float(shore_n))) % shore_n]
			var x := sp.x + (env.rnd() - 0.5) * 18.0
			var z := sp.y + (env.rnd() - 0.5) * 18.0
			var s := lake.land_sdf(x, z)
			if s < -4.5 or s > 4.5 or lake.is_beach(x, z, s) or EnvState.vnoise(x / 45.0, z / 45.0) < 0.32:
				continue
			if Vector2(x - sx0, z - sz0).length() < 70.0 or site.contains(x, z, 12.0):
				continue
			var k := 0.8 + env.rnd() * 0.5
			reed_xforms.append(Transform3D(Basis(Vector3.UP, env.rnd() * TAU).scaled(Vector3(k, k, k)), Vector3(x, lake.ground_h(x, z, s) - 0.1, z)))

	# geen riet langs de kades van de jachthavens; pas hier weghalen, dan blijft de toevalsreeks gelijk
	var kaal := site.havens.kaal()
	if lake.route != null:
		kaal.append_array(Vaarroute.vaargeul())
	reed_xforms = reed_xforms.filter(func(t: Transform3D) -> bool:
		var p := Vector2(t.origin.x, t.origin.z)
		return not kaal.any(func(v: Array) -> bool: return Geometry2D.get_closest_point_to_segment(p, v[0], v[1]).distance_to(p) < v[2]))

	var reed_mm := MultiMesh.new()
	reed_mm.transform_format = MultiMesh.TRANSFORM_3D
	reed_mm.mesh = reed_mesh
	reed_mm.instance_count = reed_xforms.size()
	for i in range(reed_xforms.size()):
		reed_mm.set_instance_transform(i, reed_xforms[i])
	var reeds_n := MultiMeshInstance3D.new()
	reeds_n.name = "Reeds"
	reeds_n.multimesh = reed_mm
	reeds_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(reeds_n)


static func _make_facade_pair(floors: int, cols_n: int, base_hex: String, win_hex: String, lit_prob: float, seed_val: int) -> Dictionary:
	var s := 256
	var img := Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	var em_img := Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	var base_c := Color.html(base_hex)
	var win_c := Color.html(win_hex)
	var frame_c := Color.html("#e8dfd2")
	var lit_warm1 := Color.html("#ffbe5c")
	var lit_warm2 := Color.html("#ff9642")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	img.fill(base_c)
	em_img.fill(Color(0.0, 0.0, 0.0, 1.0))
	var fh := float(s) / float(floors)
	var cw := float(s) / float(cols_n)
	for f in range(floors):
		for c in range(cols_n):
			var is_lit := rng.randf() < lit_prob
			var lc := lit_warm1.lerp(lit_warm2, rng.randf())
			var margin := rng.randf_range(0.14, 0.24)
			var blind := rng.randf_range(0.0, 0.42) if rng.randf() < 0.4 else 0.0
			var x0 := int(c * cw + cw * margin)
			var y0 := int(f * fh + fh * 0.22)
			var x1 := int(c * cw + cw * (1.0 - margin))
			var y1 := int(f * fh + fh * 0.78)
			for y in range(maxi(0, y0 - 2), mini(s, y1 + 2)):
				for x in range(maxi(0, x0 - 2), mini(s, x1 + 2)):
					if x >= x0 and x < x1 and y >= y0 and y < y1:
						var v := float(y - y0) / maxf(1.0, y1 - y0)
						if (x == ((x0 + x1) >> 1) and cw > 24) or v < blind:
							img.set_pixel(x, y, frame_c.darkened(0.32))
							continue
						var glass := win_c.lerp(Color(0.52, 0.63, 0.70), (1.0 - v) * 0.76)
						img.set_pixel(x, y, lc if is_lit else glass)
						if is_lit:
							em_img.set_pixel(x, y, lc)
					else:
						img.set_pixel(x, y, frame_c)
	img.generate_mipmaps()
	em_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(img),
		"emission": ImageTexture.create_from_image(em_img),
	}


static func _make_facade_tex(floors: int, cols_n: int, base_hex: String, win_hex: String) -> ImageTexture:
	return _make_facade_pair(floors, cols_n, base_hex, win_hex, 0.0, 101)["albedo"]


static func _make_gable_prism_mesh() -> ArrayMesh:
	var pts := [
		Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.0, -0.5), Vector3(0.5, 1.0, 0.0),
		Vector3(-0.5, 1.0, 0.0), Vector3(-0.5, 0.0, 0.5), Vector3(0.5, 0.0, 0.5),
	]
	var tris := [0, 1, 3, 1, 2, 3, 4, 2, 5, 4, 3, 2, 0, 3, 4, 1, 5, 2]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for t in range(0, tris.size(), 3):
		var a: Vector3 = pts[tris[t]]
		var b: Vector3 = pts[tris[t + 1]]
		var c: Vector3 = pts[tris[t + 2]]
		var fn := (c - a).cross(b - a).normalized()
		verts.append_array([a, b, c])
		norms.append_array([fn, fn, fn])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _build_buildings() -> void:
	if omgeving != null:
		await omgeving.bouw_gebouwen()
		return
	# Echte gebouwen (3D Rotterdam + 3D BAG, zie Stad); zonder dat bestand de oude verzonnen huizen en skyline
	if Stad.beschikbaar():
		var stad := Stad.new()
		stad.bouw()
		add_child(stad)
		return
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var roof_mesh := _make_gable_prism_mesh()

	var villa_pair := _make_facade_pair(2, 3, "#ffffff", "#18222e", 0.13, 1001)
	var villa_mat := StandardMaterial3D.new()
	villa_mat.albedo_texture = villa_pair["albedo"]
	villa_mat.vertex_color_use_as_albedo = true
	villa_mat.roughness = 0.82
	villa_mat.emission_enabled = true
	villa_mat.emission_texture = villa_pair["emission"]
	villa_mat.emission_energy_multiplier = 0.75

	var flat_pair := _make_facade_pair(5, 6, "#ffffff", "#1a2430", 0.10, 2002)
	var flat_mat := StandardMaterial3D.new()
	flat_mat.albedo_texture = flat_pair["albedo"]
	flat_mat.vertex_color_use_as_albedo = true
	flat_mat.roughness = 0.82
	flat_mat.emission_enabled = true
	flat_mat.emission_texture = flat_pair["emission"]
	flat_mat.emission_energy_multiplier = 0.65

	var roof_mat := StandardMaterial3D.new()
	roof_mat.vertex_color_use_as_albedo = true
	roof_mat.roughness = 0.84
	roof_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var tower_pair := _make_facade_pair(14, 8, "#8c96a4", "#24303e", 0.08, 3003)
	var tower_mat := StandardMaterial3D.new()
	tower_mat.albedo_texture = tower_pair["albedo"]
	tower_mat.vertex_color_use_as_albedo = true
	tower_mat.roughness = 0.55
	tower_mat.metallic = 0.25
	tower_mat.emission_enabled = true
	tower_mat.emission_texture = tower_pair["emission"]
	tower_mat.emission_energy_multiplier = 0.85

	var wall_cols := [Color(0.56, 0.19, 0.13), Color(0.84, 0.76, 0.64), Color(0.32, 0.15, 0.11), Color(0.72, 0.48, 0.28)]
	var flat_cols := [Color(0.54, 0.24, 0.17), Color(0.68, 0.60, 0.50), Color(0.36, 0.36, 0.40), Color(0.46, 0.20, 0.16)]
	var roof_cols := [Color(0.14, 0.14, 0.18), Color(0.56, 0.19, 0.10), Color(0.16, 0.22, 0.28)]

	var villas: Array = []
	var flats: Array = []
	var towers: Array = []
	var sx := float(lake.start_point["sx"])
	var sz := float(lake.start_point["sz"])

	var step := 26
	var x := -1180
	while x < 1180:
		var z := -1180
		while z < 1180:
			var jx := float(x) + (env.rnd() - 0.5) * 8.0
			var jz := float(z) + (env.rnd() - 0.5) * 8.0
			var s := lake.land_sdf(jx, jz)
			if lake.lu_at(jx, jz) == 3 and s >= 25.0 and env.rnd() >= 0.18 and Vector2(jx - sx, jz - sz).length() >= 60.0 and not site.contains(jx, jz, 15.0):
				var g := lake.land_grad(jx, jz)
				var rot := atan2(-g.y, g.x) + (0.0 if env.rnd() < 0.5 else PI * 0.5)
				if s < 230.0:
					villas.append({"x": jx, "z": jz, "rot": rot, "w": 10.0 + env.rnd() * 7.0, "d": 9.0 + env.rnd() * 4.0, "h": 6.0 + env.rnd() * 4.0, "wall": wall_cols[int(env.rnd() * 4.0) % 4], "roof": roof_cols[int(env.rnd() * 3.0) % 3]})
				else:
					flats.append({"x": jx, "z": jz, "rot": roundf(rot / 1.5708) * 1.5708, "w": 16.0 + env.rnd() * 12.0, "d": 11.0 + env.rnd() * 5.0, "h": 10.0 + env.rnd() * 9.0, "wall": flat_cols[int(env.rnd() * 4.0) % 4]})
			z += step
		x += step

	# Rotterdam skyline to SW
	for _i in range(26):
		var brg := deg_to_rad(222.0 + env.rnd() * 42.0)
		var d := 2700.0 + env.rnd() * 1500.0
		towers.append({"x": sin(brg) * d, "z": -cos(brg) * d, "y": 0.5, "rot": env.rnd() * 3.0, "w": 22.0 + env.rnd() * 26.0, "d": 22.0 + env.rnd() * 20.0, "h": 50.0 + env.rnd() * env.rnd() * 160.0, "wall": Color(0.62 + env.rnd() * 0.15, 0.66 + env.rnd() * 0.14, 0.72 + env.rnd() * 0.12)})

	# De oever is nu bos: huizen die daarin zouden staan blijven weg
	villas = villas.filter(func(v: Dictionary) -> bool: return lake.land_sdf(v["x"], v["z"]) > Bos.DIEP + 12.0)
	_spawn_building_batch("Villas", villas, box, villa_mat, roof_mesh, roof_mat)
	_spawn_building_batch("Flats", flats, box, flat_mat, null, null)
	_spawn_building_batch("SkylineTowers", towers, box, tower_mat, null, null)

	# Euromast
	var em := Node3D.new()
	em.name = "Euromast"
	var conc := StandardMaterial3D.new()
	conc.albedo_color = Color(0.80, 0.80, 0.78)
	conc.roughness = 0.85
	for part in [[4.5, 4.5, 100.0, 50.0], [15.0, 15.0, 6.0, 98.0], [1.8, 2.2, 85.0, 142.0]]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = float(part[0])
		cm.bottom_radius = float(part[1])
		cm.height = float(part[2])
		cm.radial_segments = 12
		mi.mesh = cm
		mi.material_override = conc
		mi.position.y = float(part[3])
		em.add_child(mi)
	var em_beacon := MeshInstance3D.new()
	var bs_m := SphereMesh.new()
	bs_m.radius = 4.2
	bs_m.height = 8.4
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(1.0, 0.18, 0.12)
	b_mat.emission_enabled = true
	b_mat.emission = Color(1.0, 0.20, 0.10)
	b_mat.emission_energy_multiplier = 4.5
	em_beacon.mesh = bs_m
	em_beacon.material_override = b_mat
	em_beacon.position.y = 186.0
	em.add_child(em_beacon)

	var eb := deg_to_rad(243.0)
	em.position = Vector3(sin(eb) * 4300.0, 0.0, -cos(eb) * 4300.0)
	add_child(em)


func _spawn_building_batch(batch_name: String, list: Array, box: BoxMesh, mat: Material, roof_mesh: ArrayMesh, roof_mat: Material) -> void:
	if list.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	mm.instance_count = list.size()

	var rmm: MultiMesh = null
	if roof_mesh != null:
		rmm = MultiMesh.new()
		rmm.transform_format = MultiMesh.TRANSFORM_3D
		rmm.use_colors = true
		rmm.mesh = roof_mesh
		rmm.instance_count = list.size()

	for i in range(list.size()):
		var b: Dictionary = list[i]
		var bx := float(b["x"])
		var bz := float(b["z"])
		var bh := float(b["h"])
		var bw := float(b["w"])
		var bd := float(b["d"])
		var by := float(b["y"]) if b.has("y") else (lake.ground_h(bx, bz, lake.land_sdf(bx, bz)) - 0.3)
		var rot := Basis(Vector3.UP, float(b["rot"]))
		mm.set_instance_transform(i, Transform3D(rot.scaled(Vector3(bw, bh, bd)), Vector3(bx, by + bh * 0.5, bz)))
		var weathering := 0.5 + 0.5 * sin(bx * 1.41 + bz * 0.39)
		var wall: Color = b["wall"]
		mm.set_instance_color(i, wall.lerp(wall.darkened(0.21), weathering))
		if rmm != null:
			rmm.set_instance_transform(i, Transform3D(rot.scaled(Vector3(bw * 1.06, bd * lerpf(0.40, 0.62, weathering), bd * 1.1)), Vector3(bx, by + bh, bz)))
			var tile: Color = b["roof"]
			rmm.set_instance_color(i, tile.darkened(0.22 * (1.0 - weathering)))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = batch_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	if rmm != null:
		var rmmi := MultiMeshInstance3D.new()
		rmmi.name = batch_name + "Roofs"
		rmmi.multimesh = rmm
		rmmi.material_override = roof_mat
		rmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rmmi)


func _build_windmills() -> void:
	if OmgevingData.klaar():
		for m: Dictionary in Molen.MOLENS:      # op de echte plek en maat
			var mo := Molen.new()
			mo.name = "Molen" + str(m["naam"]).replace(" ", "")
			mo.maak(m)
			mo.position = Vector3(m["x"], OmgevingData.hoogte(m["x"], m["z"]), m["z"])
			add_child(mo)
			mills.append({"node": mo.kap, "rotor": mo.rotor})
		return
	var body_m := StandardMaterial3D.new()
	body_m.albedo_color = Color(0.24, 0.26, 0.20)
	var white_m := StandardMaterial3D.new()
	white_m.albedo_color = Color(0.90, 0.90, 0.86)
	var base_m := StandardMaterial3D.new()
	base_m.albedo_color = Color(0.45, 0.22, 0.17)

	# Lattice sail texture
	var lat_img := Image.create_empty(32, 128, false, Image.FORMAT_RGBA8)
	lat_img.fill(Color(0, 0, 0, 0))
	var lat_col := Color.html("#e8e2d6")
	for y in range(128):
		if y % 10 < 2:
			for x in range(32):
				lat_img.set_pixel(x, y, lat_col)
		lat_img.set_pixel(0, y, lat_col)
		lat_img.set_pixel(1, y, lat_col)
		lat_img.set_pixel(30, y, lat_col)
		lat_img.set_pixel(31, y, lat_col)
	var lat_m := StandardMaterial3D.new()
	lat_m.albedo_texture = ImageTexture.create_from_image(lat_img)
	lat_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	lat_m.cull_mode = BaseMaterial3D.CULL_DISABLED

	for mp in lake.poi.get("mills", [[566.1, 860.6], [653.6, 888.6]]):
		# De Lelie en De Ster staan op de smalle Plaszoom (OpenStreetMap): niet verder landinwaarts schuiven
		var p := lake.place_on_land(float(mp[0]), float(mp[1]), 6.0)
		var y := lake.ground_h(p.x, p.y, lake.land_sdf(p.x, p.y))
		var g := Node3D.new()
		g.name = "Windmill"

		var b_mi := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = 4.6
		bc.bottom_radius = 5.0
		bc.height = 6.0
		bc.radial_segments = 8
		b_mi.mesh = bc
		b_mi.material_override = base_m
		b_mi.position.y = 3.0
		g.add_child(b_mi)

		var t_mi := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = 2.6
		tc.bottom_radius = 4.4
		tc.height = 13.0
		tc.radial_segments = 8
		t_mi.mesh = tc
		t_mi.material_override = body_m
		t_mi.position.y = 12.5
		g.add_child(t_mi)

		var gal := MeshInstance3D.new()
		var gc := CylinderMesh.new()
		gc.top_radius = 7.0
		gc.bottom_radius = 7.0
		gc.height = 0.4
		gc.radial_segments = 16
		gal.mesh = gc
		gal.material_override = white_m
		gal.position.y = 6.2
		g.add_child(gal)

		var cap := MeshInstance3D.new()
		var cs := SphereMesh.new()
		cs.radius = 3.0
		cs.height = 4.8
		cap.mesh = cs
		cap.material_override = body_m
		cap.scale = Vector3(1.0, 0.8, 1.2)
		cap.position.y = 19.0
		g.add_child(cap)

		var rotor := Node3D.new()
		rotor.position = Vector3(0.0, 19.5, -3.6)
		for k in range(4):
			var arm := Node3D.new()
			arm.rotation.z = float(k) * PI * 0.5
			var spar := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.35, 12.0, 0.35)
			spar.mesh = sm
			spar.material_override = white_m
			spar.position.y = 6.0
			arm.add_child(spar)
			var sail := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(2.2, 10.0)
			sail.mesh = qm
			sail.material_override = lat_m
			sail.position = Vector3(1.3, 6.8, 0.0)
			arm.add_child(sail)
			rotor.add_child(arm)
		g.add_child(rotor)
		g.position = Vector3(p.x, y, p.y)
		add_child(g)
		mills.append({"node": g, "rotor": rotor})


func _build_marina() -> void:
	# Terrein van Maasgroep 18: kade, steigers, gebouwen, vlaggen, afgemeerde vletten en MS Bink
	site_builder = Kaart.bouwer(lake, env)
	await site_builder.build(site, lake, boat_builder)
	add_child(site_builder)
	moored = site_builder.moored

	if lake.kaart != Kaart.PLAS:
		return
	# Pannenkoekhuis De Nachtegaal (east shore — warm cozy lit windows!); met Stad staat het echte gebouw er al
	if Stad.beschikbaar():
		return
	var pk_arr: Array = lake.poi.get("pannenkoek", [800.5, -346.4])
	var pk_p := lake.place_on_land(float(pk_arr[0]), float(pk_arr[1]), 20.0)
	var pk_y := lake.ground_h(pk_p.x, pk_p.y, lake.land_sdf(pk_p.x, pk_p.y)) - 0.1
	var pav_pair := _make_facade_pair(1, 5, "#ffffff", "#22262e", 0.80, 5005)
	var pav_mat := StandardMaterial3D.new()
	pav_mat.albedo_texture = pav_pair["albedo"]
	pav_mat.albedo_color = Color(0.52, 0.36, 0.22)
	pav_mat.emission_enabled = true
	pav_mat.emission_texture = pav_pair["emission"]
	pav_mat.emission_energy_multiplier = 1.15
	var pav := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(16.0, 5.0, 10.0)
	pav.mesh = pb
	pav.material_override = pav_mat
	pav.position = Vector3(pk_p.x, pk_y + 2.5, pk_p.y)
	pav.rotation.y = 0.5
	add_child(pav)

	var pr_mat := StandardMaterial3D.new()
	pr_mat.albedo_color = Color(0.25, 0.20, 0.18)
	pr_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pr := MeshInstance3D.new()
	pr.mesh = _make_gable_prism_mesh()
	pr.material_override = pr_mat
	pr.scale = Vector3(17.0, 4.0, 11.0)
	pr.position = Vector3(pk_p.x, pk_y + 5.0, pk_p.y)
	pr.rotation.y = 0.5
	add_child(pr)


func _safe_ellipse(cx: float, cz: float, rx: float, rz: float) -> Array:
	for _k in range(12):
		var ok := lake.land_sdf(cx, cz) < -40.0
		var a := 0.0
		while a < TAU and ok:
			ok = lake.land_sdf(cx + cos(a) * rx, cz + sin(a) * rz) < -35.0
			a += 0.2
		if ok:
			return [cx, cz, rx, rz]
		rx *= 0.8
		rz *= 0.8
	return [cx, cz, 30.0, 30.0]


func _build_ai_and_swans() -> void:
	var specs := Kaart.ai_banen(lake.kaart) if lake.kaart != Kaart.PLAS else [
		[0.0, -80.0, 260.0, 160.0, 0.010],
		[100.0, 150.0, 170.0, 110.0, -0.013],
		[-60.0, -250.0, 140.0, 170.0, 0.015],
		[180.0, -20.0, 110.0, 190.0, -0.011],
	]
	var ai_sail_cols: Array[String] = ["#7d1f24", "#1b468c", "#c87a14", "#ede2cc"]
	for spec in specs:
		var el := _safe_ellipse(float(spec[0]), float(spec[1]), float(spec[2]), float(spec[3]))
		# de andere boten van de vloot: eigen beslagkleur en zeilnummer (scripts/core/vloot.gd)
		var andere := Vloot.anderen()
		var ai_opts := {"logo": true, "crew": true, "low_detail": true, "sail_col": ai_sail_cols[ai_boats.size() % ai_sail_cols.size()]}
		ai_opts.merge(Vloot.opties(int(andere[ai_boats.size() % andere.size()])), true)
		var b := boat_builder.build_lelievlet(ai_opts)
		add_child(b["group"])
		# A route of 6 marks round the safe ellipse, sailed clockwise or anticlockwise.
		var route: Array[Vector2] = []
		var dirn := signf(float(spec[4]))
		for k in range(6):
			var a := dirn * TAU * float(k) / 6.0
			route.append(Vector2(float(el[0]) + cos(a) * float(el[2]), float(el[1]) + sin(a) * float(el[3])))
		var sk := AISkipper.new()
		sk.setup(route, int(env.rnd() * 6.0) % 6, env)
		ai_boats.append({
			"b": b,
			"sk": sk,
			"vel": Vector2.ZERO,
			"st": {"boom": 0.0, "jib": 0.0, "rudder": 0.0, "sail_force": 160.0, "side": 1.0, "flap": 0.0, "fa": -1.0, "fr": 0.0, "heel": 0.0, "board": 1.0},
		})
		await Laadscherm.adem("Andere boten optuigen")


	# 7 Swans
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color.html("#f6f6f2")
	wm.roughness = 0.6
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color.html("#e0701a")
	var shore_n := lake.lake_shore.size()
	for _i in range(7):
		var sx := 0.0
		var sz := 0.0
		if shore_n > 0:
			for _tr in range(50):
				var sp := lake.lake_shore[int(floorf(env.rnd() * float(shore_n))) % shore_n]
				sx = sp.x + (env.rnd() - 0.5) * 40.0
				sz = sp.y + (env.rnd() - 0.5) * 40.0
				var sd := lake.land_sdf(sx, sz)
				if sd <= -8.0 and sd >= -30.0 and site.havens.bij(sx, sz).is_empty():
					break
		var g := Node3D.new()
		var body_mi := MeshInstance3D.new()
		var bs := SphereMesh.new()
		bs.radius = 1.0
		bs.height = 2.0
		body_mi.mesh = bs
		body_mi.material_override = wm
		body_mi.scale = Vector3(0.42, 0.2, 0.22)
		body_mi.position.y = 0.1
		g.add_child(body_mi)

		var neck := MeshInstance3D.new()
		var nc := CylinderMesh.new()
		nc.top_radius = 0.035
		nc.bottom_radius = 0.05
		nc.height = 0.45
		neck.mesh = nc
		neck.material_override = wm
		neck.rotation.z = -0.25
		neck.position = Vector3(0.3, 0.35, 0.0)
		g.add_child(neck)

		var head := MeshInstance3D.new()
		var hs := SphereMesh.new()
		hs.radius = 0.06
		hs.height = 0.12
		head.mesh = hs
		head.material_override = wm
		head.scale = Vector3(1.4, 1.0, 1.0)
		head.position = Vector3(0.38, 0.57, 0.0)
		g.add_child(head)

		var beak := MeshInstance3D.new()
		var bk := CylinderMesh.new()
		bk.top_radius = 0.0
		bk.bottom_radius = 0.025
		bk.height = 0.1
		beak.mesh = bk
		beak.material_override = bm
		beak.rotation.z = -PI * 0.5
		beak.position = Vector3(0.48, 0.56, 0.0)
		g.add_child(beak)

		g.position = Vector3(sx, 0.0, sz)
		add_child(g)
		swans.append({"node": g, "x": sx, "z": sz, "a": env.rnd() * TAU})


## Alles wat op een vaste plek in het water ligt meldt zich aan bij BootDeining.
func meld_deining(d: BootDeining) -> void:
	if site_builder == null:
		return
	for i in moored.size():
		var mb := moored[i]
		var gewoon := mb.global_transform.orthonormalized().basis
		var ouder := (mb.get_parent() as Node3D).global_transform.basis.inverse()
		d.meld_vast("vast%d" % i, mb.global_transform, 5.7, 2.0, func(hoog: float, kantel: Basis) -> void:
			mb.basis = ouder * gewoon * kantel
			mb.position.y += hoog)      # update_world zet de hoogte elk beeldje opnieuw
	for g: Array in site_builder.deiners:
		var n: Node3D = g[0]
		d.meld_vast(str(n.get_instance_id()), n.global_transform, g[1], g[2], BootDeining.op_node(n, n.transform))
	if site_builder.havens_beeld != null:
		site_builder.havens_beeld.meld_deining(d)


func meld_ai(d: BootDeining) -> void:
	for i in ai_boats.size():
		var g: Node3D = ai_boats[i]["b"]["group"]
		if g.visible:
			d.meld("ai%d" % i, g.transform, ai_boats[i].get("vel", Vector2.ZERO), 5.7, 2.0, BootDeining.op_node(g, g.transform))


const AI_STAP := 1.0 / 30.0      # s, zo vaak rekent een AI-boot; ertussen schuift hij door op zijn snelheid
const AI_DICHTBIJ := 120.0       # m, verder weg beweegt het tuig minder vaak
var _frame := 0
var _wind_fase := 0.0


func update_world(sim_t: float, dt: float) -> void:
	_frame += 1
	# Wind sway shader
	var sway_t := sim_t * (0.5 + env.wind_speed / 8.0)
	for sm in sway_mats:
		sm.set_shader_parameter("u_sway_t", sway_t)
	# bomen en struiken: richting, kracht en tempo van de echte wind (shaders/terrein/bos_wind.gdshaderinc)
	var wr := env.wind_vec().normalized()
	_wind_fase = fmod(_wind_fase + dt * (0.7 + env.wind_speed / 9.0), 6283.1853)
	RenderingServer.global_shader_parameter_set("natuur_wind", Vector4(wr.x, wr.y, clampf(env.wind_speed / 8.0, 0.12, 1.7), _wind_fase))

	var wv := env.wind_vec()

	# AI sailing vlets: really sailed (AISkipper: 4-DOF physics, a helmsman steers and trims)
	var fleet: Array = []
	for a_d in ai_boats:
		var ph: BoatPhysics4 = a_d["sk"].phys
		fleet.append({"x": ph.pos.x, "z": ph.pos.z, "yaw": ph.yaw})
	if not player_fleet.is_empty():
		fleet.append(player_fleet)
	for i in range(ai_boats.size()):
		var a_d: Dictionary = ai_boats[i]
		var sk: AISkipper = a_d["sk"]
		var grp: Node3D = a_d["b"]["group"]
		var wacht := float(a_d.get("wacht", AI_STAP * float(i) / maxf(ai_boats.size(), 1.0))) + dt
		var af: bool = a_d.get("rekent", false)      # de stap die op een andere kern liep, is nu klaar
		a_d["rekent"] = false
		if af:
			wacht = dt
		if wacht >= AI_STAP - 0.001:
			var others := fleet.duplicate()
			others.remove_at(i)
			if rekendraad != null and Rekendraad.gebruik:
				AISkipper.loop_in(env, lake)
				a_d["rekent"] = true
				rekendraad.geef(sk.step.bind(env, lake, others, wacht))
			else:
				sk.step(env, lake, others, wacht)
				wacht = 0.0
				af = true
		if af:
			a_d["vel"] = sk.velocity()   # m/s, for its boat waves
			var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
			var ver := cam != null and cam.global_position.distance_to(grp.position) > AI_DICHTBIJ
			if not ver or (_frame + i) % 8 < 2:
				var st: Dictionary = a_d["st"]
				sk.pose_state(st, env)
				boat_builder.pose_boat(a_d["b"]["parts"], st, sim_t, false)
		a_d["wacht"] = wacht
		var xf := sk.transform()
		var v2: Vector2 = a_d.get("vel", Vector2.ZERO)
		xf.origin += Vector3(v2.x, 0.0, v2.y) * wacht
		a_d["golf"] = [xf, v2]      # voor GolfSporen, dat op een andere kern kan lopen
		grp.transform = xf

	# Moored boats bobbing
	for mb in moored:
		mb.position.y = lake.water_y(env, mb.position.x, mb.position.z, env.sim_time) + 0.12

	# Swans
	for sw in swans:
		sw["a"] = float(sw["a"]) + dt * 0.05
		var a := float(sw["a"])
		var x := float(sw["x"]) + cos(a) * dt * 0.25
		var z := float(sw["z"]) + sin(a) * dt * 0.25
		if lake.land_sdf(x, z) > -4.0 or site.contains(x, z, 50.0) or not site.havens.bij(x, z).is_empty():
			sw["a"] = a + PI * 0.7
		sw["x"] = x
		sw["z"] = z
		var node: Node3D = sw["node"]
		node.position = Vector3(x, lake.water_y(env, x, z, env.sim_time), z)
		node.rotation.y = -float(sw["a"])

	# Windmills
	for m in mills:
		m["rotor"].rotation.z -= dt * 0.25 * env.wind_speed / 6.0
		m["node"].rotation.y = -env.wind_from + PI

	# Vlaggen op het terrein van Maasgroep 18
	if site_builder != null:
		site_builder.update(sim_t, wv)
