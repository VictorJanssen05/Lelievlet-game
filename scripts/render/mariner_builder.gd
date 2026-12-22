class_name MarinerBuilder
extends RefCounted
## Gedetailleerde Mariner 20 (tweetakt) buitenboordmotor, naar de foto's van onze RIB:
## ronde grijze kap met bolle bovenkant en handgreep-uitsparing, rondom lopende strepen
## (donkerrood, rood, oranje, lichtoranje), zwarte afdichtrand, onderkap met schakelhendel en
## stopschakelaar, middenstuk met "20", gestroomlijnde staart, anti-ventilatieplaat, torpedo-
## vormig staartstuk met koelwaterrooster, scheg, trimvinnetje, zwarte drieblads schroef met
## spoed, zwenkbeugel en helmstok met geribbeld draaigas.
##
## Vormen worden "geloft": doorsneden (superellipsen) langs een as, met analytisch gladde normalen.
## Assen (zoals in RibBuilder.motor_tilt): +X = naar de boot (voor), +Y = omhoog, Z = zijkant.

const GREY := Color(0.50, 0.52, 0.55)
const GREY_DARK := Color(0.33, 0.34, 0.36)
const ALU := Color(0.58, 0.60, 0.62)
const BLACK := Color(0.035, 0.035, 0.04)
const STRIPES := [Color(0.98, 0.58, 0.14), Color(0.95, 0.36, 0.08), Color(0.80, 0.11, 0.09), Color(0.42, 0.06, 0.08)]   # van onder naar boven

var _mats := {}
var prop: Node3D
var tiller_grip: Node3D


func mat(c: Color, rough: float, metal: float = 0.0, coat: bool = false) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f_%s" % [c.to_html(), rough, metal, coat]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if coat:
		m.clearcoat_enabled = true
		m.clearcoat = 0.6
		m.clearcoat_roughness = 0.25
	_mats[key] = m
	return m


# ================================================================== loft
## Superellips-component: sign(c) * |c|^(2/n)
static func _se(c: float, n: float) -> float:
	return signf(c) * pow(absf(c), 2.0 / n)


## Punt op een loft. f(s) -> Vector3(c1, h1, h2): middelpunt langs u, halve maat langs u en langs v.
## axis "y": u = x, v = z (doorsneden liggen horizontaal); axis "x": u = y, v = z.
static func _pt(f: Callable, s: float, th: float, n_pos: float, n_neg: float, axis: String) -> Vector3:
	var p: Vector3 = f.call(s)
	var c := cos(th)
	var n := n_pos if c >= 0.0 else n_neg
	var u := p.x + p.y * _se(c, n)
	var v := p.z * _se(sin(th), n)
	return Vector3(u, s, v) if axis == "y" else Vector3(s, u, v)


## Gesloten loft over de stations `ss`, `seg` punten rond; caps = [begin, eind] dichtmaken.
static func loft(ss: Array, f: Callable, seg: int, n_pos: float, n_neg: float, axis: String = "y", caps := [false, false]) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var norms: Array = []
	var eps := 1e-4
	for s: float in ss:
		var ring := PackedVector3Array()
		var nr := PackedVector3Array()
		var ctr: Vector3 = f.call(s)
		for i in seg:
			var th := float(i) / float(seg) * TAU
			var p := _pt(f, s, th, n_pos, n_neg, axis)
			var dth := _pt(f, s, th + 0.002, n_pos, n_neg, axis) - _pt(f, s, th - 0.002, n_pos, n_neg, axis)
			var ds := _pt(f, s + eps, th, n_pos, n_neg, axis) - _pt(f, s - eps, th, n_pos, n_neg, axis)
			var nn := dth.cross(ds)
			var out := p - (Vector3(ctr.x, s, 0.0) if axis == "y" else Vector3(s, ctr.x, 0.0))
			if nn.length() < 1e-9:
				nn = out
			nn = nn.normalized()
			if nn.dot(out) < 0.0:
				nn = -nn
			ring.append(p)
			nr.append(nn)
		rings.append(ring)
		norms.append(nr)
	for k in rings.size() - 1:
		var r0: PackedVector3Array = rings[k]; var r1: PackedVector3Array = rings[k + 1]
		var n0: PackedVector3Array = norms[k]; var n1: PackedVector3Array = norms[k + 1]
		for i in seg:
			var j := (i + 1) % seg
			for q in [[r0[i], n0[i]], [r1[i], n1[i]], [r1[j], n1[j]], [r0[i], n0[i]], [r1[j], n1[j]], [r0[j], n0[j]]]:
				st.set_normal(q[1])
				st.add_vertex(q[0])
	for e in 2:
		if not caps[e]:
			continue
		var k := 0 if e == 0 else rings.size() - 1
		var r: PackedVector3Array = rings[k]
		var s: float = ss[k]
		var ctr: Vector3 = f.call(s)
		var cp := Vector3(ctr.x, s, 0.0) if axis == "y" else Vector3(s, ctr.x, 0.0)
		var nrm := (Vector3.UP if axis == "y" else Vector3.RIGHT) * (1.0 if e == 1 else -1.0)
		for i in seg:
			var j := (i + 1) % seg
			for q in [cp, r[i], r[j]]:
				st.set_normal(nrm)
				st.add_vertex(q)
	return st.commit()


## Stations van a naar b, n stuks, dichter bij de uiteinden (voor afrondingen).
static func stations(a: float, b: float, n: int, dense_end := true) -> Array:
	var out: Array = []
	for i in n:
		var t := float(i) / float(n - 1)
		if dense_end:
			t = 0.5 - 0.5 * cos(t * PI)
		out.append(lerpf(a, b, t))
	return out


## Plat profiel (2D-polygoon) met dikte: plane "xy" = dikte langs z, "xz" = dikte langs y.
static func slab(poly: PackedVector2Array, thick: float, plane: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := Geometry2D.triangulate_polygon(poly)
	var h := thick * 0.5
	var to3 := func(p: Vector2, o: float) -> Vector3:
		return Vector3(p.x, p.y, o) if plane == "xy" else Vector3(p.x, o, p.y)
	var up := Vector3(0, 0, 1) if plane == "xy" else Vector3(0, 1, 0)
	for side: float in [1.0, -1.0]:
		for i in range(0, tri.size(), 3):
			for k in 3:
				st.set_normal(up * side)
				st.add_vertex(to3.call(poly[tri[i + k]], h * side))
	for i in poly.size():
		var a := poly[i]; var b := poly[(i + 1) % poly.size()]
		var e := (b - a).normalized()
		var n2 := Vector2(e.y, -e.x)
		var nn := Vector3(n2.x, n2.y, 0.0) if plane == "xy" else Vector3(n2.x, 0.0, n2.y)
		for q in [to3.call(a, h), to3.call(b, h), to3.call(b, -h), to3.call(a, h), to3.call(b, -h), to3.call(a, -h)]:
			st.set_normal(nn)
			st.add_vertex(q)
	return st.commit()


func _mi(m: Mesh, mt: Material, parent: Node3D, p := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mt
	mi.position = p
	parent.add_child(mi)
	return mi


func _cyl(r0: float, r1: float, h: float, mt: Material, parent: Node3D, p: Vector3, rot := Vector3.ZERO, seg := 16) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r0; cm.bottom_radius = r1; cm.height = h; cm.radial_segments = seg; cm.rings = 1
	var mi := _mi(cm, mt, parent, p)
	mi.rotation = rot
	return mi


## Afgeronde doos (plattegrond superellips, boven/onder afgerond) met midden op p.
func _rbox(size: Vector3, r: float, mt: Material, parent: Node3D, p: Vector3) -> MeshInstance3D:
	var hx := size.x * 0.5; var hy := size.y * 0.5; var hz := size.z * 0.5
	var f := func(y: float) -> Vector3:
		var sh := 0.0
		var d := hy - absf(y)
		if d < r:
			var t := clampf(1.0 - d / r, 0.0, 0.985)
			sh = r * (1.0 - sqrt(1.0 - t * t))
		return Vector3(0.0, maxf(hx - sh, 0.002), maxf(hz - sh, 0.002))
	return _mi(loft(stations(-hy, hy, 10), f, 24, 6.0, 6.0, "y", [true, true]), mt, parent, p)


func _label(txt: String, size: int, px: float, col: Color, parent: Node3D, p: Vector3, yaw: float) -> Label3D:
	var lb := Label3D.new()
	lb.text = txt
	lb.font_size = size
	lb.pixel_size = px
	lb.outline_size = 0
	lb.modulate = col
	lb.double_sided = false
	lb.position = p
	lb.rotation.y = yaw
	parent.add_child(lb)
	return lb


# ================================================================== de motor
## Bouwt de motor onder `t` (de trim-node). Zet `prop` en `tiller_grip`.
func build(t: Node3D) -> void:
	var paint := mat(GREY, 0.34, 0.05, true)
	var paint_d := mat(GREY_DARK, 0.40, 0.05, true)
	var alu := mat(ALU, 0.37, 0.80)
	var black := mat(BLACK, 0.55)
	_build_cowling(t, paint, paint_d, black)
	_build_lower(t, paint, paint_d, black)
	_build_leg(t, alu, black)
	_build_prop(t, black)
	_build_swivel(t, paint_d, alu, black)
	_build_tiller(t, paint, black)


## Kap: horizontale doorsneden, voorkant hoekiger dan de ronde achterkant, bolle bovenkant.
func _hood_f() -> Callable:
	var y0 := 0.255; var y_top := 0.53; var r := 0.075
	return func(y: float) -> Vector3:
		var hl := 0.255; var hw := 0.172
		var lip := 0.005 * (1.0 - smoothstep(y0, y0 + 0.025, y))     # kraagje onderaan
		var lean := 1.0 - 0.07 * clampf((y - y0) / (y_top - y0), 0.0, 1.0)   # zijkanten iets naar binnen
		var sh := 0.0
		if y > y_top - r:
			var tt := clampf((y - (y_top - r)) / r, 0.0, 0.992)
			sh = r * (1.0 - sqrt(1.0 - tt * tt))
		return Vector3(-0.205, hl + lip - sh, hw * lean + lip - sh)


func _build_cowling(t: Node3D, paint: Material, paint_d: Material, black: Material) -> void:
	var f := _hood_f()
	var y0 := 0.255
	var bands := [0.355, 0.3725, 0.39, 0.4075, 0.425]
	# grijs onder de strepen, vier strepen, grijs erboven met de bolle bovenkant
	_mi(loft(stations(y0, bands[0], 6, false), f, 64, 3.2, 2.3), paint, t)
	for k in 4:
		_mi(loft([bands[k], bands[k + 1]], f, 64, 3.2, 2.3), mat(STRIPES[k], 0.4), t)
	var top_ss: Array = stations(bands[4], 0.455, 4, false)
	top_ss.append_array(stations(0.46, 0.5299, 9))
	_mi(loft(top_ss, f, 64, 3.2, 2.3, "y", [false, true]), paint, t)
	# handgreep-uitsparing achter op de kap
	_rbox(Vector3(0.1, 0.014, 0.15), 0.006, paint_d, t, Vector3(-0.34, 0.526, 0.0))
	_rbox(Vector3(0.07, 0.01, 0.11), 0.004, black, t, Vector3(-0.34, 0.530, 0.0))
	# zwarte rubber afdichtrand tussen boven- en onderkap
	var gasket := func(y: float) -> Vector3:
		var p: Vector3 = f.call(y0)
		return Vector3(p.x, p.y + 0.004, p.z + 0.004)
	_mi(loft([y0 - 0.012, y0 + 0.002], gasket, 64, 3.2, 2.3), black, t)
	# MARINER op beide zijkanten en achterop, "20"-sticker volgt op het middenstuk
	var side_z: float = (f.call(0.455) as Vector3).z + 0.003
	for zs: float in [-1.0, 1.0]:
		_label("MARINER", 96, 0.00082, Color(0.97, 0.97, 0.96), t, Vector3(-0.19, 0.447, side_z * zs), 0.0 if zs > 0.0 else PI)
	var rear_x: float = (f.call(0.44) as Vector3).x - (f.call(0.44) as Vector3).y - 0.003
	_label("MARINER", 80, 0.0007, Color(0.97, 0.97, 0.96), t, Vector3(rear_x, 0.447, 0.0), -PI * 0.5)
	# startkoord-handgreep (zwart T-stuk) voor op de kap
	_cyl(0.012, 0.012, 0.09, black, t, Vector3(0.062, 0.37, 0.05), Vector3(PI * 0.5, 0.0, 0.0), 10)
	_cyl(0.006, 0.006, 0.03, black, t, Vector3(0.052, 0.37, 0.05), Vector3(0.0, 0.0, PI * 0.5), 8)


func _build_lower(t: Node3D, paint: Material, paint_d: Material, black: Material) -> void:
	# Onderkap: loopt van de kapmaat naar het smallere middenstuk, afgerond onderaan
	var lo := func(y: float) -> Vector3:
		var k := clampf((0.25 - y) / 0.12, 0.0, 1.0)
		var e := k * k
		var sh := 0.0
		if y < 0.16:
			var tt := clampf((0.16 - y) / 0.03, 0.0, 0.98)
			sh = 0.03 * (1.0 - sqrt(1.0 - tt * tt))
		return Vector3(lerpf(-0.205, -0.19, e), lerpf(0.252, 0.17, e) - sh, lerpf(0.168, 0.105, e) - sh)
	_mi(loft(stations(0.13, 0.25, 9), lo, 56, 3.0, 2.4, "y", [true, false]), paint, t)
	# Middenstuk met "20": afgeronde rechthoek, voorkant rond
	var mid := func(y: float) -> Vector3:
		var k := clampf((0.135 - y) / 0.2, 0.0, 1.0)
		return Vector3(-0.185, lerpf(0.135, 0.125, k), lerpf(0.078, 0.07, k))
	_mi(loft(stations(-0.065, 0.135, 6, false), mid, 48, 2.2, 3.4, "y", [true, false]), paint, t)
	_mi(loft([-0.004, 0.004], func(y: float) -> Vector3: return (mid.call(y) as Vector3) + Vector3(0.0, 0.003, 0.003), 48, 2.2, 3.4), paint_d, t)
	for zs: float in [-1.0, 1.0]:
		_label("20", 110, 0.0008, Color(0.97, 0.97, 0.96), t, Vector3(-0.2, 0.075, (0.078 * 0.99 + 0.003) * zs), 0.0 if zs > 0.0 else PI)
	# Schakelhendel (REVERSE / FORWARD) en stopschakelaar aan stuurboord voor
	var lever := Node3D.new()
	lever.position = Vector3(-0.02, 0.215, 0.16)
	lever.rotation.z = -0.35
	t.add_child(lever)
	_rbox(Vector3(0.022, 0.13, 0.016), 0.006, black, lever, Vector3(0.0, 0.06, 0.0))
	_cyl(0.012, 0.012, 0.012, black, lever, Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0), 10)
	_label("REVERSE   FORWARD", 28, 0.00045, Color(0.12, 0.12, 0.12), t, Vector3(-0.03, 0.258, 0.172), 0.0)
	_rbox(Vector3(0.034, 0.026, 0.012), 0.004, black, t, Vector3(0.035, 0.205, 0.148))
	_rbox(Vector3(0.012, 0.01, 0.006), 0.002, mat(Color(0.75, 0.08, 0.06), 0.5), t, Vector3(0.035, 0.208, 0.156))
	# brandstofaansluiting aan bakboord voor
	_cyl(0.012, 0.012, 0.03, black, t, Vector3(0.03, 0.17, -0.12), Vector3(PI * 0.5, 0.0, 0.0), 10)


func _build_leg(t: Node3D, alu: Material, black: Material) -> void:
	# Staart (aandrijfas-huis): druppelvormig profiel, ronde voorkant, spitse achterkant
	var leg := func(y: float) -> Vector3:
		var k := clampf((-0.06 - y) / 0.6, 0.0, 1.0)
		return Vector3(lerpf(-0.19, -0.2, k), lerpf(0.115, 0.1, k), lerpf(0.046, 0.036, k))
	_mi(loft(stations(-0.67, -0.06, 10, false), leg, 40, 2.0, 1.45), alu, t)
	# Uitlaatkraag onder het middenstuk
	_mi(loft(stations(-0.10, -0.06, 3, false), func(y: float) -> Vector3: return (leg.call(y) as Vector3) + Vector3(0.0, 0.012, 0.01), 40, 2.0, 1.6, "y", [true, false]), alu, t)
	# Anti-ventilatieplaat
	var plate := PackedVector2Array([Vector2(-0.075, 0.0), Vector2(-0.12, 0.07), Vector2(-0.2, 0.105), Vector2(-0.33, 0.108), Vector2(-0.40, 0.09), Vector2(-0.435, 0.05), Vector2(-0.445, 0.0), Vector2(-0.435, -0.05), Vector2(-0.40, -0.09), Vector2(-0.33, -0.108), Vector2(-0.2, -0.105), Vector2(-0.12, -0.07)])
	_mi(slab(plate, 0.011, "xz"), alu, t, Vector3(0.0, -0.585, 0.0))
	# Trimvinnetje (anode) onder de plaat
	var tab := PackedVector2Array([Vector2(-0.33, 0.0), Vector2(-0.31, 0.012), Vector2(-0.40, 0.012), Vector2(-0.41, 0.0), Vector2(-0.40, -0.012), Vector2(-0.31, -0.012)])
	_mi(slab(tab, 0.008, "xz"), mat(Color(0.45, 0.46, 0.47), 0.6, 0.3), t, Vector3(0.0, -0.598, 0.0))
	# Torpedo-vormig staartstuk (tandwielkast)
	var gc := func(x: float) -> Vector3:
		var tt := clampf((-0.03 - x) / 0.31, 0.0, 1.0)
		var r := 0.0
		if tt < 0.18:
			var q := (0.18 - tt) / 0.18
			r = 0.058 * sqrt(maxf(0.0, 1.0 - q * q))
		else:
			r = 0.058 * (1.0 - 0.36 * pow((tt - 0.18) / 0.82, 1.4))
		return Vector3(-0.70, r * 1.06, r)
	_mi(loft(stations(-0.0301, -0.34, 14), gc, 40, 2.0, 2.0, "x", [true, true]), alu, t)
	# Koelwaterrooster aan beide kanten
	for zs: float in [-1.0, 1.0]:
		_rbox(Vector3(0.06, 0.032, 0.006), 0.003, black, t, Vector3(-0.15, -0.625, 0.04 * zs))
		for k in 4:
			_rbox(Vector3(0.05, 0.003, 0.003), 0.001, mat(Color(0.2, 0.2, 0.21), 0.6), t, Vector3(-0.15, -0.636 + 0.007 * float(k), 0.043 * zs))
	# Scheg onder het staartstuk
	var skeg := PackedVector2Array([Vector2(-0.12, -0.74), Vector2(-0.285, -0.742), Vector2(-0.30, -0.875), Vector2(-0.255, -0.872), Vector2(-0.19, -0.80)])
	_mi(slab(skeg, 0.014, "xy"), alu, t)
	# Bouten op de zijkant van het middenstuk/staart
	for p: Vector3 in [Vector3(-0.12, -0.33, 1), Vector3(-0.27, -0.33, 1), Vector3(-0.12, -0.33, -1), Vector3(-0.27, -0.33, -1)]:
		_cyl(0.006, 0.006, 0.006, mat(Color(0.7, 0.7, 0.72), 0.3, 0.8), t, Vector3(p.x, p.y, 0.042 * p.z), Vector3(PI * 0.5, 0.0, 0.0), 8)


func _build_prop(t: Node3D, black: Material) -> void:
	prop = Node3D.new()
	prop.position = Vector3(-0.34, -0.70, 0.0)
	t.add_child(prop)
	var hub := func(x: float) -> Vector3:
		var tt := clampf(-x / 0.1, 0.0, 1.0)
		var r := lerpf(0.038, 0.03, tt)
		if tt > 0.75:
			var q := (tt - 0.75) / 0.25
			r *= sqrt(maxf(0.0, 1.0 - q * q))
		return Vector3(0.0, r, r)
	_mi(loft(stations(0.0, -0.0999, 10), hub, 28, 2.0, 2.0, "x", [true, true]), black, prop)
	var blade := _blade_mesh(0.03, 0.128, 0.09, 0.30)
	for k in 3:
		var b := MeshInstance3D.new()
		b.mesh = blade
		b.material_override = black
		b.position = Vector3(-0.045, 0.0, 0.0)
		b.rotation.x = float(k) * TAU / 3.0
		prop.add_child(b)


## Eén schroefblad langs +Y: koorde elliptisch, spoedhoek atan(spoed / (2 pi r)), dun profiel.
func _blade_mesh(r0: float, r1: float, chord: float, pitch: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nr := 9; var nc := 9
	var grid: Array = []
	for side: float in [1.0, -1.0]:
		var rows: Array = []
		for i in nr:
			var s := float(i) / float(nr - 1)
			var r := lerpf(r0, r1, s)
			var c := chord * (0.55 + 0.45 * sin(s * PI * 0.85 + 0.25)) * (1.0 - 0.75 * pow(s, 4.0))
			var phi := atan(pitch / (TAU * r))
			var th := lerpf(0.007, 0.002, s)
			var row := PackedVector3Array()
			for j in nc:
				var k := float(j) / float(nc - 1) * 2.0 - 1.0
				var a := k * c * 0.5
				var thick := th * (1.0 - k * k) * side
				var skew := 0.012 * s * s
				row.append(Vector3(a * sin(phi) + thick * cos(phi) - skew, r, a * cos(phi) - thick * sin(phi) + skew * 0.5))
			rows.append(row)
		grid.append(rows)
	for g in 2:
		var rows: Array = grid[g]
		for i in nr - 1:
			for j in nc - 1:
				var p00: Vector3 = rows[i][j]; var p01: Vector3 = rows[i][j + 1]
				var p10: Vector3 = rows[i + 1][j]; var p11: Vector3 = rows[i + 1][j + 1]
				if g == 0:
					for q in [p00, p10, p11, p00, p11, p01]: st.add_vertex(q)
				else:
					for q in [p00, p11, p10, p00, p01, p11]: st.add_vertex(q)
	st.generate_normals()
	return st.commit()


func _build_swivel(t: Node3D, paint_d: Material, alu: Material, black: Material) -> void:
	# Zwenkbeugel + stuurbuis tussen de motor en de spiegelklem (draait mee met sturen)
	_cyl(0.026, 0.026, 0.2, paint_d, t, Vector3(0.05, 0.08, 0.0))
	_rbox(Vector3(0.07, 0.05, 0.1), 0.012, paint_d, t, Vector3(0.03, 0.19, 0.0))
	_rbox(Vector3(0.06, 0.04, 0.09), 0.01, paint_d, t, Vector3(0.0, -0.03, 0.0))
	# onderste steun naar de staart (rubber blok)
	_rbox(Vector3(0.06, 0.035, 0.05), 0.01, black, t, Vector3(-0.04, -0.05, 0.0))


func _build_tiller(t: Node3D, paint: Material, black: Material) -> void:
	# Helmstok: schuin naar voren en naar bakboord, taps toelopend, zwart geribbeld draaigas.
	var arm_root := Node3D.new()
	arm_root.position = Vector3(0.02, 0.22, -0.02)
	arm_root.rotation.y = 0.32
	t.add_child(arm_root)
	_rbox(Vector3(0.09, 0.06, 0.07), 0.02, paint, arm_root, Vector3(0.02, 0.0, 0.0))
	var arm := func(x: float) -> Vector3:
		var k := clampf(x / 0.48, 0.0, 1.0)
		return Vector3(0.12 * k * k * 0.5, lerpf(0.026, 0.02, k), lerpf(0.024, 0.019, k))
	var am := _mi(loft(stations(0.03, 0.48, 8, false), arm, 20, 2.4, 2.4, "x"), paint, arm_root)
	am.name = "Helmstok"
	# draaigas: zwarte rubber met ribbels en een eindkap
	var grip := func(x: float) -> Vector3:
		var rib := 0.0015 * (0.5 + 0.5 * cos((x - 0.48) * TAU / 0.012))
		var k := clampf((x - 0.48) / 0.15, 0.0, 1.0)
		var r := 0.024 + rib
		if k > 0.9:
			var q := (k - 0.9) / 0.1
			r *= sqrt(maxf(0.0, 1.0 - q * q * 0.85))
		return Vector3(0.06, r, r)
	var ss: Array = []
	for i in 61:
		ss.append(0.48 + 0.15 * float(i) / 60.0)
	_mi(loft(ss, grip, 18, 2.0, 2.0, "x", [true, true]), black, arm_root)
	_cyl(0.028, 0.028, 0.012, mat(Color(0.25, 0.25, 0.26), 0.5), arm_root, Vector3(0.478, 0.06, 0.0), Vector3(0.0, 0.0, PI * 0.5), 16)
	tiller_grip = Node3D.new()
	tiller_grip.position = Vector3(0.56, 0.07, 0.0)
	arm_root.add_child(tiller_grip)
