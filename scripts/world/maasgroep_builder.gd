class_name MaasgroepBuilder
extends Node3D
## 3D-terrein van Maasgroep 18 volgens MaasgroepSite (satellietfoto + foto's):
## kade met houten beschoeiing en betonstrook, grasvelden, A-framehal met zonnepanelen
## en rode glasgevel, groene loods, Rotterdamse Watersportvereniging, Stella Maris,
## witte tent, vlaggenmasten, mastenkraan, ingang met zwart hek, steigers met
## lelievletten en MS Bink. Alles wordt in site-lokale assen gebouwd (X = d, Z = a).

var site: MaasgroepSite
var lake: LakeData
var root: Node3D
var moored: Array[Node3D] = []
var flags: Array = []          # [{pivot: Node3D, cloth: MeshInstance3D}]
var _mats: Dictionary = {}

const H := MaasgroepSite.QUAY_H


func build(site_in: MaasgroepSite, lake_in: LakeData, boat_builder: BoatBuilder) -> void:
	site = site_in
	lake = lake_in
	name = "Maasgroep18"
	root = Node3D.new()
	root.name = "Terrein"
	root.transform = site.site_xform()
	add_child(root)
	_build_ground()
	_build_quay()
	_build_jetties()
	_build_aframe_hall()
	_build_green_shed()
	_build_rwv()
	_build_stella_maris()
	_build_tent()
	_build_flags()
	_build_mast_crane()
	_build_entrance()
	_build_trees_and_tables()
	_build_boats(boat_builder)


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


# ================================================================ grond & kade
func _build_ground() -> void:
	var A0 := MaasgroepSite.A0
	var A1 := MaasgroepSite.A1
	var D0 := MaasgroepSite.D0
	var w := MaasgroepSite.WALL_T
	# Massieve terreinplaat (betontegels) tot de kade
	_box(Vector3(-w - D0, H + 1.5, A1 - A0), (D0 - w) * 0.5, (H - 1.5) * 0.5, (A0 + A1) * 0.5, _m_paving())
	# Grasvelden (iets hoger dan de tegels)
	for g in [[-36.0, -14.0, -32.0, -13.0], [-12.0, 6.0, -56.0, -32.0], [12.0, 22.0, -30.0, -12.0], [-46.0, -30.0, -76.0, -64.0], [10.0, 31.0, -76.0, -64.0]]:
		_box(Vector3(g[3] - g[2], 0.06, g[1] - g[0]), (g[2] + g[3]) * 0.5, H + 0.03, (g[0] + g[1]) * 0.5, _m_grass())
	# Pad naar de ingang (lichtere tegels)
	_box(Vector3(18.0, 0.04, 3.2), D0 + 9.0, H + 0.02, 0.0, _mat("path", Color(0.74, 0.72, 0.68), 0.9, _stripe_tex(4, false, 0.05, 0.1, 8), 0.5))


func _build_quay() -> void:
	var A0 := MaasgroepSite.A0
	var A1 := MaasgroepSite.A1
	var D0 := MaasgroepSite.D0
	var w := MaasgroepSite.WALL_T
	var wood := _m_wood_dark()
	# Houten beschoeiing langs het water (oost) en de zuidkant
	_box(Vector3(w, H + 1.6, A1 - A0), -w * 0.5, (H - 1.6) * 0.5, (A0 + A1) * 0.5, wood)
	_box(Vector3(-D0, H + 1.6, w), D0 * 0.5, (H - 1.6) * 0.5, A1 - w * 0.5, wood)
	# Dekbalk bovenop + palen
	var cap := _mat("cap", Color(0.38, 0.30, 0.22), 0.85)
	_box(Vector3(0.36, 0.12, A1 - A0), -0.15, H + 0.05, (A0 + A1) * 0.5, cap)
	_box(Vector3(-D0, 0.12, 0.36), D0 * 0.5, H + 0.05, A1 - 0.15, cap)
	var aa := A0 + 1.0
	while aa < A1:
		_cyl(0.11, H + 1.8, 0.05, (H - 1.8) * 0.5 + 0.12, aa, wood)
		aa += 2.0
	var dd := -1.0
	while dd > D0:
		_cyl(0.11, H + 1.8, dd, (H - 1.8) * 0.5 + 0.12, A1 + 0.05, wood)
		dd -= 2.0
	# Bolders op de kade
	for ab: float in [-30.0, -14.0, -9.0, 5.0, 9.0, 20.0]:
		_cyl(0.13, 0.45, -0.5, H + 0.22, ab, _m_black())


func _build_jetties() -> void:
	var deck := _m_deck()
	var wood := _m_wood_dark()
	var top := MaasgroepSite.JETTY_H
	for j: Array in site.jetties:
		var a1 := float(j[0]); var d1 := float(j[1]); var a2 := float(j[2]); var d2 := float(j[3]); var wdt := float(j[4])
		var jl := Vector2(a2 - a1, d2 - d1).length()
		var ang := atan2(a2 - a1, d2 - d1)   # in het (d, a)-vlak; lokaal X = d
		var mi := _box(Vector3(jl, 0.14, wdt), (d1 + d2) * 0.5, top - 0.07, (a1 + a2) * 0.5, deck)
		mi.rotation.y = -ang
		# Palen langs beide zijden
		var n := maxi(1, int(jl / 3.0))
		for k in n + 1:
			var t := float(k) / float(n)
			var ca := lerpf(a1, a2, t); var cd := lerpf(d1, d2, t)
			var side := Vector2(cos(ang), -sin(ang)) * (wdt * 0.5 + 0.08)   # loodrecht in (a, d)
			for s: float in [-1.0, 1.0]:
				_cyl(0.09, 2.6, cd + side.y * s, top + 0.35 - 1.3, ca + side.x * s, wood)


# ================================================================ gebouwen
func _build_aframe_hall() -> void:
	# Hoge A-framehal: nok haaks op de kade, glazen kopgevel met rode kozijnen naar het water.
	var d_w := -29.0; var d_e := -11.0; var half := 6.0; var ridge := 9.5
	var hl := d_e - d_w
	var dc := (d_w + d_e) * 0.5
	var base := H
	# Romp (prisma) in bruin hout, daken als platen eroverheen
	_prism(hl, half * 2.0, ridge, dc, base, 0.0, _m_clad())
	var eave := 0.6
	_roof_slab(hl + 0.8, dc, -half - eave * 0.6, base + 0.0, 0.05, base + ridge + 0.15, _m_roof())
	_roof_slab(hl + 0.8, dc, half + eave * 0.6, base + 0.0, -0.05, base + ridge + 0.15, _m_roof())
	# Zonnepanelen op het noordvlak (-a)
	var sp := _roof_slab(hl - 2.0, dc, -half + 0.6, base + 0.95, -0.7, base + ridge - 1.0, _m_solar(), 0.06)
	sp.position += Vector3(0.0, 0.12, 0.0)
	# Glazen kopgevel (oost) met rode kozijnen
	var gl := _prism(0.08, half * 2.0 - 0.6, ridge - 0.5, d_e + 0.05, base + 0.1, 0.0, _m_glass())
	gl.name = "Glasgevel"
	var red := _m_red()
	for k in 7:
		var aa := -half + 0.3 + float(k) * (half * 2.0 - 0.6) / 6.0
		var hh := (ridge - 0.5) * (1.0 - absf(aa) / (half - 0.3))
		if hh > 0.3:
			_box(Vector3(0.14, hh, 0.12), d_e + 0.1, base + 0.1 + hh * 0.5, aa, red)
	for yy: float in [2.6, 5.4]:
		var wdt: float = (half * 2.0 - 0.6) * (1.0 - yy / (ridge - 0.5))
		_box(Vector3(0.14, 0.12, wdt), d_e + 0.1, base + yy, 0.0, red)
	# Rood balkon voor de gevel
	_box(Vector3(1.6, 0.14, 7.0), d_e + 0.8, base + 2.6, 0.0, red)
	_box(Vector3(0.06, 1.0, 7.0), d_e + 1.55, base + 3.15, 0.0, red)
	# Dakkapel op het zuidvlak met rode kozijnen
	var dk := Node3D.new()
	root.add_child(dk)
	_box(Vector3(6.0, 2.0, 2.6), dc + 1.0, base + 5.0, 3.6, _m_clad(), 0.0, dk)
	_box(Vector3(6.6, 0.16, 3.0), dc + 1.0, base + 6.08, 3.8, _m_roof(), 0.0, dk)
	_box(Vector3(5.4, 1.3, 0.06), dc + 1.0, base + 5.0, 4.92, _m_glass(), 0.0, dk)
	for k in 4:
		_box(Vector3(0.12, 1.5, 0.1), dc + 1.0 - 2.7 + float(k) * 1.8, base + 5.0, 4.96, red, 0.0, dk)
	_box(Vector3(5.8, 0.12, 0.1), dc + 1.0, base + 5.7, 4.96, red, 0.0, dk)
	_box(Vector3(5.8, 0.12, 0.1), dc + 1.0, base + 4.3, 4.96, red, 0.0, dk)
	# Lage aanbouw aan de zuidkant: bruine delen, rode boeidelen, grote open deur
	var a_in := half - 0.6; var a_out := half + 4.2; var hb := 3.3
	_box(Vector3(hl, hb, a_out - a_in), dc, base + hb * 0.5, (a_in + a_out) * 0.5, _m_clad())
	_roof_slab(hl + 0.6, dc, a_out + 0.4, base + hb - 0.1, a_in, base + hb + 0.6, _m_roof(), 0.14)
	_box(Vector3(hl + 0.6, 0.28, 0.08), dc, base + hb - 0.05, a_out + 0.42, red)
	_box(Vector3(0.08, 0.28, a_out - a_in + 0.4), d_e + 0.3, base + hb + 0.2, (a_in + a_out) * 0.5, red)
	_box(Vector3(3.2, 2.6, 0.05), dc + 2.5, base + 1.3, a_out + 0.03, _mat("dark_in", Color(0.05, 0.05, 0.05), 1.0))
	for dd: float in [dc + 0.85, dc + 4.15]:
		_box(Vector3(0.18, 2.8, 0.12), dd, base + 1.4, a_out + 0.06, red)
	_box(Vector3(3.5, 0.18, 0.12), dc + 2.5, base + 2.75, a_out + 0.06, red)
	# Ramen aan de oostkant van de aanbouw
	_box(Vector3(0.05, 1.1, 2.6), d_e + 0.03, base + 1.8, (a_in + a_out) * 0.5, _m_glass())


func _build_green_shed() -> void:
	# Groene loods: lang en laag, groene delen, grijs zadeldak, witte kozijnen.
	var a0 := -32.0; var a1 := -7.0; var d0 := -62.0; var d1 := -54.0; var hw := 3.0
	var ac := (a0 + a1) * 0.5; var dc := (d0 + d1) * 0.5
	_box(Vector3(d1 - d0, hw, a1 - a0), dc, H + hw * 0.5, ac, _m_green())
	# Zadeldak met de nok langs a: prisma 90° gedraaid
	var pr := _prism(a1 - a0 + 0.6, d1 - d0 + 0.8, 1.4, dc, H + hw, ac, _m_roof())
	pr.rotation.y = PI * 0.5
	_box(Vector3(0.1, 0.25, a1 - a0 + 0.6), d1 + 0.42, H + hw - 0.05, ac, _mat("green_trim", Color(0.10, 0.32, 0.16), 0.7))
	_box(Vector3(0.1, 0.25, a1 - a0 + 0.6), d0 - 0.42, H + hw - 0.05, ac, _mat("green_trim", Color(0.10, 0.32, 0.16), 0.7))
	for k in 6:
		var aa := a0 + 2.5 + float(k) * 4.0
		_box(Vector3(0.06, 1.1, 1.6), d1 + 0.03, H + 1.7, aa, _m_glass())
		_box(Vector3(0.08, 1.3, 1.8), d1 + 0.01, H + 1.7, aa, _m_white())
	_box(Vector3(0.06, 2.4, 2.6), d1 + 0.04, H + 1.2, a1 - 2.0, _mat("door_g", Color(0.85, 0.85, 0.80), 0.8))


func _build_rwv() -> void:
	# Rotterdamse Watersportvereniging: wit gebouw, rode band/kozijnen, donker dak met zonnepanelen.
	var a0 := 8.0; var a1 := 30.0; var d0 := -62.0; var d1 := -46.0; var hw := 3.4
	var ac := (a0 + a1) * 0.5; var dc := (d0 + d1) * 0.5
	_box(Vector3(d1 - d0, hw, a1 - a0), dc, H + hw * 0.5, ac, _m_white())
	_box(Vector3(d1 - d0 + 0.1, 0.35, a1 - a0 + 0.1), dc, H + hw - 0.2, ac, _m_red())
	var pr := _prism(d1 - d0 + 0.8, a1 - a0 + 0.8, 2.6, dc, H + hw, ac, _m_roof())
	pr.rotation.y = 0.0
	_roof_slab(d1 - d0 - 2.0, dc, a0 + 1.0, H + hw + 0.3, ac - 1.0, H + hw + 2.2, _m_solar(), 0.05)
	_roof_slab(d1 - d0 - 2.0, dc, a1 - 1.0, H + hw + 0.3, ac + 1.0, H + hw + 2.2, _m_solar(), 0.05)
	for k in 5:
		var aa := a0 + 2.5 + float(k) * 4.2
		_box(Vector3(0.06, 1.3, 2.2), d1 + 0.03, H + 1.8, aa, _m_glass())
		_box(Vector3(0.08, 1.5, 2.4), d1 + 0.01, H + 1.8, aa, _m_red())


func _build_stella_maris() -> void:
	# Scoutinggroep Stella Maris (noordkant): bruin houten gebouw met een terras aan het water.
	var a0 := -49.0; var a1 := -38.0; var d0 := -26.0; var d1 := -6.0; var hw := 5.6
	var ac := (a0 + a1) * 0.5; var dc := (d0 + d1) * 0.5
	_box(Vector3(d1 - d0, hw, a1 - a0), dc, H + hw * 0.5, ac, _m_clad())
	_box(Vector3(d1 - d0 + 0.6, 0.3, a1 - a0 + 0.6), dc, H + hw + 0.15, ac, _m_roof())
	for k in 4:
		for yy: float in [1.6, 4.2]:
			var dd := d0 + 3.0 + float(k) * 4.8
			_box(Vector3(1.8, 1.2, 0.06), dd, H + yy, a1 + 0.03, _m_glass())
			_box(Vector3(2.0, 1.4, 0.04), dd, H + yy, a1 + 0.01, _m_white())
	_box(Vector3(5.5, 0.14, a1 - a0), d1 + 2.75, H + 0.1, ac, _m_deck())


func _build_tent() -> void:
	var ac := 25.0; var dc := -26.0
	_box(Vector3(7.0, 2.5, 5.5), dc, H + 1.25, ac, _m_white())
	_prism(7.2, 5.7, 1.3, dc, H + 2.5, ac, _m_white())


# ================================================================ vlaggen, kraan, ingang, bomen
func _build_flags() -> void:
	var specs := [
		[-9.0, -16.0, [Color.html("#ae1c28"), Color.html("#ffffff"), Color.html("#21468b")]],
		[-9.0, -19.0, [Color.html("#5a2d82"), Color.html("#f2c500"), Color.html("#5a2d82")]],
	]
	for s in specs:
		var pivot := Node3D.new()
		pivot.position = Vector3(float(s[0]), H, float(s[1]))
		root.add_child(pivot)
		_cyl(0.07, 9.0, 0.0, 4.5, 0.0, _m_white(), pivot)
		_cyl(0.12, 0.25, 0.0, 9.1, 0.0, _mat("gold", Color(0.85, 0.7, 0.25), 0.4, null, 0.0, 0.6), pivot)
		var cols: Array = s[2]
		var img := Image.create_empty(6, 3, false, Image.FORMAT_RGBA8)
		for fy in 3:
			for fx in 6:
				img.set_pixel(fx, fy, cols[fy])
		var fm := StandardMaterial3D.new()
		fm.albedo_texture = ImageTexture.create_from_image(img)
		fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		var cloth := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.8, 1.2)
		cloth.mesh = q
		cloth.material_override = fm
		cloth.position = Vector3(0.9, 8.3, 0.0)
		pivot.add_child(cloth)
		flags.append({"pivot": pivot, "cloth": cloth})


func _build_mast_crane() -> void:
	# Witte mastenkraan op de kade (om masten te strijken/zetten)
	var w := _m_white()
	_box(Vector3(0.9, 0.3, 0.9), -1.2, H + 0.15, 6.0, _m_paving())
	_cyl(0.11, 6.5, -1.2, H + 3.3, 6.0, w)
	var boom := _cyl(0.07, 4.5, -0.2, H + 5.6, 6.0, w)
	boom.rotation.z = -1.05
	var stay := _cyl(0.02, 2.6, -0.6, H + 5.0, 6.0, _m_black())
	stay.rotation.z = 0.6


func _build_entrance() -> void:
	# Ingang aan de westkant: zwart stalen poorthek, gaashek langs de rand, lantaarnpaal.
	var D0 := MaasgroepSite.D0
	var blk := _m_black()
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
	for seg in [[MaasgroepSite.A0, -2.0], [2.0, MaasgroepSite.A1]]:
		var a0 := float(seg[0]); var a1 := float(seg[1])
		_box(Vector3(0.04, 1.8, a1 - a0), D0 + 0.2, H + 0.9, (a0 + a1) * 0.5, fence)
		var aa := a0
		while aa <= a1:
			_cyl(0.04, 1.9, D0 + 0.2, H + 0.95, aa, blk)
			aa += 2.5
	# Twee poortdelen met verticale spijlen
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0.06, 0.06, 1.9), D0 + 0.2, H + 1.9, s * 1.0, blk)
		_box(Vector3(0.06, 0.06, 1.9), D0 + 0.2, H + 0.15, s * 1.0, blk)
		for k in 10:
			_box(Vector3(0.03, 1.8, 0.03), D0 + 0.2, H + 1.0, s * (0.1 + float(k) * 0.19), blk)
	for s: float in [-2.05, 2.05]:
		_box(Vector3(0.12, 2.2, 0.12), D0 + 0.2, H + 1.1, s, blk)
	# Lantaarnpaal en struiken langs het hek
	var grey := _mat("lamp", Color(0.6, 0.62, 0.64), 0.5, null, 0.0, 0.5)
	_cyl(0.07, 6.0, D0 - 1.5, H + 3.0, -4.0, grey)
	_box(Vector3(0.6, 0.18, 0.3), D0 - 1.25, H + 6.0, -4.0, grey)
	var bush := _mat("bush", Color(0.20, 0.36, 0.14), 0.95)
	for k in 14:
		var aa := MaasgroepSite.A0 + 3.0 + float(k) * 5.8
		if absf(aa) < 4.0:
			continue
		var b := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.2; sm.height = 1.8
		b.mesh = sm
		b.material_override = bush
		b.position = Vector3(D0 + 1.4, H + 0.6, aa)
		root.add_child(b)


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


func _build_trees_and_tables() -> void:
	var leaf := Color(0.25, 0.42, 0.16)
	for t in [[-62.0, -30.0, 13.0, 3.4], [-70.0, -14.0, 14.0, 3.8], [-44.0, -34.0, 12.0, 3.0], [-34.0, 9.0, 10.0, 2.6], [-70.0, 6.0, 13.0, 3.4], [-40.0, 30.0, 11.0, 3.0], [-74.0, 22.0, 12.0, 3.2], [-50.0, -46.0, 12.0, 3.2]]:
		_tree(float(t[0]), float(t[1]), float(t[2]), float(t[3]), leaf, "leaf")
	_tree(-8.0, -9.0, 6.0, 2.0, Color(0.93, 0.70, 0.80), "blossom")   # bloesemboom bij de hal
	var wood := _mat("table", Color(0.55, 0.38, 0.22), 0.85)
	for p in [[-20.0, -28.0], [-24.0, -22.0], [-18.0, -18.0]]:
		var d := float(p[0]); var a := float(p[1])
		_box(Vector3(0.8, 0.06, 2.0), d, H + 0.75, a, wood)
		for s: float in [-0.7, 0.7]:
			_box(Vector3(0.3, 0.05, 2.0), d + s, H + 0.45, a, wood)
		for s: float in [-0.8, 0.8]:
			_box(Vector3(1.6, 0.72, 0.08), d, H + 0.38, a + s, wood)


# ================================================================ boten
func _build_boats(boat_builder: BoatBuilder) -> void:
	for b: Dictionary in site.berths:
		var wp := site.to_world(float(b["a"]), float(b["d"]))
		var yaw := site.yaw_of(b["dir"])
		if b["kind"] == "bink":
			var bink := _build_ms_bink()
			bink.position = Vector3(wp.x, 0.0, wp.y)
			bink.rotation.y = yaw
			add_child(bink)
		elif boat_builder != null:
			var vb := boat_builder.build_lelievlet({"logo": false, "crew": false, "low_detail": true, "sails": false})
			var g: Node3D = vb["group"]
			g.position = Vector3(wp.x, 0.1, wp.y)
			g.rotation.y = yaw
			add_child(g)
			moored.append(g)


## MS Bink: lang woonschip, donkerrode romp met zwarte onderkant, crème opbouw met
## patrijspoorten, stuurhut achter, zonnepaneel en gele berghoutstreep. Lokaal +X = boeg.
func _build_ms_bink() -> Node3D:
	var g := Node3D.new()
	g.name = "MSBink"
	var L := MaasgroepSite.BINK_LEN; var B := MaasgroepSite.BINK_BEAM
	var hull_red := _mat("bink_red", Color(0.42, 0.08, 0.08), 0.6)
	var cream := _mat("bink_cream", Color(0.88, 0.80, 0.62), 0.7)
	_box(Vector3(L - 3.0, 1.1, B), -1.5, -0.25, 0.0, _m_black(), 0.0, g)
	_box(Vector3(L - 3.0, 1.0, B), -1.5, 0.75, 0.0, hull_red, 0.0, g)
	# Spitse boeg: ruit (45° gedraaide doos) waarvan de voorste helft uit de romp steekt
	var bs := B / sqrt(2.0)
	_box(Vector3(bs, 1.1, bs), L * 0.5 - 3.0, -0.25, 0.0, _m_black(), PI * 0.25, g)
	_box(Vector3(bs, 1.0, bs), L * 0.5 - 3.0, 0.75, 0.0, hull_red, PI * 0.25, g)
	_box(Vector3(bs - 0.07, 0.08, bs - 0.07), L * 0.5 - 3.0, 1.28, 0.0, _m_deck(), PI * 0.25, g)
	_box(Vector3(L - 2.8, 0.12, B + 0.04), -1.5, 1.1, 0.0, _mat("bink_yellow", Color(0.95, 0.72, 0.10), 0.5), 0.0, g)
	_box(Vector3(L - 3.4, 0.08, B - 0.1), -1.5, 1.28, 0.0, _m_deck(), 0.0, g)
	_box(Vector3(14.0, 1.4, B - 1.2), -1.0, 1.95, 0.0, cream, 0.0, g)
	_box(Vector3(14.4, 0.12, B - 0.9), -1.0, 2.7, 0.0, _mat("bink_roof", Color(0.45, 0.30, 0.18), 0.7), 0.0, g)
	_box(Vector3(2.2, 0.05, 1.6), 1.5, 2.8, 0.0, _m_solar(), 0.0, g)
	for k in 8:
		for s: float in [-1.0, 1.0]:
			var p := _cyl(0.17, 0.06, -7.0 + float(k) * 1.8, 2.0, s * (B - 1.2) * 0.5, _m_black(), g)
			p.rotation.x = PI * 0.5
	# Stuurhut achter
	_box(Vector3(2.8, 2.2, B - 1.2), -10.0, 2.35, 0.0, cream, 0.0, g)
	_box(Vector3(3.0, 0.14, B - 0.9), -10.0, 3.5, 0.0, _mat("bink_roof", Color(0.45, 0.30, 0.18), 0.7), 0.0, g)
	_box(Vector3(0.05, 0.8, B - 1.6), -8.58, 2.9, 0.0, _m_glass(), 0.0, g)
	# Naambord
	var lbl := Label3D.new()
	lbl.text = "MS BINK"
	lbl.font_size = 64
	lbl.pixel_size = 0.006
	lbl.modulate = Color(0.95, 0.95, 0.95)
	lbl.outline_modulate = Color(0.1, 0.1, 0.1)
	lbl.position = Vector3(L * 0.5 - 4.5, 0.75, B * 0.5 + 0.03)
	g.add_child(lbl)
	return g


# ================================================================ elk frame
func update(sim_t: float, wind_vec: Vector2) -> void:
	for f: Dictionary in flags:
		var pivot: Node3D = f["pivot"]
		pivot.global_rotation.y = -atan2(wind_vec.y, wind_vec.x)
		(f["cloth"] as Node3D).rotation.y = sin(sim_t * 6.0 + pivot.position.z) * 0.14
