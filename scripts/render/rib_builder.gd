class_name RibBuilder
extends RefCounted
## 3D-model van de RIB-tender van Maasgroep 18 (2,5 m), naar foto's:
##   * tubes donkerblauw met lichtgrijze schuine banen, de boeg helemaal lichtgrijs
##   * dun geel lijntje boven een grijze geribbelde schuurlijst
##   * witte handgrepen, lichtgrijze draagbanden, riemhouders, ventielen, geel V-logo
##   * lichtgrijze polyester vloer met antislip-panelen, boeglocker met scharniertjes, witte spiegel
##   * rode tank met zwarte brandstofslang
##   * grijze Mariner buitenboordmotor met rood-oranje strepen, helmstok met draaigas
## Assen zoals RibPhysics: +X = boeg, +Y = omhoog, +Z = stuurboord; oorsprong = zwaartepunt.

const TUBE_R := 0.22
const TUBE_Z := 0.53
const TUBE_Y := 0.12
const STERN_X := -1.17          # tube-uiteinden (kegels) steken achter de spiegel uit
const TRANSOM_X := -0.95
const BOW_CX := 0.92             # middelpunt van de boegboog
const DECK_Y := 0.12

const NAVY := Color(0.13, 0.16, 0.33)
const LIGHT := Color(0.88, 0.89, 0.9)
const STRAKE := Color(0.55, 0.57, 0.6)
const YELLOW := Color(0.97, 0.78, 0.06)

var root: Node3D
var motor_pivot: Node3D          # draait mee met het stuur (rond Y)
var motor_tilt: Node3D           # trim van de motor (rond Z)
var prop: Node3D
var tiller_grip: Node3D
var _mats := {}
var _path: Array = []
var _path_s: Array = []          # afstand vanaf het dichtstbijzijnde tube-uiteinde


func build() -> Node3D:
	root = Node3D.new()
	root.name = "RibTender"
	_build_path()
	_build_tubes()
	_build_hull()
	_build_floor()
	_build_fittings()
	_build_tank()
	_build_motor()
	return root


## Alleen de Mariner-buitenboordmotor (voor op de motorbok in de groene loods).
## De oorsprong ligt op de spiegelklem; de motor hangt in -X.
func build_motor_only() -> Node3D:
	root = Node3D.new()
	root.name = "MarinerMotor"
	_build_motor()
	root.position = Vector3.ZERO
	return root


# ================================================================== tubes
func _build_path() -> void:
	_path.clear()
	var straight := 90
	for i in straight + 1:
		var x := lerpf(STERN_X, BOW_CX, float(i) / straight)
		_path.append(Vector3(x, _tube_y(x), TUBE_Z))
	var arc := 40
	for i in range(1, arc):
		var a := PI * 0.5 - PI * float(i) / arc
		var x := BOW_CX + cos(a) * TUBE_Z * 0.95
		_path.append(Vector3(x, _tube_y(x), sin(a) * TUBE_Z))
	for i in straight + 1:
		var x := lerpf(BOW_CX, STERN_X, float(i) / straight)
		_path.append(Vector3(x, _tube_y(x), -TUBE_Z))
	var s := [0.0]
	for i in range(1, _path.size()):
		s.append(float(s[i - 1]) + (_path[i] as Vector3).distance_to(_path[i - 1]))
	var total: float = s[s.size() - 1]
	_path_s.clear()
	for v in s:
		_path_s.append(minf(float(v), total - float(v)))


func _tube_y(x: float) -> float:
	var f := clampf((x - 0.15) / (BOW_CX + TUBE_Z - 0.15), 0.0, 1.0)
	return TUBE_Y + 0.2 * f * f


## kleurpatroon: blauw, schuine lichtgrijze baan, blauw, lichtgrijze boeg
func _tube_col(ds: float, a: float) -> Color:
	var e := ds + 0.2 * sin(a)
	if (e > 0.62 and e < 0.92) or e > 1.42:
		return LIGHT
	return NAVY


func _build_tubes() -> void:
	# tube in twee delen (blauw en lichtgrijs) met scherpe randen tussen de banen
	var parts := _sweep_split(TUBE_R, 44)
	_mi(parts[0], _mat(NAVY, 0.45))
	_mi(parts[1], _mat(LIGHT, 0.5))
	# dun geel lijntje + geribbelde grijze schuurlijst onderlangs
	_mi(_sweep(TUBE_R + 0.004, -0.42, -0.34, 1), _mat(YELLOW, 0.4))
	_mi(_sweep(TUBE_R + 0.006, -1.0, -0.44, 4), _mat(STRAKE, 0.6))
	for k in 3:
		var a := -0.52 - 0.17 * float(k)
		_mi(_sweep(TUBE_R + 0.016, a - 0.035, a + 0.035, 2), _mat(STRAKE.lightened(0.12), 0.55))
	# kegelvormige uiteinden achter (blauw)
	for zs in [-1.0, 1.0]:
		var c := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = TUBE_R * 0.55; cm.bottom_radius = TUBE_R; cm.height = 0.12
		cm.radial_segments = 20
		c.mesh = cm
		c.material_override = _mat(NAVY, 0.5)
		c.rotation.z = PI * 0.5
		c.position = Vector3(STERN_X - 0.06, TUBE_Y, TUBE_Z * zs)
		root.add_child(c)
		var cap := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = TUBE_R * 0.55; sm.height = TUBE_R * 1.1
		cap.mesh = sm
		cap.material_override = _mat(NAVY, 0.5)
		cap.position = Vector3(STERN_X - 0.12, TUBE_Y, TUBE_Z * zs)
		cap.scale = Vector3(0.5, 1.0, 1.0)
		root.add_child(cap)


## assenstelsel op het tube-oppervlak: i = padindex, a = hoek (0 = buitenkant, + = omhoog).
## lokale X = langs de tube, Y = uit het oppervlak, Z = dwars.
func _tube_frame(i: int, a: float, lift: float = 0.0) -> Transform3D:
	var p: Vector3 = _path[i]
	var tn: Vector3 = (_path[mini(i + 1, _path.size() - 1)] - _path[maxi(i - 1, 0)]).normalized()
	var s := tn.cross(Vector3.UP).normalized()
	var u := s.cross(tn).normalized()
	var n := s * cos(a) + u * sin(a)
	return Transform3D(Basis(tn, n, tn.cross(n)), p + n * (TUBE_R + lift))


func _on_tube(i: int, a: float, size: Vector3, mat: Material, lift: float = 0.0) -> MeshInstance3D:
	var mi := _box(size, Vector3.ZERO, mat)
	mi.transform = _tube_frame(i, a, lift + size.y * 0.5)
	return mi


## padindex dichtst bij x op stuurboord (zs = 1) of bakboord (zs = -1)
func _idx(x: float, zs: float) -> int:
	var best := 0
	var bd := 1e9
	for i in _path.size():
		var p: Vector3 = _path[i]
		if signf(p.z) != signf(zs):
			continue
		var d := absf(p.x - x)
		if d < bd:
			bd = d; best = i
	return best


# ================================================================== romp, vloer, spiegel
func _build_hull() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 14
	var secs: Array = []
	for i in n + 1:
		var fx := float(i) / n
		var x := lerpf(TRANSOM_X, BOW_CX + 0.42, fx)
		var hf := clampf((x - TRANSOM_X) / 2.5, 0.0, 1.0)
		var narrow := 1.0 if hf < 0.62 else lerpf(1.0, 0.1, (hf - 0.62) / 0.38)
		var rocker := 0.0 if hf < 0.6 else 0.3 * pow((hf - 0.6) / 0.4, 1.6)
		var hb := 0.47 * narrow
		var yk := -0.18 + rocker
		var yc := yk + hb * tan(RibPhysics.DEADRISE)
		secs.append([Vector3(x, DECK_Y - 0.02, -hb), Vector3(x, yc, -hb), Vector3(x, yk, 0.0), Vector3(x, yc, hb), Vector3(x, DECK_Y - 0.02, hb)])
	for i in n:
		for k in 4:
			for v in [secs[i][k], secs[i + 1][k], secs[i + 1][k + 1], secs[i][k], secs[i + 1][k + 1], secs[i][k + 1]]:
				st.add_vertex(v)
	var s0: Array = secs[0]
	for tri in [[0, 2, 1], [0, 4, 2], [2, 4, 3]]:
		for k in tri:
			st.add_vertex(s0[k])
	st.generate_normals()
	_mi(st.commit(), _mat(Color(0.82, 0.83, 0.84), 0.35))
	# witte spiegel met motorplank en hoekknieën
	var white := _mat(Color(0.93, 0.93, 0.92), 0.4)
	_box(Vector3(0.05, 0.44, 0.98), Vector3(TRANSOM_X, 0.14, 0.0), white)
	_box(Vector3(0.07, 0.12, 0.34), Vector3(TRANSOM_X + 0.005, 0.33, 0.0), _mat(Color(0.75, 0.75, 0.74), 0.6))
	for zs in [-1.0, 1.0]:
		_box(Vector3(0.22, 0.2, 0.03), Vector3(TRANSOM_X + 0.1, 0.22, 0.3 * zs), white)
	# afvoerplug (rood vierkantje) op de spiegel
	_box(Vector3(0.012, 0.06, 0.06), Vector3(TRANSOM_X + 0.03, 0.19, 0.36), _mat(Color(0.6, 0.2, 0.2), 0.7))


func _build_floor() -> void:
	var floor_c := _mat(Color(0.86, 0.87, 0.87), 0.45)
	var grip := _mat(Color(0.55, 0.57, 0.6), 0.95)
	var white := _mat(Color(0.95, 0.95, 0.95), 0.5)
	_box(Vector3(1.55, 0.03, 0.66), Vector3(-0.17, DECK_Y, 0.0), floor_c)
	# antislip: groot middenpaneel + twee stroken, met witte randen ertussen
	_box(Vector3(0.62, 0.006, 0.4), Vector3(-0.5, DECK_Y + 0.017, 0.0), grip)
	for zs in [-1.0, 1.0]:
		_box(Vector3(0.95, 0.006, 0.09), Vector3(-0.3, DECK_Y + 0.017, 0.26 * zs), grip)
	_box(Vector3(0.5, 0.006, 0.24), Vector3(0.2, DECK_Y + 0.017, 0.0), grip)
	# boeglocker: verhoogd met luik, scharniertjes en slotje
	_box(Vector3(0.62, 0.12, 0.6), Vector3(0.68, DECK_Y + 0.06, 0.0), floor_c)
	_box(Vector3(0.5, 0.006, 0.46), Vector3(0.68, DECK_Y + 0.123, 0.0), grip)
	_box(Vector3(0.02, 0.01, 0.5), Vector3(0.41, DECK_Y + 0.125, 0.0), white)
	for zz in [-0.14, 0.14]:
		_box(Vector3(0.05, 0.012, 0.06), Vector3(0.41, DECK_Y + 0.128, zz), white)
	_box(Vector3(0.04, 0.012, 0.025), Vector3(0.94, DECK_Y + 0.128, 0.0), _mat(Color(0.7, 0.7, 0.72), 0.3))


# ================================================================== beslag op de tubes
func _build_fittings() -> void:
	var white := _mat(Color(0.95, 0.95, 0.94), 0.45)
	var strap := _mat(Color(0.78, 0.79, 0.8), 0.6)
	var dark := _mat(Color(0.2, 0.2, 0.22), 0.6)
	for zs in [-1.0, 1.0]:
		# witte handgrepen opzij (achter en voor), met donkere ondergrond
		for x in [-0.82, 0.55]:
			var i := _idx(x, zs)
			_on_tube(i, -0.05, Vector3(0.3, 0.012, 0.11), dark)
			_on_tube(i, -0.05, Vector3(0.26, 0.05, 0.07), white, 0.012)
		# lichtgrijze draagbanden bovenop
		for x in [-0.35, 0.25]:
			_on_tube(_idx(x, zs), 1.35, Vector3(0.24, 0.025, 0.06), strap)
		# riemhouder (wit, met pin) en riemklem
		var oi := _idx(-0.05, zs)
		_on_tube(oi, 1.15, Vector3(0.16, 0.05, 0.08), white)
		_on_tube(oi, 1.15, Vector3(0.02, 0.1, 0.02), _mat(Color(0.8, 0.8, 0.82), 0.25), 0.05)
		_on_tube(_idx(-0.62, zs), 1.2, Vector3(0.42, 0.015, 0.05), strap)
		# ventielen aan de binnenkant
		for x in [0.05, 0.62]:
			var vt := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.032; cm.bottom_radius = 0.035; cm.height = 0.02
			vt.mesh = cm
			vt.material_override = _mat(Color(0.7, 0.7, 0.72), 0.4)
			vt.transform = _tube_frame(_idx(x, zs), PI - 0.5, 0.01)
			root.add_child(vt)
		# geel V-logo en wit haakje op het blauw achterin
		var li := _idx(-0.48, zs)
		for side in [-1.0, 1.0]:
			var vb := _on_tube(li, 0.05, Vector3(0.12, 0.004, 0.028), _mat(YELLOW, 0.4), 0.001)
			vb.transform = vb.transform * Transform3D(Basis(Vector3.UP, 0.42 * side), Vector3(0.03 * side, 0.0, 0.0))
		_on_tube(_idx(-0.3, zs), 0.25, Vector3(0.05, 0.03, 0.05), white)
	# boeg: handgreep voorop, blauwe vlakjes met handgreepjes bovenop, sleepoog
	var tip := _path.size() / 2
	_on_tube(tip, -0.15, Vector3(0.26, 0.05, 0.07), white, 0.012)
	for side in [-1, 1]:
		_on_tube(tip + side * 9, 1.25, Vector3(0.2, 0.004, 0.16), _mat(NAVY, 0.5), 0.0)
		_on_tube(tip + side * 9, 1.25, Vector3(0.12, 0.03, 0.035), strap, 0.004)
	# voorlijn: bruin touw door de handgrepen
	var rope := _mat(Color(0.5, 0.4, 0.28), 0.9)
	var ra := _tube_frame(_idx(0.55, 1.0), -0.05, 0.04).origin
	var rb := _tube_frame(tip, -0.15, 0.04).origin
	var rc := _tube_frame(_idx(0.55, -1.0), -0.05, 0.04).origin
	_rod(ra, rb, 0.007, rope)
	_rod(rb, rc, 0.007, rope)


## dun staafje/touw van a naar b
func _rod(a: Vector3, b: Vector3, r: float, mat: Material, parent: Node3D = null) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r; cm.bottom_radius = r; cm.height = a.distance_to(b)
	cm.radial_segments = 6
	mi.mesh = cm
	mi.material_override = mat
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	(parent if parent != null else root).add_child(mi)


# ================================================================== tank
func _build_tank() -> void:
	var red := _mat(Color(0.86, 0.12, 0.08), 0.45)
	var black := _mat(Color(0.05, 0.05, 0.05), 0.5)
	var tp := Vector3(-0.66, DECK_Y + 0.13, 0.12)
	_box(Vector3(0.38, 0.22, 0.25), tp, red)
	_box(Vector3(0.34, 0.03, 0.21), tp + Vector3(0.0, 0.12, 0.0), red)
	_box(Vector3(0.05, 0.05, 0.16), tp + Vector3(0.21, 0.04, 0.0), red)    # handvat
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.032; cm.bottom_radius = 0.035; cm.height = 0.035
	cap.mesh = cm
	cap.material_override = black
	cap.position = tp + Vector3(-0.09, 0.15, 0.06)
	root.add_child(cap)
	_box(Vector3(0.035, 0.03, 0.035), tp + Vector3(-0.09, 0.145, -0.06), black)   # aansluiting
	# brandstofslang naar de motor
	var hose := _mat(Color(0.1, 0.1, 0.11), 0.6)
	var pts := [tp + Vector3(-0.09, 0.16, -0.06), tp + Vector3(-0.2, 0.12, -0.12), Vector3(TRANSOM_X + 0.08, 0.3, -0.06), Vector3(TRANSOM_X - 0.02, 0.4, -0.08)]
	for i in pts.size() - 1:
		_rod(pts[i], pts[i + 1], 0.009, hose)


# ================================================================== Mariner buitenboordmotor
func _build_motor() -> void:
	var grey := _mat(Color(0.47, 0.49, 0.52), 0.45)
	var grey2 := _mat(Color(0.56, 0.58, 0.61), 0.4)        # aluminium poot
	var dgrey := _mat(Color(0.32, 0.33, 0.35), 0.5)
	var black := _mat(Color(0.04, 0.04, 0.045), 0.45)
	# spiegelklem (vast aan de boot) met twee T-schroeven
	_box(Vector3(0.1, 0.24, 0.22), Vector3(TRANSOM_X - 0.06, 0.28, 0.0), dgrey)
	for zz in [-0.07, 0.07]:
		_box(Vector3(0.02, 0.02, 0.09), Vector3(TRANSOM_X + 0.06, 0.3, zz), black)
	motor_pivot = Node3D.new()
	motor_pivot.position = Vector3(TRANSOM_X - 0.1, 0.30, 0.0)
	root.add_child(motor_pivot)
	motor_tilt = Node3D.new()
	motor_pivot.add_child(motor_tilt)
	var t := motor_tilt
	# bovenkap: grijs, iets schuin aflopende bovenkant, ronde voorkant
	_box(Vector3(0.46, 0.24, 0.32), Vector3(-0.2, 0.33, 0.0), grey, t)
	var top := _box(Vector3(0.44, 0.07, 0.3), Vector3(-0.21, 0.47, 0.0), grey, t)
	top.rotation.z = -0.07
	var nose := MeshInstance3D.new()
	var nc := CylinderMesh.new()
	nc.top_radius = 0.16; nc.bottom_radius = 0.16; nc.height = 0.24
	nose.mesh = nc
	nose.material_override = grey
	nose.position = Vector3(-0.02, 0.33, 0.0)
	nose.scale = Vector3(0.35, 1.0, 1.0)
	t.add_child(nose)
	# rood-oranje streepjes rondom (donkerrood, rood, oranje, lichtoranje)
	var cols := [Color(0.45, 0.07, 0.08), Color(0.82, 0.12, 0.1), Color(0.95, 0.38, 0.08), Color(0.98, 0.6, 0.16)]
	for k in 4:
		_box(Vector3(0.468, 0.017, 0.326), Vector3(-0.2, 0.355 - 0.019 * float(k), 0.0), _mat(cols[k], 0.4), t)
	# afdekrand (zwart rubber) tussen boven- en onderkap
	_box(Vector3(0.47, 0.018, 0.33), Vector3(-0.2, 0.215, 0.0), black, t)
	for zs in [-1.0, 1.0]:
		var lb := _label("MARINER", 72, 0.00105, Color(0.97, 0.97, 0.97))
		lb.position = Vector3(-0.21, 0.395, 0.162 * zs)
		lb.rotation.y = 0.0 if zs > 0.0 else PI
		t.add_child(lb)
		var n := _label("20", 80, 0.0011, Color(0.97, 0.97, 0.97))
		n.position = Vector3(-0.16, 0.12, 0.122 * zs)
		n.rotation.y = lb.rotation.y
		t.add_child(n)
		# schakelhendel + stopschakelaar op de zijkant
		var sh := _box(Vector3(0.025, 0.12, 0.02), Vector3(-0.05, 0.27, 0.17 * zs), black, t)
		sh.rotation.z = 0.25
		_box(Vector3(0.04, 0.03, 0.012), Vector3(0.0, 0.245, 0.166 * zs), dgrey, t)
	var back := _label("MARINER", 64, 0.0009, Color(0.97, 0.97, 0.97))
	back.position = Vector3(-0.435, 0.40, 0.0)
	back.rotation.y = -PI * 0.5
	t.add_child(back)
	# onderkap met het "20"-vlak, middenstuk met zwenkas
	_box(Vector3(0.3, 0.16, 0.24), Vector3(-0.17, 0.13, 0.0), grey, t)
	_box(Vector3(0.12, 0.3, 0.12), Vector3(-0.02, 0.06, 0.0), dgrey, t)
	# uitlaathuis + poot
	_box(Vector3(0.22, 0.14, 0.13), Vector3(-0.17, -0.02, 0.0), grey2, t)
	_box(Vector3(0.15, 0.5, 0.08), Vector3(-0.17, -0.33, 0.0), grey2, t)
	_box(Vector3(0.08, 0.08, 0.1), Vector3(-0.06, -0.12, 0.0), grey2, t)
	# anti-ventilatieplaat, staartstuk, koelwaterrooster, scheg, trimvinnetje
	_box(Vector3(0.36, 0.014, 0.22), Vector3(-0.2, -0.6, 0.0), grey2, t)
	var gc := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.055; cm.height = 0.38
	gc.mesh = cm
	gc.material_override = grey2
	gc.position = Vector3(-0.17, -0.72, 0.0)
	gc.rotation.z = PI * 0.5
	t.add_child(gc)
	for zs in [-1.0, 1.0]:
		_box(Vector3(0.06, 0.035, 0.006), Vector3(-0.12, -0.68, 0.058 * zs), black, t)
	var sk := _box(Vector3(0.16, 0.14, 0.016), Vector3(-0.13, -0.82, 0.0), grey2, t)
	sk.rotation.z = 0.25
	var tab := _box(Vector3(0.08, 0.012, 0.03), Vector3(-0.34, -0.61, 0.0), grey2, t)
	tab.rotation.z = 0.1
	# zwarte drieblads schroef
	prop = Node3D.new()
	prop.position = Vector3(-0.38, -0.72, 0.0)
	t.add_child(prop)
	var hub := MeshInstance3D.new()
	var hc := CylinderMesh.new()
	hc.top_radius = 0.035; hc.bottom_radius = 0.045; hc.height = 0.08
	hub.mesh = hc
	hub.material_override = black
	hub.rotation.z = PI * 0.5
	prop.add_child(hub)
	for k in 3:
		var ang := float(k) * TAU / 3.0
		var bl := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.012, 0.13, 0.085)
		bl.mesh = bm
		bl.material_override = black
		bl.transform = Transform3D(Basis(Vector3.RIGHT, ang) * Basis(Vector3.UP, 0.45), Basis(Vector3.RIGHT, ang) * Vector3(0.0, 0.09, 0.0))
		prop.add_child(bl)
	# helmstok: schuin naar voren en naar bakboord, met zwart draaigas
	var arm_root := Node3D.new()
	arm_root.position = Vector3(0.02, 0.22, -0.02)
	arm_root.rotation.y = 0.32
	t.add_child(arm_root)
	_rod(Vector3(0.0, 0.0, 0.0), Vector3(0.5, 0.06, 0.0), 0.023, grey, arm_root)
	_rod(Vector3(0.49, 0.06, 0.0), Vector3(0.62, 0.075, 0.0), 0.025, black, arm_root)
	tiller_grip = Node3D.new()
	tiller_grip.position = Vector3(0.56, 0.07, 0.0)
	arm_root.add_child(tiller_grip)


## motor volgt stuur, trim en toerental
func pose(steer_ang: float, trim_ang: float, rpm: float, dt: float) -> void:
	motor_pivot.rotation.y = steer_ang
	motor_tilt.rotation.z = trim_ang
	prop.rotation.x += rpm / 60.0 * TAU * dt * 0.25   # (gestroboscopeerd, anders is het een waas)


# ================================================================== helpers
## buis langs het tube-pad; a0..a1 = deel van de omtrek (0 = buitenkant horizontaal, + = omhoog)
## hele tube-omtrek, per vlakje naar kleur verdeeld: [blauw, lichtgrijs]
func _sweep_split(r: float, seg: int) -> Array:
	var sts := [SurfaceTool.new(), SurfaceTool.new()]
	for st: SurfaceTool in sts:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := _rings(r, -PI, PI, seg)
	for i in rings.size() - 1:
		var ds := (float(_path_s[i]) + float(_path_s[i + 1])) * 0.5
		for k in seg:
			var a := lerpf(-PI, PI, (float(k) + 0.5) / seg)
			var st: SurfaceTool = sts[1] if _tube_col(ds, a) == LIGHT else sts[0]
			var q := [rings[i][k], rings[i + 1][k], rings[i + 1][k + 1], rings[i][k + 1]]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_normal(q[idx][1])
				st.add_vertex(q[idx][0])
	return [sts[0].commit(), sts[1].commit()]


func _rings(r: float, a0: float, a1: float, seg: int) -> Array:
	var rings: Array = []
	for i in _path.size():
		var p: Vector3 = _path[i]
		var tn: Vector3 = (_path[mini(i + 1, _path.size() - 1)] - _path[maxi(i - 1, 0)]).normalized()
		var s := tn.cross(Vector3.UP).normalized()
		var u := s.cross(tn).normalized()
		var ring: Array = []
		for k in seg + 1:
			var a := lerpf(a0, a1, float(k) / seg)
			var n := s * cos(a) + u * sin(a)
			ring.append([p + n * r, n])
		rings.append(ring)
	return rings


func _sweep(r: float, a0: float, a1: float, seg: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := _rings(r, a0, a1, seg)
	for i in rings.size() - 1:
		for k in seg:
			var q := [rings[i][k], rings[i + 1][k], rings[i + 1][k + 1], rings[i][k + 1]]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_normal(q[idx][1])
				st.add_vertex(q[idx][0])
	return st.commit()


func _label(txt: String, size: int, px: float, col: Color) -> Label3D:
	var lb := Label3D.new()
	lb.text = txt
	lb.font_size = size
	lb.pixel_size = px
	lb.outline_size = 0
	lb.modulate = col
	lb.double_sided = false
	return lb


func _mi(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	root.add_child(mi)
	return mi


func _box(size: Vector3, p: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = p
	(parent if parent != null else root).add_child(mi)
	return mi


func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var key := "%s_%.2f" % [c.to_html(), rough]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m
