class_name MaasgroepParts
extends Node3D
## Gedeelde bouwstenen voor MaasgroepBuilder: materialen (procedurele texturen), dozen, cilinders,
## prisma's, dakplaten, kademuren, hekken en bomen. Alles in site-lokale assen (X = d, Y = omhoog, Z = a).

var site: MaasgroepSite
var lake: LakeData
var root: Node3D
var _mats: Dictionary = {}

const H := MaasgroepSite.QUAY_H


# ================================================================ materialen
func _mat(key: String, col: Color, rough: float = 0.85, tex: Texture2D = null, tri_scale: float = 0.0, metal: float = 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if tex != null:
		m.albedo_texture = tex
		if tri_scale > 0.0:
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * tri_scale
	_mats[key] = m
	return m


## Procedurele textuur: planken / tegels / panelen (grijswaarden, kleur komt uit albedo_color).
static func _stripe_tex(n: int, vertical: bool, gap: float, noise: float, cross: int = 0) -> ImageTexture:
	var sz := 64
	var img := Image.create_empty(sz, sz, false, Image.FORMAT_RGB8)
	for y in sz:
		for x in sz:
			var c := x if vertical else y
			var o := y if vertical else x
			var f := float(c % (sz / n)) / float(sz / n)
			var g := 0.55 if f < gap else 1.0
			if cross > 0 and float(o % (sz / cross)) / float(sz / cross) < gap:
				g = 0.55
			var nz := 1.0 - noise + noise * fposmod(sin(float(x) * 12.9898 + float(y) * 78.233 + float(c / maxi(1, sz / n)) * 3.1) * 43758.55, 1.0)
			var v := g * nz
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _m_paving() -> StandardMaterial3D:
	return _mat("paving", Color(0.66, 0.65, 0.62), 0.92, _stripe_tex(4, false, 0.05, 0.12, 4), 0.33)
func _m_grass() -> StandardMaterial3D:
	return _mat("grass", Color(0.33, 0.50, 0.20), 0.95, _stripe_tex(16, true, 0.0, 0.35), 0.5)
func _m_wood_dark() -> StandardMaterial3D:
	return _mat("wood_dark", Color(0.30, 0.22, 0.15), 0.9, _stripe_tex(8, true, 0.08, 0.25), 0.8)
func _m_deck() -> StandardMaterial3D:
	return _mat("deck", Color(0.56, 0.50, 0.42), 0.9, _stripe_tex(8, false, 0.08, 0.25), 1.2)
func _m_clad() -> StandardMaterial3D:   # donkerbruine verticale houten delen (hal)
	return _mat("clad", Color(0.33, 0.22, 0.14), 0.88, _stripe_tex(10, true, 0.07, 0.2), 0.7)
func _m_red() -> StandardMaterial3D:
	return _mat("red", Color(0.78, 0.07, 0.08), 0.55)
func _m_roof() -> StandardMaterial3D:
	return _mat("roof", Color(0.24, 0.26, 0.30), 0.75, _stripe_tex(16, true, 0.15, 0.05), 1.0)
func _m_solar() -> StandardMaterial3D:
	return _mat("solar", Color(0.10, 0.13, 0.22), 0.25, _stripe_tex(6, true, 0.06, 0.05, 3), 0.9, 0.4)
func _m_glass() -> StandardMaterial3D:
	return _mat("glass", Color(0.22, 0.30, 0.36), 0.08, null, 0.0, 0.7)
func _m_white() -> StandardMaterial3D:
	return _mat("white", Color(0.90, 0.90, 0.87), 0.8)
func _m_green() -> StandardMaterial3D:
	return _mat("green", Color(0.20, 0.40, 0.25), 0.85, _stripe_tex(12, true, 0.08, 0.15), 0.8)
func _m_black() -> StandardMaterial3D:
	return _mat("black", Color(0.06, 0.06, 0.07), 0.5, null, 0.0, 0.5)


# ================================================================ bouwstenen (site-lokaal)
## Doos met midden op (d, y, a) en maten (lengte langs d, hoogte, breedte langs a).
func _box(size: Vector3, d: float, y: float, a: float, mat: Material, rot_y: float = 0.0, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = Vector3(d, y, a)
	mi.rotation.y = rot_y
	(parent if parent != null else root).add_child(mi)
	return mi


func _cyl(r: float, h: float, d: float, y: float, a: float, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 10
	mi.mesh = cm
	mi.material_override = mat
	mi.position = Vector3(d, y, a)
	(parent if parent != null else root).add_child(mi)
	return mi


## Driehoekig prisma (zadeldak / A-frame): nok langs lokaal X, breedte langs Z, voet op y = 0.
static func _prism_mesh(len_x: float, width_z: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := len_x * 0.5
	var hz := width_z * 0.5
	var p := [Vector3(-hx, 0, -hz), Vector3(-hx, 0, hz), Vector3(-hx, h, 0), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(hx, h, 0)]
	var quads := [[0, 2, 5, 3], [1, 4, 5, 2], [0, 3, 4, 1]]
	for q in quads:
		var a: Vector3 = p[q[0]]; var b: Vector3 = p[q[1]]; var c: Vector3 = p[q[2]]; var e: Vector3 = p[q[3]]
		st.set_uv(Vector2(0, 0)); st.add_vertex(a)
		st.set_uv(Vector2(0, 1)); st.add_vertex(b)
		st.set_uv(Vector2(1, 1)); st.add_vertex(c)
		st.set_uv(Vector2(0, 0)); st.add_vertex(a)
		st.set_uv(Vector2(1, 1)); st.add_vertex(c)
		st.set_uv(Vector2(1, 0)); st.add_vertex(e)
	for tri in [[0, 1, 2], [3, 5, 4]]:
		for k in tri:
			var v: Vector3 = p[k]
			st.set_uv(Vector2(v.z / width_z + 0.5, v.y / maxf(h, 0.01)))
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _prism(len_x: float, width_z: float, h: float, d: float, y: float, a: float, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _prism_mesh(len_x, width_z, h)
	mi.material_override = mat
	mi.position = Vector3(d, y, a)
	(parent if parent != null else root).add_child(mi)
	return mi


## Dakvlak als schuine plaat: van de goot (y0 op a0) naar de nok (y1 op a1), lengte langs d.
func _roof_slab(len_d: float, d: float, a0: float, y0: float, a1: float, y1: float, mat: Material, thick: float = 0.18, parent: Node3D = null) -> MeshInstance3D:
	var run := a1 - a0
	var rise := y1 - y0
	var l := sqrt(run * run + rise * rise)
	var mi := _box(Vector3(len_d, thick, l), d, (y0 + y1) * 0.5, (a0 + a1) * 0.5, mat, 0.0, parent)
	mi.rotation.x = -atan(rise / run) if absf(run) > 1e-4 else -PI * 0.5
	return mi


# ================================================================ samengestelde bouwstenen
## Vlakke plaat tussen a0..a1 en d0..d1, van hoogte y0 tot y1.
func _slab(a0: float, a1: float, d0: float, d1: float, y0: float, y1: float, mat: Material) -> MeshInstance3D:
	return _box(Vector3(d1 - d0, y1 - y0, a1 - a0), (d0 + d1) * 0.5, (y0 + y1) * 0.5, (a0 + a1) * 0.5, mat)


## Houten beschoeiing (kademuur) tussen twee punten (as-evenwijdig), met palen elke 2 m.
func _quay_wall(a0: float, d0: float, a1: float, d1: float, posts: bool = true) -> void:
	var w := MaasgroepSite.WALL_T
	var wood := _m_wood_dark()
	var la := absf(a1 - a0); var ld := absf(d1 - d0)
	_box(Vector3(ld + w, H + 1.6, la + w), (d0 + d1) * 0.5, (H - 1.6) * 0.5, (a0 + a1) * 0.5, wood)
	_box(Vector3(ld + 0.36, 0.12, la + 0.36), (d0 + d1) * 0.5, H + 0.05, (a0 + a1) * 0.5, _mat("cap", Color(0.38, 0.30, 0.22), 0.85))
	if not posts:
		return
	var n := maxi(1, int(maxf(la, ld) / 2.0))
	for k in n + 1:
		var t := float(k) / float(n)
		_cyl(0.11, H + 1.8, lerpf(d0, d1, t) + 0.05, (H - 1.8) * 0.5 + 0.12, lerpf(a0, a1, t), wood)


## Bouw alles wat `fn` maakt onder een eigen node op (d, a) (de bouwstenen hangen aan `root`).
func _under(d: float, a: float, fn: Callable) -> Node3D:
	var keep := root
	var n := Node3D.new()
	n.position = Vector3(d, 0.0, a)
	keep.add_child(n)
	root = n
	fn.call()
	root = keep
	return n


func _fence_mat() -> StandardMaterial3D:
	if _mats.has("fence"):
		return _mats["fence"]
	var fence := StandardMaterial3D.new()
	var fimg := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var on := x % 4 == 0 or y % 4 == 0
			fimg.set_pixel(x, y, Color(0.12, 0.16, 0.13, 1.0 if on else 0.0))
	fence.albedo_texture = ImageTexture.create_from_image(fimg)
	fence.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fence.cull_mode = BaseMaterial3D.CULL_DISABLED
	fence.uv1_triplanar = true
	fence.uv1_scale = Vector3.ONE * 2.0
	fence.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mats["fence"] = fence
	return fence


## Gaashek met zwarte palen tussen twee punten (as-evenwijdig).
func _fence(a0: float, d0: float, a1: float, d1: float) -> void:
	var la := absf(a1 - a0); var ld := absf(d1 - d0)
	_box(Vector3(maxf(ld, 0.04), 1.8, maxf(la, 0.04)), (d0 + d1) * 0.5, H + 0.9, (a0 + a1) * 0.5, _fence_mat())
	var n := maxi(1, int(maxf(la, ld) / 2.5))
	for k in n + 1:
		var t := float(k) / float(n)
		_cyl(0.04, 1.9, lerpf(d0, d1, t), H + 0.95, lerpf(a0, a1, t), _m_black())


func _tree(d: float, a: float, h: float, r: float, col: Color, key: String) -> void:
	_cyl(0.22, h * 0.55, d, H + h * 0.27, a, _mat("trunk", Color(0.30, 0.24, 0.18), 0.95))
	var cm := _mat(key, col, 0.95)
	for k in 3:
		var c := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = r; sm.height = r * 1.6
		c.mesh = sm
		c.material_override = cm
		c.position = Vector3(d + (float(k) - 1.0) * r * 0.45, H + h * 0.62 + float(k % 2) * r * 0.4, a + float(k % 2) * r * 0.3 - r * 0.15)
		root.add_child(c)
