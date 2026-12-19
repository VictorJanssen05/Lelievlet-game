class_name WorldBuilder
extends Node3D
## Builds the entire Kralingse Plas world: vertex-colored terrain, swaying MultiMesh trees & reeds,
## villas/flats/Rotterdam skyline + Euromast, De Ster & De Lelie windmills, Maasgroep 18 marina
## with moored vlets & Dutch flag, Pannenkoekhuis De Nachtegaal, 4 AI sailing vlets, and 7 swans.

const MAX_TREES := 4500
const MAX_REEDS := 3000
const GROUND_SEG := 260

var env: EnvState
var lake: LakeData
var boat_builder: BoatBuilder

var sway_mats: Array[ShaderMaterial] = []
var mills: Array = []          # [{node, rotor}]
var moored: Array[Node3D] = []
var ai_boats: Array = []       # [{b, cx, cz, rx, rz, sp, th, st}]
var swans: Array = []          # [{node, x, z, a}]
var flag_pivot: Node3D = null
var flag_mesh_node: MeshInstance3D = null


func build_all(env_state: EnvState, lake_data: LakeData, builder: BoatBuilder) -> void:
	env = env_state
	lake = lake_data
	boat_builder = builder

	_build_terrain()
	_build_vegetation()
	_build_buildings()
	_build_windmills()
	_build_marina()
	_build_ai_and_swans()


func _build_terrain() -> void:
	var seg := GROUND_SEG
	var size := LakeData.SDF_SIZE
	var n := (seg + 1) * (seg + 1)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(n)
	cols.resize(n)

	for j in range(seg + 1):
		var z := (float(j) / float(seg) - 0.5) * size
		for i in range(seg + 1):
			var x := (float(i) / float(seg) - 0.5) * size
			var s := lake.land_sdf(x, z)
			var y := lake.ground_h(x, z, s)
			var k := j * (seg + 1) + i
			verts[k] = Vector3(x, y, z)

			var nv := EnvState.fbm2(x / 35.0, z / 35.0)
			var l := lake.lu_at(x, z)
			var c: Color
			if s < 0.0:
				c = Color(0.14, 0.14, 0.10)
			elif lake.is_beach(x, z, s) or (l == 5 and s < 90.0):
				c = Color(0.76, 0.60, 0.36)
			elif s < 3.5:
				c = Color(0.24, 0.22, 0.14)
			elif l == 4:
				c = Color(0.46, 0.42, 0.36)
			elif l == 6:
				c = Color(0.66, 0.24, 0.14)
			elif l == 3:
				c = Color(0.32, 0.30, 0.31).lerp(Color(0.22, 0.32, 0.14), nv * 0.5)
			elif l == 2:
				c = Color(0.24, 0.42, 0.12).lerp(Color(0.34, 0.50, 0.16), nv)
			else:
				c = Color(0.11, 0.22, 0.08).lerp(Color(0.18, 0.28, 0.10), nv)
			cols[k] = c

	var indices := PackedInt32Array()
	indices.resize(seg * seg * 6)
	var p := 0
	for j in range(seg):
		for i in range(seg):
			var a := j * (seg + 1) + i
			var b := a + seg + 1
			indices[p] = a
			indices[p + 1] = a + 1
			indices[p + 2] = b
			indices[p + 3] = a + 1
			indices[p + 4] = b + 1
			indices[p + 5] = b
			p += 6

	var norms := _compute_smooth_normals(verts, indices)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")

	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = mesh
	ground.material_override = mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)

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
	var far := MeshInstance3D.new()
	far.name = "FarGround"
	far.mesh = r_mesh
	far.material_override = far_mat
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(far)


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


func _make_tree_crown_mesh() -> ArrayMesh:
	var blobs := [
		[0.0, 0.1, 0.0, 0.75],
		[0.45, -0.15, 0.2, 0.55],
		[-0.4, -0.1, -0.25, 0.58],
		[0.1, -0.25, -0.5, 0.5],
		[-0.15, 0.45, 0.2, 0.5],
		[0.3, 0.3, -0.3, 0.45],
	]
	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	sph.radial_segments = 10
	sph.rings = 6
	var base_arr := sph.get_mesh_arrays()
	var b_verts: PackedVector3Array = base_arr[Mesh.ARRAY_VERTEX]
	var b_idx: PackedInt32Array = base_arr[Mesh.ARRAY_INDEX]

	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()

	for b in blobs:
		var bx := float(b[0])
		var by := float(b[1])
		var bz := float(b[2])
		var br := float(b[3])
		var v_off := pos.size()
		for v in b_verts:
			var k := br * (0.9 + 0.2 * EnvState.vnoise(v.x * 3.0 + bx * 7.0, v.y * 3.0 + v.z * 2.0))
			var wp := Vector3(bx + v.x * k, by + v.y * k, bz + v.z * k)
			pos.append(wp)
			nor.append(Vector3(v.x, v.y + 0.25, v.z).normalized())
			var ao := 0.5 + 0.5 * clampf((wp.y + 0.9) / 1.6, 0.0, 1.0)
			col.append(Color(ao, ao, ao))
		for ii in b_idx:
			idx.append(v_off + ii)

	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _make_sway_mat(amount: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sway.gdshader")
	m.set_shader_parameter("u_amount", amount)
	m.set_shader_parameter("u_sway_t", 0.0)
	sway_mats.append(m)
	return m


func _build_vegetation() -> void:
	var crown_mesh := _make_tree_crown_mesh()
	var crown_mat := _make_sway_mat(0.012)
	crown_mesh.surface_set_material(0, crown_mat)

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.55
	trunk_mesh.bottom_radius = 1.0
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 6
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.28, 0.22, 0.17)
	trunk_mat.roughness = 0.95
	trunk_mesh.material = trunk_mat

	var tree_transforms: Array[Transform3D] = []
	var tree_colors: Array[Color] = []
	var trunk_transforms: Array[Transform3D] = []

	var tries := 0
	while tree_transforms.size() < MAX_TREES and tries < MAX_TREES * 40:
		tries += 1
		var x := (env.rnd() * 2.0 - 1.0) * 1150.0
		var z := (env.rnd() * 2.0 - 1.0) * 1150.0
		var s := lake.land_sdf(x, z)
		if s < 6.0 or (s > 15.0 and s < 23.0):
			continue
		if lake.is_beach(x, z, s + 8.0) or (lake.is_city(x, z, s) and env.rnd() > 0.12):
			continue
		var prob := 0.0
		if s < 15.0:
			prob = 0.35
		elif s < 40.0:
			prob = 0.85
		elif lake.is_villa(x, z, s):
			prob = 0.5
		else:
			prob = lake.forest_dens(x, z)
		if env.rnd() > prob:
			continue
		var y := lake.ground_h(x, z, s)
		var r := 4.0
		var h := 12.0
		var col := Color(0.22, 0.34, 0.12)
		var sc := Vector3.ONE
		var t_type := env.rnd()
		if s < 15.0 and t_type < 0.7:
			r = 4.0 + env.rnd() * 2.0
			h = 7.0 + env.rnd() * 3.0
			col = Color(0.34, 0.44, 0.14) if env.rnd() > 0.28 else Color(0.72, 0.52, 0.12)
			sc = Vector3(r, r * 0.7, r)
		elif t_type < 0.15:
			r = 1.8 + env.rnd() * 0.6
			h = 20.0 + env.rnd() * 8.0
			col = Color(0.09, 0.22, 0.09)
			sc = Vector3(r, h * 0.33, r)
		else:
			r = 3.4 + env.rnd() * 3.0
			h = 11.0 + env.rnd() * 9.0
			var hue_pick := env.rnd()
			if hue_pick < 0.12:
				# Vivid golden birch / poplar
				col = Color(0.78 + env.rnd() * 0.14, 0.52 + env.rnd() * 0.14, 0.08)
			elif hue_pick < 0.22:
				# Rich burnt copper / beech
				col = Color(0.68 + env.rnd() * 0.12, 0.26 + env.rnd() * 0.10, 0.08)
			elif hue_pick < 0.29:
				# Deep autumn crimson maple
				col = Color(0.56 + env.rnd() * 0.14, 0.11 + env.rnd() * 0.06, 0.09)
			else:
				# Rich deep emerald & pine forest greens
				col = Color(0.10 + env.rnd() * 0.10, 0.24 + env.rnd() * 0.14, 0.07 + env.rnd() * 0.05)
			sc = Vector3(r, r * (0.8 + env.rnd() * 0.4), r)

		var rot := Basis(Vector3.UP, env.rnd() * TAU)
		var cy := y + h - sc.y * 0.7
		tree_transforms.append(Transform3D(rot.scaled(sc), Vector3(x, cy, z)))
		tree_colors.append(col)
		var trunk_h := maxf(1.0, cy - y)
		var tr := 0.22 + r * 0.04
		trunk_transforms.append(Transform3D(rot.scaled(Vector3(tr, trunk_h, tr)), Vector3(x, y - 0.2 + trunk_h * 0.5, z)))

	var crown_mm := MultiMesh.new()
	crown_mm.transform_format = MultiMesh.TRANSFORM_3D
	crown_mm.use_colors = true
	crown_mm.mesh = crown_mesh
	crown_mm.instance_count = tree_transforms.size()
	var trunk_mm := MultiMesh.new()
	trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	trunk_mm.mesh = trunk_mesh
	trunk_mm.instance_count = trunk_transforms.size()
	for i in range(tree_transforms.size()):
		crown_mm.set_instance_transform(i, tree_transforms[i])
		crown_mm.set_instance_color(i, tree_colors[i])
		trunk_mm.set_instance_transform(i, trunk_transforms[i])

	var crowns_n := MultiMeshInstance3D.new()
	crowns_n.name = "TreeCrowns"
	crowns_n.multimesh = crown_mm
	crowns_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crowns_n)

	var trunks_n := MultiMeshInstance3D.new()
	trunks_n.name = "TreeTrunks"
	trunks_n.multimesh = trunk_mm
	trunks_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trunks_n)

	# ---- Shoreline Reeds (Riet) ----
	var r_verts := PackedVector3Array()
	var r_cols := PackedColorArray()
	var r_norms := PackedVector3Array()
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
		r_verts.append(Vector3(bx - ca, 0.0, bz - sa))
		r_verts.append(Vector3(bx + ca, 0.0, bz + sa))
		r_verts.append(Vector3(bx + lean, h, bz + lean * 0.5))
		r_cols.append(Color(0.28, 0.40, 0.16))
		r_cols.append(Color(0.28, 0.40, 0.16))
		r_cols.append(Color(0.75, 0.68, 0.42))
		r_norms.append(Vector3.UP)
		r_norms.append(Vector3.UP)
		r_norms.append(Vector3.UP)
	var reed_arr := []
	reed_arr.resize(Mesh.ARRAY_MAX)
	reed_arr[Mesh.ARRAY_VERTEX] = r_verts
	reed_arr[Mesh.ARRAY_NORMAL] = r_norms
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
			if Vector2(x - sx0, z - sz0).length() < 70.0:
				continue
			var k := 0.8 + env.rnd() * 0.5
			reed_xforms.append(Transform3D(Basis(Vector3.UP, env.rnd() * TAU).scaled(Vector3(k, k, k)), Vector3(x, lake.ground_h(x, z, s) - 0.1, z)))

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
	var s := 128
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
			var x0 := int(c * cw + cw * 0.2)
			var y0 := int(f * fh + fh * 0.22)
			var x1 := int(c * cw + cw * 0.8)
			var y1 := int(f * fh + fh * 0.78)
			for y in range(maxi(0, y0 - 2), mini(s, y1 + 2)):
				for x in range(maxi(0, x0 - 2), mini(s, x1 + 2)):
					if x >= x0 and x < x1 and y >= y0 and y < y1:
						img.set_pixel(x, y, lc if is_lit else win_c)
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
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var roof_mesh := _make_gable_prism_mesh()

	var villa_pair := _make_facade_pair(2, 3, "#ffffff", "#18222e", 0.58, 1001)
	var villa_mat := StandardMaterial3D.new()
	villa_mat.albedo_texture = villa_pair["albedo"]
	villa_mat.vertex_color_use_as_albedo = true
	villa_mat.roughness = 0.82
	villa_mat.emission_enabled = true
	villa_mat.emission_texture = villa_pair["emission"]
	villa_mat.emission_energy_multiplier = 0.75

	var flat_pair := _make_facade_pair(5, 6, "#ffffff", "#1a2430", 0.42, 2002)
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

	var tower_pair := _make_facade_pair(14, 8, "#8c96a4", "#24303e", 0.36, 3003)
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
			if lake.lu_at(jx, jz) == 3 and s >= 25.0 and env.rnd() >= 0.18 and Vector2(jx - sx, jz - sz).length() >= 60.0:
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
		mm.set_instance_color(i, b["wall"])
		if rmm != null:
			rmm.set_instance_transform(i, Transform3D(rot.scaled(Vector3(bw * 1.06, bd * 0.55, bd * 1.1)), Vector3(bx, by + bh, bz)))
			rmm.set_instance_color(i, b["roof"])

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
		var p := lake.place_on_land(float(mp[0]), float(mp[1]), 26.0)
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
	var wood_d := StandardMaterial3D.new()
	wood_d.albedo_color = Color(0.45, 0.36, 0.26)
	wood_d.roughness = 0.9

	var st := lake.start_point
	var sx := float(st["sx"])
	var sz := float(st["sz"])
	var gx := float(st["gx"])
	var gz := float(st["gz"])
	var ang := atan2(-gz, -gx)
	var ux := -gx
	var uz := -gz
	var vx := -uz
	var vz := ux

	var deck_m := BoxMesh.new()
	deck_m.size = Vector3(1.0, 0.15, 1.0)
	var post_m := CylinderMesh.new()
	post_m.top_radius = 0.1
	post_m.bottom_radius = 0.1
	post_m.height = 3.2

	var piers := Node3D.new()
	piers.name = "MaasgroepMarina"
	add_child(piers)

	var n_pier := 5
	var sp_d := 16.0
	var length := 34.0
	var pier_ang := atan2(uz, ux)
	for k in range(n_pier):
		var off := (float(k) - float(n_pier - 1) * 0.5) * sp_d
		var bx := sx + vx * off
		var bz := sz + vz * off
		var cx := bx + ux * (length * 0.5 - 4.0)
		var cz := bz + uz * (length * 0.5 - 4.0)

		var deck := MeshInstance3D.new()
		deck.mesh = deck_m
		deck.material_override = wood_d
		deck.scale = Vector3(length, 1.0, 1.8)
		deck.position = Vector3(cx, 0.62, cz)
		deck.rotation.y = -pier_ang
		piers.add_child(deck)

		var pk := -length * 0.5
		while pk <= length * 0.5:
			var post := MeshInstance3D.new()
			post.mesh = post_m
			post.material_override = wood_d
			post.position = Vector3(cx + cos(pier_ang) * pk, -0.4, cz + sin(pier_ang) * pk)
			piers.add_child(post)
			pk += 4.0

		for f in range(4):
			for sd: float in [-1.0, 1.0]:
				if moored.size() >= 20 or env.rnd() < 0.25:
					continue
				var b := boat_builder.build_lelievlet({"logo": false, "crew": false, "low_detail": true, "sails": false})
				var along: float = 4.0 + float(f) * 7.5
				var px: float = bx + ux * along + vx * sd * 2.6
				var pz: float = bz + uz * along + vz * sd * 2.6
				var bg: Node3D = b["group"]
				bg.position = Vector3(px, 0.1, pz)
				bg.rotation.y = -pier_ang
				add_child(bg)
				moored.append(bg)

	# Maasgroep 18 Clubhouse (warm golden lit windows!)
	var club_x := sx + gx * 24.0
	var club_z := sz + gz * 24.0
	var club_y := lake.ground_h(club_x, club_z, lake.land_sdf(club_x, club_z)) - 0.2
	var club_pair := _make_facade_pair(1, 6, "#ffffff", "#1c2630", 0.75, 4004)
	var club_mat := StandardMaterial3D.new()
	club_mat.albedo_texture = club_pair["albedo"]
	club_mat.albedo_color = Color(0.46, 0.30, 0.19)
	club_mat.emission_enabled = true
	club_mat.emission_texture = club_pair["emission"]
	club_mat.emission_energy_multiplier = 1.15
	var club := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(20.0, 4.5, 9.0)
	club.mesh = cb
	club.material_override = club_mat
	club.position = Vector3(club_x, club_y + 2.25, club_z)
	club.rotation.y = -ang + PI * 0.5
	add_child(club)

	var roof_m := StandardMaterial3D.new()
	roof_m.albedo_color = Color(0.18, 0.22, 0.20)
	var c_roof := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(21.5, 0.4, 10.5)
	c_roof.mesh = rb
	c_roof.material_override = roof_m
	c_roof.position = Vector3(club_x, club_y + 4.7, club_z)
	c_roof.rotation.y = club.rotation.y
	add_child(c_roof)

	# Flagpole + Dutch flag
	flag_pivot = Node3D.new()
	flag_pivot.position = Vector3(club_x - gx * 12.0, club_y, club_z - gz * 12.0)
	add_child(flag_pivot)
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.06
	pm.bottom_radius = 0.08
	pm.height = 9.0
	pole.mesh = pm
	pole.position.y = 4.5
	flag_pivot.add_child(pole)

	var f_img := Image.create_empty(6, 3, false, Image.FORMAT_RGBA8)
	var f_cols := [Color.html("#ae1c28"), Color.html("#ffffff"), Color.html("#21468b")]
	for fy in range(3):
		for fx in range(6):
			f_img.set_pixel(fx, fy, f_cols[fy])
	var f_mat := StandardMaterial3D.new()
	f_mat.albedo_texture = ImageTexture.create_from_image(f_img)
	f_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	f_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	flag_mesh_node = MeshInstance3D.new()
	var f_quad := QuadMesh.new()
	f_quad.size = Vector2(1.8, 1.2)
	flag_mesh_node.mesh = f_quad
	flag_mesh_node.material_override = f_mat
	flag_mesh_node.position = Vector3(0.9, 8.3, 0.0)
	flag_pivot.add_child(flag_mesh_node)

	# Pannenkoekhuis De Nachtegaal (east shore — warm cozy lit windows!)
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
	var specs := [
		[0.0, -80.0, 260.0, 160.0, 0.010],
		[100.0, 150.0, 170.0, 110.0, -0.013],
		[-60.0, -250.0, 140.0, 170.0, 0.015],
		[180.0, -20.0, 110.0, 190.0, -0.011],
	]
	var ai_sail_cols: Array[String] = ["#882118", "#1b468c", "#c87a14", "#ede2cc"]
	for spec in specs:
		var el := _safe_ellipse(float(spec[0]), float(spec[1]), float(spec[2]), float(spec[3]))
		var b := boat_builder.build_lelievlet({"logo": false, "crew": true, "low_detail": true, "sail_col": ai_sail_cols[ai_boats.size() % ai_sail_cols.size()]})
		add_child(b["group"])
		ai_boats.append({
			"b": b,
			"cx": float(el[0]),
			"cz": float(el[1]),
			"rx": float(el[2]),
			"rz": float(el[3]),
			"sp": float(spec[4]),
			"th": env.rnd() * TAU,
			"st": {"boom": 0.0, "jib": 0.0, "rudder": 0.0, "sail_force": 160.0, "side": 1.0, "flap": 0.0, "fa": -1.0, "fr": 0.0, "heel": 0.0, "board": 1.0},
		})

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
				if sd <= -8.0 and sd >= -30.0:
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


func update_world(sim_t: float, dt: float) -> void:
	# Wind sway shader
	var sway_t := sim_t * (0.5 + env.wind_speed / 8.0)
	for sm in sway_mats:
		sm.set_shader_parameter("u_sway_t", sway_t)

	var wv := env.wind_vec()

	# AI sailing vlets
	for a_d in ai_boats:
		a_d["th"] = float(a_d["th"]) + float(a_d["sp"]) * dt * 60.0 * 0.03
		var th := float(a_d["th"])
		var x := float(a_d["cx"]) + cos(th) * float(a_d["rx"])
		var z := float(a_d["cz"]) + sin(th) * float(a_d["rz"])
		var dx := -sin(th) * float(a_d["rx"]) * signf(float(a_d["sp"]))
		var dz := cos(th) * float(a_d["rz"]) * signf(float(a_d["sp"]))
		var hd := atan2(dx, -dz)
		var y := env.water_height(x, z, env.sim_time)
		var fa := wv.x * sin(hd) + wv.y * -cos(hd)
		var fr := wv.x * cos(hd) + wv.y * sin(hd)
		var phi_w := atan2(fr, -fa)
		var sd := 1.0 if phi_w >= 0.0 else -1.0
		var twa := PI - absf(phi_w)
		var st: Dictionary = a_d["st"]
		st["boom"] = lerpf(float(st["boom"]), sd * clampf(absf(phi_w) - 0.35, 0.12, 1.4), 0.03)
		st["jib"] = float(st["boom"]) * 0.8
		st["fa"] = fa
		st["fr"] = fr
		st["side"] = sd
		st["jside"] = sd
		st["heel"] = -sd * (0.05 + 0.12 * sin(minf(twa, PI * 0.5))) * env.wind_speed / 6.0
		boat_builder.pose_boat(a_d["b"]["parts"], st, sim_t, false)
		var grp: Node3D = a_d["b"]["group"]
		grp.position = Vector3(x, y + 0.1, z)
		var b_rot := Basis(Vector3.UP, PI * 0.5 - hd) * Basis(Vector3.RIGHT, float(st["heel"])) * Basis(Vector3.BACK, sin(sim_t * 1.3 + th) * 0.03)
		grp.basis = b_rot

	# Moored boats bobbing
	for mb in moored:
		mb.position.y = env.water_height(mb.position.x, mb.position.z, env.sim_time) + 0.12

	# Swans
	for sw in swans:
		sw["a"] = float(sw["a"]) + dt * 0.05
		var a := float(sw["a"])
		var x := float(sw["x"]) + cos(a) * dt * 0.25
		var z := float(sw["z"]) + sin(a) * dt * 0.25
		if lake.land_sdf(x, z) > -4.0:
			sw["a"] = a + PI * 0.7
		sw["x"] = x
		sw["z"] = z
		var node: Node3D = sw["node"]
		node.position = Vector3(x, env.water_height(x, z, env.sim_time), z)
		node.rotation.y = -float(sw["a"])

	# Windmills
	for m in mills:
		m["rotor"].rotation.z -= dt * 0.25 * env.wind_speed / 6.0
		m["node"].rotation.y = -env.wind_from + PI

	# Clubhouse flag
	if flag_pivot != null:
		flag_pivot.rotation.y = -atan2(wv.y, wv.x)
		if flag_mesh_node != null:
			flag_mesh_node.rotation.y = sin(sim_t * 6.0) * 0.14
