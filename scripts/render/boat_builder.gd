class_name BoatBuilder
extends RefCounted
## Builds the 3D Scouting Lelievlet (nr. 95) from ModelData + dynamic woven mainsail/jib,
## windvane, rigging, raked rudder, pivoting centreboard, and hiking crew.

const SAIL_NU := 14
const SAIL_NV := 12

var model: ModelData
var _hull_mat: ShaderMaterial = null
var _part_mats: Dictionary = {}
var _bump_tex: ImageTexture = null
var _sail_tex_cache: Dictionary = {}
var _hull_shader: Shader = null
var _sail_shader: Shader = null
var _sun_dir: Vector3 = Vector3(-0.47, 0.45, 0.76)


func _init(model_data: ModelData, sun_dir: Vector3) -> void:
	model = model_data
	_sun_dir = sun_dir.normalized()
	_hull_shader = load("res://shaders/hull.gdshader")
	_sail_shader = load("res://shaders/sail.gdshader")
	_bump_tex = _make_bump_texture()


func _get_hull_material() -> ShaderMaterial:
	if _hull_mat != null:
		return _hull_mat
	var mat := ShaderMaterial.new()
	mat.shader = _hull_shader
	var sheer: PackedFloat32Array = PackedFloat32Array()
	var rail: PackedFloat32Array = PackedFloat32Array()
	sheer.resize(64)
	rail.resize(64)
	var st: Array = model.meta.get("stations", [])
	for i in range(64):
		var q: Array = st[mini(i, st.size() - 1)] if st.size() > 0 else [0.0, 0.8, 0.5, -0.2, -0.2, 0.25]
		sheer[i] = float(q[2])
		rail[i] = float(q[5]) if q.size() > 5 else float(q[2]) - 0.25
	mat.set_shader_parameter("u_sheer", sheer)
	mat.set_shader_parameter("u_rail", rail)
	var sx0 := float(st[0][0]) if st.size() > 1 else -2.85
	var sdx := (float(st[1][0]) - sx0) if st.size() > 1 else 0.1
	mat.set_shader_parameter("u_sx", Vector2(sx0, sdx))
	mat.set_shader_parameter("u_red", ModelData.COL_HULL)
	mat.set_shader_parameter("u_yel", ModelData.COL_STRIPE)
	mat.set_shader_parameter("u_bei", ModelData.COL_RAIL)
	mat.set_shader_parameter("u_roughness", 0.5)
	_hull_mat = mat
	return mat


func _get_part_material(rough: float) -> StandardMaterial3D:
	var key := "%.2f" % rough
	if _part_mats.has(key):
		return _part_mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_part_mats[key] = m
	return m


func _make_mesh_node(part_name: String, rough: float = 0.42, pivot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := model.get_part_mesh(part_name, pivot)
	if mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	if part_name.begins_with("hull"):
		mi.material_override = _get_hull_material()
	else:
		mi.material_override = _get_part_material(rough)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


func _make_bump_texture() -> ImageTexture:
	var s := 256
	var img := Image.create_empty(s, s, false, Image.FORMAT_L8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for y in range(s):
		var seam := (y >= 18 and (y - 18) % 23 < 2)
		var row_noise := rng.randf_range(-0.08, 0.08)
		for x in range(s):
			var v := 0.5 + row_noise
			if y % 2 == 0:
				v -= 0.06
			if x % 2 == 0:
				v += 0.05
			if seam:
				v = 0.78
			img.set_pixel(x, y, Color(clampf(v, 0.0, 1.0), 0.0, 0.0, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _draw_thick_line(img: Image, p0: Vector2, p1: Vector2, col: Color, radius: float) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var d := p0.distance_to(p1)
	var steps := maxi(1, int(ceilf(d * 1.5)))
	var r_i := int(ceilf(radius))
	var r2 := radius * radius
	for s_i in range(steps + 1):
		var p := p0.lerp(p1, float(s_i) / float(steps))
		var cx := int(roundf(p.x))
		var cy := int(roundf(p.y))
		for dy in range(-r_i, r_i + 1):
			var py := cy + dy
			if py < 0 or py >= h:
				continue
			for dx in range(-r_i, r_i + 1):
				var px := cx + dx
				if px < 0 or px >= w:
					continue
				if float(dx * dx + dy * dy) <= r2:
					var cur := img.get_pixel(px, py)
					img.set_pixel(px, py, cur.lerp(col, col.a))


static func _draw_filled_poly(img: Image, pts: PackedVector2Array, col: Color) -> void:
	var n := pts.size()
	if n < 3:
		return
	var w := img.get_width()
	var h := img.get_height()
	var y_min := h
	var y_max := 0
	for p in pts:
		y_min = mini(y_min, int(floorf(p.y)))
		y_max = maxi(y_max, int(ceilf(p.y)))
	y_min = clampi(y_min, 0, h - 1)
	y_max = clampi(y_max, 0, h - 1)
	for y in range(y_min, y_max + 1):
		var yf := float(y) + 0.5
		var xs: Array[float] = []
		for i in range(n):
			var a := pts[i]
			var b := pts[(i + 1) % n]
			if (a.y <= yf and b.y > yf) or (b.y <= yf and a.y > yf):
				xs.append(a.x + (yf - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		var k := 0
		while k + 1 < xs.size():
			var x0 := clampi(int(ceilf(xs[k])), 0, w - 1)
			var x1 := clampi(int(floorf(xs[k + 1])), 0, w - 1)
			for x in range(x0, x1 + 1):
				var cur := img.get_pixel(x, y)
				img.set_pixel(x, y, cur.lerp(col, col.a))
			k += 2


static func _draw_fleur_de_lis(img: Image, cx: float, cy: float, sc: float, col: Color) -> void:
	# Clean scouting heraldic fleur-de-lis silhouette
	var center_petal := PackedVector2Array()
	for i in range(21):
		var t := float(i) / 20.0
		var y := lerpf(-6.0, 62.0, t)
		var half_w := sin(t * PI) * 16.0 * (1.0 - 0.35 * t) + 5.0 * (1.0 - t)
		center_petal.append(Vector2(cx + half_w * sc, cy - y * sc))
	for i in range(20, -1, -1):
		var t := float(i) / 20.0
		var y := lerpf(-6.0, 62.0, t)
		var half_w := sin(t * PI) * 16.0 * (1.0 - 0.35 * t) + 5.0 * (1.0 - t)
		center_petal.append(Vector2(cx - half_w * sc, cy - y * sc))
	_draw_filled_poly(img, center_petal, col)

	# Side petals & lower tails
	for s in [-1.0, 1.0]:
		var side_p := PackedVector2Array([
			Vector2(cx + 7.0 * s * sc, cy - 2.0 * sc),
			Vector2(cx + 22.0 * s * sc, cy - 16.0 * sc),
			Vector2(cx + 40.0 * s * sc, cy - 16.0 * sc),
			Vector2(cx + 44.0 * s * sc, cy - 2.0 * sc),
			Vector2(cx + 38.0 * s * sc, cy + 10.0 * sc),
			Vector2(cx + 27.0 * s * sc, cy + 6.0 * sc),
			Vector2(cx + 33.0 * s * sc, cy - 5.0 * sc),
			Vector2(cx + 24.0 * s * sc, cy - 8.0 * sc),
			Vector2(cx + 8.0 * s * sc, cy + 5.0 * sc),
		])
		_draw_filled_poly(img, side_p, col)
		var tail := PackedVector2Array([
			Vector2(cx + 4.0 * s * sc, cy + 14.0 * sc),
			Vector2(cx + 15.0 * s * sc, cy + 28.0 * sc),
			Vector2(cx + 16.0 * s * sc, cy + 44.0 * sc),
			Vector2(cx + 7.0 * s * sc, cy + 34.0 * sc),
			Vector2(cx + 2.0 * s * sc, cy + 24.0 * sc),
		])
		_draw_filled_poly(img, tail, col)

	# Tie bar
	var bar := PackedVector2Array([
		Vector2(cx - 22.0 * sc, cy + 6.0 * sc),
		Vector2(cx + 22.0 * sc, cy + 6.0 * sc),
		Vector2(cx + 22.0 * sc, cy + 14.0 * sc),
		Vector2(cx - 22.0 * sc, cy + 14.0 * sc),
	])
	_draw_filled_poly(img, bar, col)


static func _draw_sail_number_95(img: Image, cx: float, cy: float, h_px: float, mirror_x: bool, col: Color) -> void:
	# Draw crisp bold "95" using thick strokes so it reads cleanly on both faces
	var w_d := h_px * 0.55
	var gap := h_px * 0.18
	var stroke := h_px * 0.15
	var sgn := -1.0 if mirror_x else 1.0
	var pt := func(dx: float, dy: float) -> Vector2:
		return Vector2(cx + dx * sgn, cy + dy)

	# Digit "9" centered left
	var x9 := -(w_d * 0.5 + gap * 0.5)
	var top := -h_px * 0.5
	var mid := 0.0
	var bot := h_px * 0.5
	var segs9 := [
		[Vector2(x9 - w_d * 0.45, top), Vector2(x9 + w_d * 0.45, top)],
		[Vector2(x9 - w_d * 0.45, top), Vector2(x9 - w_d * 0.45, mid)],
		[Vector2(x9 + w_d * 0.45, top), Vector2(x9 + w_d * 0.45, bot)],
		[Vector2(x9 - w_d * 0.45, mid), Vector2(x9 + w_d * 0.45, mid)],
		[Vector2(x9 - w_d * 0.45, bot), Vector2(x9 + w_d * 0.45, bot)],
	]
	for seg in segs9:
		_draw_thick_line(img, pt.call(seg[0].x, seg[0].y), pt.call(seg[1].x, seg[1].y), col, stroke * 0.5)

	# Digit "5" centered right
	var x5 := +(w_d * 0.5 + gap * 0.5)
	var segs5 := [
		[Vector2(x5 - w_d * 0.45, top), Vector2(x5 + w_d * 0.45, top)],
		[Vector2(x5 - w_d * 0.45, top), Vector2(x5 - w_d * 0.45, mid)],
		[Vector2(x5 - w_d * 0.45, mid), Vector2(x5 + w_d * 0.45, mid)],
		[Vector2(x5 + w_d * 0.45, mid), Vector2(x5 + w_d * 0.45, bot)],
		[Vector2(x5 - w_d * 0.45, bot), Vector2(x5 + w_d * 0.45, bot)],
	]
	for seg in segs5:
		_draw_thick_line(img, pt.call(seg[0].x, seg[0].y), pt.call(seg[1].x, seg[1].y), col, stroke * 0.5)


func _get_sail_texture(opt: Dictionary) -> ImageTexture:
	var key := JSON.stringify(opt)
	if _sail_tex_cache.has(key):
		return _sail_tex_cache[key]
	var s := 512
	var base_col := Color.html(str(opt.get("col", "#7a2826")))
	var img := Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	img.fill(base_col)

	var rng := RandomNumberGenerator.new()
	rng.seed = 9595
	# Woven texture + horizontal cross-cut seams
	for y in range(s):
		var seam := (y >= 35 and (y - 35) % 46 < 3)
		var seam_hi := (y >= 35 and (y - 35) % 46 == 3)
		for x in range(s):
			var c := base_col
			if y % 2 == 0:
				c = c.darkened(0.03)
			if x % 2 == 0:
				c = c.lightened(0.02)
			if seam:
				c = c.lerp(Color(0.12, 0.02, 0.015), 0.30)
			elif seam_hi:
				c = c.lerp(Color(1.0, 0.86, 0.78), 0.10)
			img.set_pixel(x, y, c)

	var mirror: bool = bool(opt.get("mirror", false))
	var poly_uv: Array = opt.get("poly", [[0.0, 0.0], [1.0, 0.0], [1.0, 1.0], [0.0, 1.0]])
	var pts := PackedVector2Array()
	for p in poly_uv:
		var u := (1.0 - float(p[0])) if mirror else float(p[0])
		var v := 1.0 - float(p[1])
		pts.append(Vector2(u * float(s), v * float(s)))

	# Corner reinforcement patches
	for i in range(pts.size()):
		var c_pt := pts[i]
		var a_pt := pts[(i + pts.size() - 1) % pts.size()]
		var b_pt := pts[(i + 1) % pts.size()]
		for layer in [[0.16, 0.20], [0.10, 0.18], [0.05, 0.16]]:
			var f := float(layer[0])
			var al := float(layer[1])
			var tri := PackedVector2Array([c_pt, c_pt.lerp(a_pt, f), c_pt.lerp(b_pt, f)])
			_draw_filled_poly(img, tri, Color(0.16, 0.03, 0.02, al))

	# Bolt rope outline
	for i in range(pts.size()):
		_draw_thick_line(img, pts[i], pts[(i + 1) % pts.size()], Color(0.12, 0.02, 0.015, 0.5), 4.0)

	# Reef points
	if bool(opt.get("reef", false)) and pts.size() >= 2:
		var t0 := pts[0]
		var t1 := pts[1]
		var k := 0.08
		while k < 0.92:
			var rx := lerpf(t0.x, t1.x, k)
			var ry := lerpf(t0.y, t1.y, k) - 0.12 * float(s)
			_draw_thick_line(img, Vector2(rx, ry - 6.0), Vector2(rx, ry + 6.0), Color(0.94, 0.90, 0.86, 0.75), 1.2)
			k += 0.07

	# Scouting fleur-de-lis + sail number 95
	if bool(opt.get("logo", false)):
		var lx := ((1.0 - float(opt["lx"])) if mirror else float(opt["lx"])) * float(s)
		var ly := (1.0 - float(opt["ly"])) * float(s)
		var nx := ((1.0 - float(opt["nx"])) if mirror else float(opt["nx"])) * float(s)
		var ny := (1.0 - float(opt["ny"])) * float(s)
		var off_white := Color.html("#f6f2ea")
		_draw_fleur_de_lis(img, lx, ly, 0.88, off_white)
		_draw_sail_number_95(img, nx, ny, 56.0, mirror, off_white)

	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_sail_tex_cache[key] = tex
	return tex


static func _sail_uv_frame(corners: Array) -> Dictionary:
	var x0 := INF
	var x1 := -INF
	var y0 := INF
	var y1 := -INF
	for p in corners:
		x0 = minf(x0, float(p[0]))
		x1 = maxf(x1, float(p[0]))
		y0 = minf(y0, float(p[1]))
		y1 = maxf(y1, float(p[1]))
	return {"x0": x0, "y0": y0, "s": maxf(x1 - x0, y1 - y0) * 1.02}


static func _to_uv(frame: Dictionary, p: Array) -> Array:
	return [(float(p[0]) - float(frame["x0"])) / float(frame["s"]), (float(p[1]) - float(frame["y0"])) / float(frame["s"])]


func _make_sail_mat(tex: ImageTexture, front_side: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _sail_shader
	m.set_shader_parameter("u_albedo", tex)
	m.set_shader_parameter("u_bump", _bump_tex)
	m.set_shader_parameter("u_sun_world", _sun_dir)
	m.set_shader_parameter("u_roughness", 0.82)
	m.set_shader_parameter("u_translucency", 0.45)
	return m


func _create_sail_node(corners: Array, tex_front: ImageTexture, tex_back: ImageTexture, is_triangle: bool) -> Dictionary:
	var n_verts := (SAIL_NU + 1) * (SAIL_NV + 1)
	var uvs := PackedVector2Array()
	uvs.resize(n_verts)
	var uvs_back := PackedVector2Array()
	uvs_back.resize(n_verts)

	var frame := _sail_uv_frame(corners) if (corners.size() == 4 and not is_triangle) else {}
	for j in range(SAIL_NV + 1):
		for i in range(SAIL_NU + 1):
			var u := float(i) / float(SAIL_NU)
			var v := float(j) / float(SAIL_NV)
			var k := j * (SAIL_NU + 1) + i
			var uv_x := u
			var uv_y := 1.0 - v
			if corners.size() == 4 and not is_triangle:
				var x := lerpf(lerpf(float(corners[0][0]), float(corners[1][0]), u), lerpf(float(corners[3][0]), float(corners[2][0]), u), v)
				var y := lerpf(lerpf(float(corners[0][1]), float(corners[1][1]), u), lerpf(float(corners[3][1]), float(corners[2][1]), u), v)
				uv_x = (x - float(frame["x0"])) / float(frame["s"])
				uv_y = 1.0 - (y - float(frame["y0"])) / float(frame["s"])
			uvs[k] = Vector2(uv_x, uv_y)
			uvs_back[k] = Vector2(1.0 - uv_x, uv_y)

	var idx_front := PackedInt32Array()
	var idx_back := PackedInt32Array()
	for j in range(SAIL_NV):
		for i in range(SAIL_NU):
			var a := j * (SAIL_NU + 1) + i
			var b := a + SAIL_NU + 1
			# Front (CW in Godot = port face)
			idx_front.append_array([a, b, a + 1, a + 1, b, b + 1])
			# Back (opposite winding = starboard face)
			idx_back.append_array([a, a + 1, b, a + 1, b + 1, b])

	var root := Node3D.new()
	var front_mi := MeshInstance3D.new()
	var back_mi := MeshInstance3D.new()
	front_mi.mesh = ArrayMesh.new()
	back_mi.mesh = ArrayMesh.new()
	front_mi.material_override = _make_sail_mat(tex_front, true)
	back_mi.material_override = _make_sail_mat(tex_back, false)
	front_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	back_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(front_mi)
	root.add_child(back_mi)

	return {
		"node": root,
		"front": front_mi,
		"back": back_mi,
		"uvs_front": uvs,
		"uvs_back": uvs_back,
		"idx_front": idx_front,
		"idx_back": idx_back,
		"corners": corners,
		"triangle": is_triangle,
	}


static func _update_sail_buffers(sail_data: Dictionary, verts: PackedVector3Array) -> void:
	var n := verts.size()
	var norms_f := PackedVector3Array()
	var norms_b := PackedVector3Array()
	norms_f.resize(n)
	norms_b.resize(n)
	for i in range(n):
		norms_f[i] = Vector3.ZERO
	var idx_f: PackedInt32Array = sail_data["idx_front"]
	var t_cnt := idx_f.size() / 3
	for t in range(t_cnt):
		var i0 := idx_f[t * 3]
		var i1 := idx_f[t * 3 + 1]
		var i2 := idx_f[t * 3 + 2]
		var fn := (verts[i2] - verts[i0]).cross(verts[i1] - verts[i0])
		norms_f[i0] += fn
		norms_f[i1] += fn
		norms_f[i2] += fn
	for i in range(n):
		var nv := norms_f[i]
		var nn := nv.normalized() if nv.length_squared() > 1e-10 else Vector3(0.0, 0.0, 1.0)
		norms_f[i] = nn
		norms_b[i] = -nn

	var front_mesh: ArrayMesh = sail_data["front"].mesh
	front_mesh.clear_surfaces()
	var af := []
	af.resize(Mesh.ARRAY_MAX)
	af[Mesh.ARRAY_VERTEX] = verts
	af[Mesh.ARRAY_NORMAL] = norms_f
	af[Mesh.ARRAY_TEX_UV] = sail_data["uvs_front"]
	af[Mesh.ARRAY_INDEX] = idx_f
	front_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, af)

	var back_mesh: ArrayMesh = sail_data["back"].mesh
	back_mesh.clear_surfaces()
	var ab := []
	ab.resize(Mesh.ARRAY_MAX)
	ab[Mesh.ARRAY_VERTEX] = verts
	ab[Mesh.ARRAY_NORMAL] = norms_b
	ab[Mesh.ARRAY_TEX_UV] = sail_data["uvs_back"]
	ab[Mesh.ARRAY_INDEX] = sail_data["idx_back"]
	back_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ab)


static func shape_sail(sail_data: Dictionary, side_sign: float, camber: float, flap_amt: float, t: float) -> void:
	var corners: Array = sail_data["corners"]
	var a_c: Array = corners[0]
	var b_c: Array = corners[1]
	var c_c: Array = corners[2]
	var d_c: Array = corners[3]
	var is_tri: bool = bool(sail_data["triangle"])
	var verts := PackedVector3Array()
	verts.resize((SAIL_NU + 1) * (SAIL_NV + 1))
	for j in range(SAIL_NV + 1):
		var v := float(j) / float(SAIL_NV)
		for i in range(SAIL_NU + 1):
			var u := float(i) / float(SAIL_NU)
			var k := j * (SAIL_NU + 1) + i
			var bx := lerpf(float(a_c[0]), float(b_c[0]), u)
			var by := lerpf(float(a_c[1]), float(b_c[1]), u)
			var tx := float(c_c[0]) if is_tri else lerpf(float(d_c[0]), float(c_c[0]), u)
			var ty := float(c_c[1]) if is_tri else lerpf(float(d_c[1]), float(c_c[1]), u)
			var x := lerpf(bx, tx, v)
			var y := lerpf(by, ty, v)
			var prof := sin(PI * pow(u, 0.8)) * (0.35 + 0.65 * sin(PI * minf(1.0, v * 0.85 + 0.15)))
			var z := side_sign * camber * prof
			if flap_amt > 0.0:
				z += flap_amt * 0.16 * sin(t * 15.0 + u * 9.0 - v * 4.0) * u * (1.0 - v * 0.5)
			verts[k] = Vector3(x, y, z)
	_update_sail_buffers(sail_data, verts)


static func shape_jib(sail_data: Dictionary, angle: float, side_sign: float, camber: float, flap_amt: float, t: float) -> void:
	var jb: Dictionary = sail_data["jib"]
	var t_pt: Vector3 = jb["T"]
	var h_pt: Vector3 = jb["H"]
	var c0: Vector3 = jb["C0"]
	var ja := (h_pt - t_pt).normalized()
	var jv := c0 - t_pt
	var cs := cos(angle)
	var sn := sin(angle)
	var jc := jv * cs + ja.cross(jv) * sn + ja * (ja.dot(jv) * (1.0 - cs)) + t_pt
	var jn := (jc - t_pt).cross(h_pt - t_pt).normalized()
	var sg := side_sign * (-1.0 if jn.z < 0.0 else 1.0)
	var verts := PackedVector3Array()
	verts.resize((SAIL_NU + 1) * (SAIL_NV + 1))
	for j in range(SAIL_NV + 1):
		var v := float(j) / float(SAIL_NV)
		var vv := minf(v, 0.985)
		for i in range(SAIL_NU + 1):
			var u := float(i) / float(SAIL_NU)
			var k := j * (SAIL_NU + 1) + i
			var prof := sin(PI * pow(u, 0.8)) * (1.0 - v * 0.85)
			var off := sg * camber * prof
			if flap_amt > 0.0:
				off += flap_amt * 0.14 * sin(t * 16.0 + u * 9.0 - v * 4.0) * u
			var b_pt := t_pt.lerp(jc, u)
			verts[k] = b_pt.lerp(h_pt, vv) + jn * off
	_update_sail_buffers(sail_data, verts)


func _build_person(jacket: Color) -> Node3D:
	var g := Node3D.new()
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.93, 0.74, 0.6)
	skin.roughness = 0.7
	var jm := StandardMaterial3D.new()
	jm.albedo_color = jacket
	jm.roughness = 0.6
	var legs := StandardMaterial3D.new()
	legs.albedo_color = Color(0.15, 0.2, 0.35)
	legs.roughness = 0.8
	var cap_m := StandardMaterial3D.new()
	cap_m.albedo_color = Color(0.15, 0.3, 0.6)

	var torso := MeshInstance3D.new()
	var t_mesh := CapsuleMesh.new()
	t_mesh.radius = 0.16
	t_mesh.height = 0.64
	torso.mesh = t_mesh
	torso.material_override = jm
	torso.position = Vector3(0.0, 0.38, 0.0)
	g.add_child(torso)

	var head := MeshInstance3D.new()
	var h_mesh := SphereMesh.new()
	h_mesh.radius = 0.115
	h_mesh.height = 0.23
	head.mesh = h_mesh
	head.material_override = skin
	head.position = Vector3(0.0, 0.78, 0.0)
	g.add_child(head)

	var cap := MeshInstance3D.new()
	var c_mesh := SphereMesh.new()
	c_mesh.radius = 0.122
	c_mesh.height = 0.16
	cap.mesh = c_mesh
	cap.material_override = cap_m
	cap.position = Vector3(0.0, 0.83, 0.0)
	g.add_child(cap)

	var leg := MeshInstance3D.new()
	var l_mesh := CapsuleMesh.new()
	l_mesh.radius = 0.09
	l_mesh.height = 0.68
	leg.mesh = l_mesh
	leg.material_override = legs
	leg.rotation.z = PI * 0.5
	leg.position = Vector3(0.3, 0.06, 0.0)
	g.add_child(leg)
	return g


func _build_wind_vane() -> Dictionary:
	var wire := StandardMaterial3D.new()
	wire.albedo_color = Color.html("#b8bcc0")
	wire.metallic = 0.8
	wire.roughness = 0.35
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.95, 0.18, 0.1)
	red.roughness = 0.6
	red.cull_mode = BaseMaterial3D.CULL_DISABLED

	var root := Node3D.new()
	var leg := MeshInstance3D.new()
	var leg_m := CylinderMesh.new()
	leg_m.top_radius = 0.004
	leg_m.bottom_radius = 0.004
	leg_m.height = 0.62
	leg.mesh = leg_m
	leg.material_override = wire
	leg.position = Vector3(0.0, 0.06, 0.0)
	root.add_child(leg)

	var vane := Node3D.new()
	vane.position = Vector3(0.0, 0.37, 0.0)
	root.add_child(vane)

	var arm := MeshInstance3D.new()
	var arm_m := CylinderMesh.new()
	arm_m.top_radius = 0.0035
	arm_m.bottom_radius = 0.0035
	arm_m.height = 0.2
	arm.mesh = arm_m
	arm.material_override = wire
	arm.rotation.z = PI * 0.5
	arm.position = Vector3(0.1, 0.0, 0.0)
	vane.add_child(arm)

	var bead := MeshInstance3D.new()
	var b_m := CylinderMesh.new()
	b_m.top_radius = 0.012
	b_m.bottom_radius = 0.012
	b_m.height = 0.012
	bead.mesh = b_m
	bead.material_override = red
	bead.position = Vector3(0.0, 0.012, 0.0)
	vane.add_child(bead)

	var flag_piv := Node3D.new()
	flag_piv.position = Vector3(0.12, -0.005, 0.0)
	vane.add_child(flag_piv)
	var flag := MeshInstance3D.new()
	var f_m := QuadMesh.new()
	f_m.size = Vector2(0.14, 0.2)
	flag.mesh = f_m
	flag.material_override = red
	flag.position = Vector3(0.0, -0.10, 0.0)
	flag_piv.add_child(flag)

	return {"root": root, "vane": vane, "flag": flag_piv}


func _build_rigging_lines(lines: Array) -> MeshInstance3D:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for seg in lines:
		im.surface_add_vertex(seg[0])
		im.surface_add_vertex(seg[1])
	im.surface_end()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.22, 0.22, 0.22, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func build_lelievlet(opts: Dictionary = {}) -> Dictionary:
	var with_logo: bool = bool(opts.get("logo", true))
	var with_crew: bool = bool(opts.get("crew", true))
	var low_detail: bool = bool(opts.get("low_detail", false))
	var white_sails: bool = bool(opts.get("white", false))
	var show_sails: bool = bool(opts.get("sails", true))

	var group := Node3D.new()
	var parts: Dictionary = {"crew": []}
	var mm: Dictionary = model.meta

	var mast_x := float(mm.get("mastX", 0.895))
	var mast_top := float(mm.get("mastFoot", -0.17)) + float(mm.get("mastLen", 5.388))
	var boom_y := 0.95
	var boom_len := float(mm.get("boomLen", 2.88))
	var gaff_len := float(mm.get("gaffLen", 2.84))
	var stem_arr: Array = mm.get("stem", [2.855, 0.754, 0.0])
	var stem := Vector3(float(stem_arr[0]), float(stem_arr[1]), float(stem_arr[2]))

	# Hull + Mast
	var hull_mi := _make_mesh_node("hull_lo" if low_detail else "hull")
	if hull_mi != null:
		group.add_child(hull_mi)
	var mast_mi := _make_mesh_node("mast", 0.4)
	if mast_mi != null:
		group.add_child(mast_mi)

	# Thwarts (doften)
	var brown_m := StandardMaterial3D.new()
	brown_m.albedo_color = ModelData.COL_BROWN
	brown_m.roughness = 0.55
	for tx: float in [-0.575, 0.375]:
		var t_n: float = (tx - model.xs) / model.hl
		var w := 2.0 * (model.hull_hb(t_n) - 0.075)
		var d_mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.26, 0.035, w)
		d_mi.mesh = bm
		d_mi.material_override = brown_m
		d_mi.position = Vector3(tx, 0.392, 0.0)
		group.add_child(d_mi)

	# Oars (high detail)
	if not low_detail:
		for oar_spec in [["oar", -0.8, 0.44, 0.5, 0.0], ["oar", -0.8, 0.44, -0.5, 0.0], ["soar", 1.3, 0.5, -0.27, 0.075]]:
			var o_mi := _make_mesh_node(str(oar_spec[0]), 0.45)
			if o_mi != null:
				o_mi.position = Vector3(float(oar_spec[1]), float(oar_spec[2]), float(oar_spec[3]))
				o_mi.rotation.z = float(oar_spec[4])
				group.add_child(o_mi)

	# Windvane
	var vane := _build_wind_vane()
	vane["root"].position = Vector3(mast_x, mast_top - 0.02, 0.0)
	group.add_child(vane["root"])
	parts["vane"] = vane

	# Rigging
	var hounds := mast_top - 0.12
	var t_s := (mast_x - 0.15 - model.xs) / model.hl
	var rig_lines := [
		[Vector3(mast_x, hounds, 0.0), stem],
		[Vector3(mast_x, hounds, 0.0), Vector3(mast_x - 0.15, model.hull_ys(t_s), model.hull_hb(t_s) - 0.02)],
		[Vector3(mast_x, hounds, 0.0), Vector3(mast_x - 0.15, model.hull_ys(t_s), -(model.hull_hb(t_s) - 0.02))],
	]
	group.add_child(_build_rigging_lines(rig_lines))

	# Boom + Gaff + Mainsail
	var boom_node := Node3D.new()
	boom_node.position = Vector3(mast_x, boom_y, 0.0)
	group.add_child(boom_node)
	var bm_mi := _make_mesh_node("boom", 0.4)
	if bm_mi != null:
		boom_node.add_child(bm_mi)

	var throat_y := (float(mm.get("mastFoot", -0.17)) + float(mm.get("mastLen", 5.388)) * 0.71) - boom_y
	var g_ang := deg_to_rad(54.0)
	var throat := [0.06, throat_y]
	var peak := [0.06 - cos(g_ang) * (gaff_len - 0.1), throat_y + sin(g_ang) * (gaff_len - 0.1)]
	var gaff_mi := _make_mesh_node("gaff", 0.4)
	if gaff_mi != null:
		gaff_mi.position = Vector3(0.0, throat_y, 0.0)
		gaff_mi.rotation.z = PI * 0.5 - g_ang
		gaff_mi.visible = show_sails
		boom_node.add_child(gaff_mi)

	var sail_hex := "#eeeae2" if white_sails else "#7a2826"
	var mc := [[0.07, 0.05], [-(boom_len - 0.12), 0.06], peak, throat]
	var uv_f := _sail_uv_frame(mc)
	var poly := []
	for p in mc:
		poly.append(_to_uv(uv_f, p))
	var lily := _to_uv(uv_f, [-1.15, throat_y * 1.22])
	var num_hi := _to_uv(uv_f, [-1.05, throat_y * 0.78])
	var num_lo := _to_uv(uv_f, [-1.05, throat_y * 0.50])

	var port_t := _get_sail_texture({"col": sail_hex, "logo": with_logo and not white_sails, "reef": true, "poly": poly, "lx": lily[0], "ly": lily[1], "nx": num_lo[0], "ny": num_lo[1], "mirror": true})
	var stbd_t := _get_sail_texture({"col": sail_hex, "logo": with_logo and not white_sails, "reef": true, "poly": poly, "lx": lily[0], "ly": lily[1], "nx": num_hi[0], "ny": num_hi[1], "mirror": false})
	var main_sail := _create_sail_node(mc, port_t, stbd_t, false)
	boom_node.add_child(main_sail["node"])
	main_sail["node"].visible = show_sails

	# Jib on the forestay
	var jib_t := Vector3(stem.x - 0.04, stem.y + 0.02, 0.0)
	var jib_h := jib_t.lerp(Vector3(mast_x + 0.04, mast_top - 0.1, 0.0), 0.97)
	var jt := _get_sail_texture({"col": sail_hex, "logo": false, "reef": false})
	var jib_sail := _create_sail_node([], jt, jt, true)
	jib_sail["jib"] = {"T": jib_t, "H": jib_h, "C0": Vector3(1.25, 0.95, 0.0)}
	group.add_child(jib_sail["node"])
	jib_sail["node"].visible = show_sails

	# Raked rudder + pivoting centreboard
	var hinge: Array = mm.get("hinge", [[-2.255, -0.091, 0.0], [-2.865, 0.729, 0.0]])
	var ha := Vector3(float(hinge[0][0]), float(hinge[0][1]), float(hinge[0][2]))
	var hb := Vector3(float(hinge[1][0]), float(hinge[1][1]), float(hinge[1][2]))
	var hp := ha.lerp(hb, 0.5)
	var rud_piv := Node3D.new()
	rud_piv.position = hp
	var rm := _make_mesh_node("rudder", 0.42, hp)
	if rm != null:
		rud_piv.add_child(rm)
	group.add_child(rud_piv)
	parts["rud"] = rud_piv
	parts["rud_axis"] = (hb - ha).normalized()

	var pv_arr: Array = mm.get("pivot", [0.825, -0.279, 0.0])
	var pv := Vector3(float(pv_arr[0]), float(pv_arr[1]), float(pv_arr[2]))
	var brd_piv := Node3D.new()
	brd_piv.position = pv
	var brd_mi := _make_mesh_node("board", 0.5, pv)
	if brd_mi != null:
		brd_piv.add_child(brd_mi)
	group.add_child(brd_piv)
	parts["board"] = brd_piv

	# Hiking crew
	if with_crew:
		var helm := _build_person(Color(0.95, 0.45, 0.08))
		group.add_child(helm)
		var mate := _build_person(Color(0.95, 0.75, 0.10))
		group.add_child(mate)
		parts["crew"].append({"node": helm, "x": -1.6, "s": 1.0})
		parts["crew"].append({"node": mate, "x": -0.25, "s": 1.0})

	parts["boom"] = boom_node
	parts["main"] = main_sail
	parts["jib"] = jib_sail

	# Initial sail shape
	if show_sails:
		shape_sail(main_sail, 1.0, 0.16, 0.0, 0.0)
		shape_jib(jib_sail, 0.3, 1.0, 0.14, 0.0, 0.0)

	return {"group": group, "parts": parts}


func pose_boat(parts: Dictionary, st: Dictionary, t: float, anim_sails: bool = true) -> void:
	var boom_node: Node3D = parts["boom"]
	boom_node.rotation.y = float(st.get("boom", 0.0))

	var rud_piv: Node3D = parts["rud"]
	var rud_axis: Vector3 = parts["rud_axis"]
	rud_piv.basis = Basis(rud_axis, float(st.get("rudder", 0.0)) * 0.6)

	var brd_piv: Node3D = parts["board"]
	brd_piv.rotation.z = -0.52 * (1.0 - float(st.get("board", 1.0)))

	var sf := float(st.get("sail_force", 160.0))
	var load_f := clampf(sf / 260.0, 0.15, 1.0)
	var fl := float(st.get("flap", 0.0))
	var sd := float(st.get("side", 1.0))
	if anim_sails:
		shape_sail(parts["main"], sd, 0.06 + 0.2 * load_f * (1.0 - fl), fl, t)
	var jf_load := clampf(float(st.get("jib_f", sf * 0.3)) / 80.0, 0.15, 1.0)
	var jfl := float(st.get("jflap", fl))
	var jsd := float(st.get("jside", sd))
	shape_jib(parts["jib"], float(st.get("jib", 0.0)), jsd, (0.04 + 0.17 * jf_load * (1.0 - jfl)) if anim_sails else 0.15, (jfl * 1.3) if anim_sails else 0.0, t + 0.7)

	# Windvane
	var vane_d: Dictionary = parts["vane"]
	var fa_v := float(st.get("fa", -1.0))
	var fr_v := float(st.get("fr", 0.0))
	vane_d["vane"].rotation.y = atan2(-fr_v, fa_v) + sin(t * 7.0) * 0.05
	vane_d["flag"].rotation.x = sin(t * 11.0) * 0.12

	# Crew automatically shifts to windward side and hikes out
	var fm := maxf(sqrt(fa_v * fa_v + fr_v * fr_v), 1e-4)
	var cur_side := float(st.get("crew_side", -(1.0 if fr_v >= 0.0 else -1.0)))
	if absf(fr_v) / fm > 0.35:
		var want := -1.0 if fr_v >= 0.0 else 1.0
		cur_side = want
	st["crew_side"] = cur_side
	var heel_v := absf(float(st.get("heel", 0.0)))
	for c in parts["crew"]:
		var d := cur_side - float(c["s"])
		c["s"] = float(c["s"]) + signf(d) * minf(absf(d), 0.045)
		var cx := float(c["x"])
		var t2 := (cx - model.xs) / model.hl
		var w := model.hull_hb(t2) - 0.16
		var node: Node3D = c["node"]
		var cs := float(c["s"])
		node.position = Vector3(cx, model.hull_ys(t2) - 0.2, cs * w)
		node.rotation = Vector3(cs * clampf(0.15 + heel_v * 1.2, 0.0, 0.6), PI * 0.5 if cs > 0.0 else -PI * 0.5, 0.0)
