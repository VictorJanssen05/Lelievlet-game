class_name RibBuilder
extends RefCounted
## 3D-model van de RIB-tender van Maasgroep 18 (2,5 m), naar foto's:
##   * tubes donkerblauw met lichtgrijze schuine banen, de boeg helemaal lichtgrijs
##   * dun geel lijntje boven een grijze geribbelde schuurlijst
##   * witte handgrepen, lichtgrijze draagbanden, riemhouders, ventielen, geel V-logo
##   * lichtgrijze polyester vloer met antislip-panelen, boeglocker met scharniertjes, witte spiegel
##   * rode tank met zwarte brandstofslang
##   * zwarte buitenboordmotor met helmstok en draaigas (scripts/render/buitenboordmotor.gd)
## Assen zoals RibPhysics: +X = boeg, +Y = omhoog, +Z = stuurboord; oorsprong = zwaartepunt.

const TUBE_R := 0.22
const TUBE_Z := 0.53
const TUBE_Y := 0.12
const STERN_X := -1.34          # punt van de tube-uiteinden (kegels), die steken achter de spiegel uit
const KEGEL := 0.26              # m, over deze lengte loopt de tube naar achteren taps toe
const TRANSOM_X := -0.95
const SPIEGEL_Y := 0.35          # bovenkant van de spiegel, waar de motor op hangt
const BOW_CX := 0.60             # hier begint de tube naar binnen te lopen
const BOW_X := 1.42              # hart van de tube voorop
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
	_voeg_samen()
	return root


## Alleen de buitenboordmotor (voor op de motorbok in de groene loods).
## De oorsprong ligt op de spiegelklem; de motor hangt in -X.
func build_motor_only() -> Node3D:
	root = Node3D.new()
	root.name = "RibMotor"
	_build_motor()
	root.position = Vector3.ZERO
	return root


# ================================================================== tubes
func _build_path() -> void:
	_path.clear()
	var half: Array = []             # stuurboord, van achter naar de boegpunt
	for i in 14:                     # fijn langs het bolle uiteinde
		half.append(Vector3(STERN_X + 0.06 * (1.0 - cos(PI * 0.5 * float(i) / 14.0)), 0.0, TUBE_Z))
	for i in 60:
		half.append(Vector3(lerpf(STERN_X + 0.06, BOW_CX, float(i) / 60.0), 0.0, TUBE_Z))
	for i in 41:
		var a := PI * 0.5 * float(i) / 40.0
		half.append(Vector3(BOW_CX + (BOW_X - BOW_CX) * pow(sin(a), 0.94), 0.0, TUBE_Z * pow(cos(a), 0.94) if i < 40 else 0.0))
	for p: Vector3 in half:
		_path.append(Vector3(p.x, _tube_y(p.x), p.z))
	for i in range(half.size() - 2, -1, -1):
		var p: Vector3 = half[i]
		_path.append(Vector3(p.x, _tube_y(p.x), -p.z))
	var s := [0.0]
	for i in range(1, _path.size()):
		s.append(float(s[i - 1]) + (_path[i] as Vector3).distance_to(_path[i - 1]))
	var total: float = s[s.size() - 1]
	_path_s.clear()
	for v in s:
		_path_s.append(minf(float(v), total - float(v)))


func _tube_y(x: float) -> float:
	var f := clampf((x - 0.1) / (BOW_X - 0.1), 0.0, 1.0)
	return TUBE_Y + 0.2 * f * f


## straal van de tube op s meter van het uiteinde: bolle punt, kegel, dan de volle maat
func _tube_r(s: float) -> float:
	var punt := TUBE_R * 0.5
	if s < 0.06:
		return maxf(punt * sqrt(maxf(0.0, 1.0 - pow(1.0 - s / 0.06, 2.0))), 0.001)
	return lerpf(punt, TUBE_R, sin(clampf((s - 0.06) / KEGEL, 0.0, 1.0) * PI * 0.5))


## halve breedte van de vloer op hoogte y: tot net onder de tube
func _binnenkant(x: float, y: float, onder: float) -> float:
	var z := TUBE_Z
	if x > BOW_CX:
		z = TUBE_Z * pow(maxf(0.0, 1.0 - pow((x - BOW_CX) / (BOW_X - BOW_CX), 2.13)), 0.47)
	var dy := absf(_tube_y(x) - y)
	return maxf(z - sqrt(maxf(0.0, TUBE_R * TUBE_R - dy * dy)) + onder, 0.0)


enum Afwerking { DOEK, GELCOAT, PROFIEL, RUBBER, KUNSTSTOF }


func _oppervlak(c: Color, r: float, soort: Afwerking) -> ShaderMaterial:
	var sleutel := "%s_%s_%s" % [c.to_html(), r, soort]
	if not _mats.has(sleutel):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/rib.gdshader")
		m.set_shader_parameter("tint", c)
		m.set_shader_parameter("bow_color", LIGHT)
		m.set_shader_parameter("dry_roughness", r)
		m.set_shader_parameter("finish", soort)
		_mats[sleutel] = m
	return _mats[sleutel]


func _build_tubes() -> void:
	_mi(_sweep(0.0, -PI, PI, 44), _oppervlak(NAVY, 0.48, Afwerking.DOEK))
	# dun geel lijntje + geribbelde grijze schuurlijst onderlangs
	var n := _path.size() - 1
	var b := 22                      # de lijst begint waar de kegel bijna op maat is
	_mi(_sweep(0.004, -0.40, -0.33, 1, b, n - b), _mat(YELLOW, 0.4))
	_mi(_sweep(0.008, -1.0, -0.43, 5, b, n - b), _oppervlak(STRAKE, 0.64, Afwerking.RUBBER))
	for k in 3:
		var a := -0.53 - 0.18 * float(k)
		_mi(_sweep(0.018, a - 0.04, a + 0.04, 2, b, n - b), _oppervlak(STRAKE.lightened(0.12), 0.55, Afwerking.RUBBER))


## assenstelsel op het tube-oppervlak: i = padindex, a = hoek (0 = buitenkant, + = omhoog).
## lokale X = langs de tube, Y = uit het oppervlak, Z = dwars.
func _tube_frame(i: int, a: float, lift: float = 0.0) -> Transform3D:
	var p: Vector3 = _path[i]
	var tn: Vector3 = (_path[mini(i + 1, _path.size() - 1)] - _path[maxi(i - 1, 0)]).normalized()
	var s := tn.cross(Vector3.UP).normalized()
	var u := s.cross(tn).normalized()
	var n := s * cos(a) + u * sin(a)
	return Transform3D(Basis(tn, n, tn.cross(n)), p + n * (TUBE_R + lift))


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
	var n := 24
	var secs: Array = []
	for i in n + 1:
		var fx := float(i) / n
		var x := lerpf(TRANSOM_X, BOW_X - 0.1, fx)
		var hf := clampf((x - TRANSOM_X) / 2.5, 0.0, 1.0)
		var rocker := 0.0 if hf < 0.55 else 0.30 * pow((hf - 0.55) / 0.45, 1.8)
		var hb := minf(0.47, _binnenkant(x, _tube_y(x), 0.17))
		var yk := -0.18 + rocker
		var yc := minf(yk + hb * tan(RibPhysics.DEADRISE), DECK_Y - 0.02)
		secs.append([Vector3(x, DECK_Y - 0.02, -hb), Vector3(x, yc, -hb), Vector3(x, yk, 0.0), Vector3(x, yc, hb), Vector3(x, DECK_Y - 0.02, hb)])
	for i in n:
		for k in 4:
			for v in [secs[i][k], secs[i + 1][k], secs[i + 1][k + 1], secs[i][k], secs[i + 1][k + 1], secs[i][k + 1]]:
				st.add_vertex(v)
	st.generate_normals()
	_mi(st.commit(), _oppervlak(Color(0.82, 0.83, 0.84), 0.28, Afwerking.GELCOAT))
	# witte spiegel: V onderaan, afgeronde schouders en een hoger midden voor de motor
	var white := _oppervlak(Color(0.93, 0.93, 0.92), 0.32, Afwerking.GELCOAT)
	var sp := _rond(PackedVector2Array([Vector2(0.0, -0.18), Vector2(0.44, -0.06), Vector2(0.44, 0.26), Vector2(0.24, 0.27), Vector2(0.19, SPIEGEL_Y),
		Vector2(-0.19, SPIEGEL_Y), Vector2(-0.24, 0.27), Vector2(-0.44, 0.26), Vector2(-0.44, -0.06)]), 0.035)
	# _blok ligt plat (dikte omhoog); rechtop gezet wijst de bovenkant naar de boeg
	var tr := _blok(sp, 0.0, 0.035, 0.008, white)
	tr.transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(TRANSOM_X - 0.025, 0.0, 0.0))
	for zs: float in [-1.0, 1.0]:
		var knie := _mi(Vormen.slab(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.24, 0.0), Vector2(0.20, 0.035), Vector2(0.06, 0.13), Vector2(0.0, 0.15)]), 0.03, "xy"), white)
		knie.position = Vector3(TRANSOM_X + 0.005, DECK_Y + 0.012, 0.25 * zs)
	# afvoerplug (rood) op de spiegel
	var plug := _schijf(0.024, 0.018, _mat(Color(0.7, 0.12, 0.1), 0.5))
	plug.rotation.z = PI * 0.5
	plug.position = Vector3(TRANSOM_X + 0.015, 0.18, 0.33)


func _build_floor() -> void:
	var floor_c := _oppervlak(Color(0.86, 0.87, 0.87), 0.34, Afwerking.GELCOAT)
	var grip := _oppervlak(Color(0.55, 0.57, 0.6), 0.76, Afwerking.PROFIEL)
	var rvs := _mat(Color(0.78, 0.79, 0.81), 0.25, 0.85)
	# vloer die de binnenkant van de tubes volgt
	_blok(_dekvorm(TRANSOM_X, 1.24, DECK_Y, 0.05), DECK_Y - 0.03, DECK_Y + 0.015, 0.004, floor_c)
	# antislip: twee grote panelen met afgeronde hoeken
	_blok(_rond(_vierkant(-0.42, 0.0, 0.43, 0.24), 0.035), DECK_Y + 0.014, DECK_Y + 0.019, 0.002, grip)
	_blok(_rond(_vierkant(0.20, 0.0, 0.15, 0.24), 0.035), DECK_Y + 0.014, DECK_Y + 0.019, 0.002, grip)
	# boeglocker: volgt de boeg, met een los deksel, scharnieren en een slotje
	var top := DECK_Y + 0.135
	_blok(_rond(_dekvorm(0.42, 1.18, DECK_Y + 0.13, 0.03), 0.02), DECK_Y, top, 0.014, floor_c)
	var luik := _rond(PackedVector2Array([Vector2(0.48, -0.25), Vector2(0.80, -0.25), Vector2(0.99, -0.13), Vector2(0.99, 0.13), Vector2(0.80, 0.25), Vector2(0.48, 0.25)]), 0.045)
	_blok(luik, top - 0.002, top + 0.002, 0.001, _mat(Color(0.18, 0.19, 0.2), 0.8))
	_blok(_krimp(luik, 0.005), top, top + 0.016, 0.006, floor_c)
	_blok(_krimp(luik, 0.032), top + 0.015, top + 0.019, 0.002, grip)
	for zz: float in [-0.15, 0.15]:
		_vorm(Vector3(0.05, 0.006, 0.05), 0.002, rvs, Vector3(0.475, top + 0.017, zz))
		var pen := _schijf(0.006, 0.055, rvs)
		pen.rotation.x = PI * 0.5
		pen.position = Vector3(0.475, top + 0.022, zz)
	_vorm(Vector3(0.035, 0.012, 0.05), 0.004, rvs, Vector3(0.975, top + 0.02, 0.0))


# ================================================================== beslag op de tubes
func _build_fittings() -> void:
	var white := _oppervlak(Color(0.93, 0.93, 0.92), 0.42, Afwerking.KUNSTSTOF)
	var strap := _mat(Color(0.30, 0.31, 0.34), 0.85)
	var dark := _oppervlak(Color(0.16, 0.17, 0.2), 0.7, Afwerking.KUNSTSTOF)
	var rvs := _mat(Color(0.78, 0.79, 0.81), 0.25, 0.85)
	var tip := _path.size() / 2
	for zs: float in [-1.0, 1.0]:
		# draagbanden bovenop: gebogen band op twee opgelijmde lappen
		for x: float in [-0.60, 0.42]:
			_handgreep(_idx(x, zs), 1.25, 0.20, 0.035, 0.020, 0.005, strap, dark)
		# riemhouder: voetje met een rvs dol
		var fr := _tube_frame(_idx(-0.08, zs), 1.2)
		_plak(_idx(-0.08, zs), 1.2, 0.17, 0.10, dark, 0.003)
		_vorm(Vector3(0.10, 0.035, 0.065), 0.012, white, Vector3.ZERO).transform = fr * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.016, 0.0))
		var dol := _schijf(0.008, 0.08, rvs)
		dol.transform = fr * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.07, 0.0))
		# ventielen aan de binnenkant: ring met een dop
		for x: float in [0.02, 0.30]:
			var vf := _tube_frame(_idx(x, zs), PI - 0.75)
			_schijf(0.036, 0.008, dark).transform = vf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.003, 0.0))
			_schijf(0.026, 0.012, white).transform = vf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.009, 0.0))
		# geel V-logo op de lichte baan achterin
		var lf := _tube_frame(_idx(-0.55, zs), 0.22, 0.0015)
		for side: float in [-1.0, 1.0]:
			var vb := _box(Vector3(0.10, 0.003, 0.022), Vector3.ZERO, _mat(YELLOW, 0.4))
			vb.transform = lf * Transform3D(Basis(Vector3.UP, 0.62 * side), Vector3(0.036 * side, 0.0, 0.0))
		# grijplijn: ringen op de tube met het touw er in bochten tussen
		var ogen: Array = []
		for x: float in [-0.88, -0.38, 0.12, 0.60]:
			ogen.append(_idx(x, zs))
		ogen.append(tip - int(zs) * 14)
		_grijplijn(ogen, 0.02, white, rvs)
	# boeg: grote handgreep bovenop en een sleepoog voorop
	_handgreep(tip, 0.95, 0.24, 0.045, 0.014, 0.011, white, dark)
	_plak(tip, -0.12, 0.13, 0.11, dark, 0.005)
	var of := _tube_frame(tip, -0.12)
	_ring(of * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.022, 0.0)), 0.024, 0.0055, rvs)


## Handgreep of draagband: boog over de tube, met onder elk uiteinde een opgelijmde lap.
## b x d = doorsnede (breed x dik); een platte doorsnede geeft een band, een ronde een beugel.
func _handgreep(i: int, a: float, lengte: float, hoog: float, b: float, d: float, mat: Material, lap: Material) -> void:
	var f := _tube_frame(i, a)
	var pts: Array = []
	var om: Array = []
	for k in 25:
		var t := float(k) / 24.0 * 2.0 - 1.0
		# hoogte van het gebogen tube-oppervlak onder dit punt telt mee (voorop loopt de tube weg)
		var h := hoog * pow(maxf(0.0, 1.0 - pow(absf(t), 3.0)), 0.8)
		pts.append(f * Vector3(t * lengte * 0.5, h + 0.003 - _zak(i, t * lengte * 0.5, f), 0.0))
		om.append(f.basis.y)
	_koord(pts, om, b, d, mat)
	for side: float in [-1.0, 1.0]:
		_plak(_langs(i, side * lengte * 0.5), a, 0.085, 0.085, lap, 0.003)


## hoeveel de tube op dx meter langs het frame lager ligt dan het raakvlak
func _zak(i: int, dx: float, f: Transform3D) -> float:
	var hoek := atan2(f.basis.y.y, Vector2(f.basis.y.x, f.basis.y.z).length())
	var zak := 0.0                   # kromming gemeten op ~8 cm, daartussen een parabool: glad
	for ds: float in [-0.08, 0.08]:
		var g: Vector3 = f.affine_inverse() * _tube_frame(_langs(i, ds), hoek).origin
		zak += maxf(0.0, -g.y) / maxf(g.x * g.x, 1e-4) * 0.5
	return zak * dx * dx


## padindex op ds meter langs de tube vanaf i
func _langs(i: int, ds: float) -> int:
	var k := i
	var rest := absf(ds)
	var stap := 1 if ds > 0.0 else -1
	while rest > 0.0 and k + stap >= 0 and k + stap < _path.size():
		rest -= (_path[k + stap] as Vector3).distance_to(_path[k])
		k += stap
	return k


## Lap die de bolling van de tube volgt (lang langs de tube, breed om de tube heen), ovaal afgerond.
func _plak(i: int, a: float, lang: float, breed: float, mat: Material, lift: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f := _tube_frame(i, a)
	var pt := func(u: float, w: float, l: float) -> Vector3:
		return f * Vector3(u, TUBE_R * (cos(w / TUBE_R) - 1.0) + l - _zak(i, u, f), sin(w / TUBE_R) * TUBE_R)
	var seg := 28
	for k in seg:
		var r: Array = []
		for j in 2:
			var th := TAU * float(k + j) / seg
			var u := Vormen.se(cos(th), 4.0) * lang * 0.5
			var w := Vormen.se(sin(th), 4.0) * breed * 0.5
			r.append([pt.call(u * 0.5, w * 0.5, lift), pt.call(u, w, lift), pt.call(u * 1.03, w * 1.03, -0.002)])
		var up := f.basis.y
		var c: Vector3 = pt.call(0.0, 0.0, lift)
		Vormen.driehoek(st, c, r[0][0], r[1][0], up, up, up)
		for q in 2:
			Vormen.driehoek(st, r[0][q], r[0][q + 1], r[1][q + 1], up, up, up)
			Vormen.driehoek(st, r[0][q], r[1][q + 1], r[1][q], up, up, up)
	_mi(st.commit(), mat)


func _grijplijn(ogen: Array, a: float, touw: Material, rvs: Material) -> void:
	var dark := _oppervlak(Color(0.16, 0.17, 0.2), 0.7, Afwerking.KUNSTSTOF)
	for i: int in ogen:
		_plak(i, a, 0.07, 0.07, dark, 0.003)
		_ring(_tube_frame(i, a, 0.014), 0.015, 0.0035, rvs)
	for k in ogen.size() - 1:
		var i0: int = ogen[k]; var i1: int = ogen[k + 1]
		var pts: Array = []
		var om: Array = []
		var n := absi(i1 - i0)
		for j in n + 1:
			var t := float(j) / n
			var i := i0 + signi(i1 - i0) * j
			# het touw hangt slap langs de tube: in het midden het laagst
			var zak := 0.30 * (1.0 - pow(2.0 * t - 1.0, 2.0))
			var f := _tube_frame(i, a - zak, 0.007 + 0.010 * pow(absf(2.0 * t - 1.0), 6.0))
			pts.append(f.origin)
			om.append(f.basis.y)
		_koord(pts, om, 0.0055, 0.0055, touw)


## Buis langs punten met een ovale doorsnede: b = halve breedte, d = halve dikte (langs `om`).
func _koord(pts: Array, om: Array, b: float, d: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 10
	var ringen: Array = []
	for i in pts.size():
		var tn: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var zij := tn.cross(om[i]).normalized()
		var op := zij.cross(tn).normalized()
		var ring: Array = []
		for k in seg + 1:
			var th := TAU * float(k) / seg
			ring.append([(pts[i] as Vector3) + zij * cos(th) * b + op * sin(th) * d, (zij * cos(th) / b + op * sin(th) / d).normalized()])
		ringen.append(ring)
	for i in ringen.size() - 1:
		for k in seg:
			var p: Array = ringen[i][k]; var q: Array = ringen[i + 1][k]; var r: Array = ringen[i + 1][k + 1]; var s: Array = ringen[i][k + 1]
			Vormen.driehoek(st, p[0], q[0], r[0], p[1], q[1], r[1])
			Vormen.driehoek(st, p[0], r[0], s[0], p[1], r[1], s[1])
	_mi(st.commit(), mat)


## staande rvs-ring in het vlak langs de tube
func _ring(f: Transform3D, r: float, dik: float, mat: Material) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = r - dik; tm.outer_radius = r + dik
	tm.rings = 18; tm.ring_segments = 8
	_mi(tm, mat).transform = f * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)


func _schijf(r: float, h: float, mat: Material) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r * 0.94; cm.bottom_radius = r; cm.height = h
	cm.radial_segments = 20; cm.rings = 1
	return _mi(cm, mat)


# ================================================================== afgeronde platen
func _vierkant(cx: float, cz: float, hx: float, hz: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(cx - hx, cz - hz), Vector2(cx + hx, cz - hz), Vector2(cx + hx, cz + hz), Vector2(cx - hx, cz + hz)])


## omtrek (x, z) tussen de tubes van x0 tot x1 op hoogte y
func _dekvorm(x0: float, x1: float, y: float, onder: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := 24
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		out.append(Vector2(x, -maxf(_binnenkant(x, y, onder), 0.02)))
	for i in range(n, -1, -1):
		out.append(Vector2(out[i].x, -out[i].y))
	return out


## hoeken van een veelhoek afronden met straal ~r (flauwe hoeken blijven zoals ze zijn)
static func _rond(poly: PackedVector2Array, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := poly.size()
	for i in n:
		var p := poly[i]
		var a := poly[(i + n - 1) % n] - p
		var b := poly[(i + 1) % n] - p
		if absf(a.angle_to(b)) > 2.7:
			out.append(p)
			continue
		var ra := p + a.normalized() * minf(r, a.length() * 0.45)
		var rb := p + b.normalized() * minf(r, b.length() * 0.45)
		for k in 7:
			var t := float(k) / 6.0
			out.append(ra.lerp(p, t).lerp(p.lerp(rb, t), t))
	return out


static func _krimp(poly: PackedVector2Array, d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := poly.size()
	var teken := -1.0 if Geometry2D.is_polygon_clockwise(poly) else 1.0
	for i in n:
		var a := (poly[i] - poly[(i + n - 1) % n]).normalized()
		var b := (poly[(i + 1) % n] - poly[i]).normalized()
		var na := Vector2(-a.y, a.x) * teken
		var nb := Vector2(-b.y, b.x) * teken
		var m := (na + nb).normalized()
		out.append(poly[i] + m * d / maxf(0.5, m.dot(na)))
	return out


## Plaat met omtrek `poly` (x, z) van y0 tot y1, met een afgeronde bovenrand.
func _blok(poly: PackedVector2Array, y0: float, y1: float, rand: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := poly.size()
	var lagen := [[poly, y0, 0.0], [poly, y1 - rand, 0.0]]
	for k in range(1, 5):
		var h := PI * 0.5 * float(k) / 4.0
		lagen.append([_krimp(poly, rand * (1.0 - cos(h))), y1 - rand + rand * sin(h), h])
	var uit := PackedVector2Array()
	var binnen := _krimp(poly, 0.001)
	for i in n:
		uit.append((poly[i] - binnen[i]).normalized())
	for l in lagen.size() - 1:
		var o: Array = lagen[l]; var b: Array = lagen[l + 1]
		for i in n:
			var j := (i + 1) % n
			var pt := func(laag: Array, k: int) -> Vector3: return Vector3(laag[0][k].x, laag[1], laag[0][k].y)
			var nr := func(laag: Array, k: int) -> Vector3: return Vector3(uit[k].x * cos(laag[2]), sin(laag[2]), uit[k].y * cos(laag[2]))
			Vormen.driehoek(st, pt.call(o, i), pt.call(b, i), pt.call(b, j), nr.call(o, i), nr.call(b, i), nr.call(b, j))
			Vormen.driehoek(st, pt.call(o, i), pt.call(b, j), pt.call(o, j), nr.call(o, i), nr.call(b, j), nr.call(o, j))
	for kant: Array in [[lagen[-1], Vector3.UP], [lagen[0], Vector3.DOWN]]:
		var om: PackedVector2Array = kant[0][0]
		var tri := Geometry2D.triangulate_polygon(om)
		var y: float = kant[0][1]
		var nn: Vector3 = kant[1]
		for i in range(0, tri.size(), 3):
			var a := om[tri[i]]; var b := om[tri[i + 1]]; var c := om[tri[i + 2]]
			Vormen.driehoek(st, Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(c.x, y, c.y), nn, nn, nn)
	return _mi(st.commit(), mat)


# ================================================================== tank
func _build_tank() -> void:
	var red := _oppervlak(Color(0.72, 0.045, 0.035), 0.42, Afwerking.KUNSTSTOF)
	var black := _mat(Color(0.05, 0.05, 0.05), 0.5)
	var tp := Vector3(-0.68, DECK_Y + 0.115, 0.13)
	_vorm(Vector3(0.36, 0.19, 0.25), 0.045, red, tp)
	_vorm(Vector3(0.365, 0.014, 0.255), 0.005, red, tp + Vector3(0.0, -0.01, 0.0))     # lasnaad rondom
	# handvat over de lengte, vuldop en slangaansluiting
	var pts: Array = []
	var om: Array = []
	for k in 21:
		var t := float(k) / 20.0 * 2.0 - 1.0
		pts.append(tp + Vector3(0.05 + 0.095 * t, 0.085 + 0.045 * pow(maxf(0.0, 1.0 - pow(absf(t), 4.0)), 0.7), 0.0))
		om.append(Vector3.UP)
	_koord(pts, om, 0.014, 0.010, red)
	_schijf(0.034, 0.03, black).position = tp + Vector3(-0.10, 0.105, 0.055)
	_schijf(0.012, 0.03, black).position = tp + Vector3(-0.10, 0.105, -0.06)
	# brandstofslang in een soepele bocht naar de motor
	var via := [tp + Vector3(-0.10, 0.12, -0.06), tp + Vector3(-0.12, 0.17, -0.10), Vector3(TRANSOM_X + 0.06, 0.38, -0.02), Vector3(TRANSOM_X - 0.02, 0.41, -0.05), Vector3(TRANSOM_X - 0.09, 0.43, -0.08)]
	var c := Curve3D.new()
	for k in via.size():
		var raak: Vector3 = ((via[mini(k + 1, via.size() - 1)] as Vector3) - (via[maxi(k - 1, 0)] as Vector3)) / 6.0
		c.add_point(via[k], -raak, raak)
	var sl: Array = []
	var so: Array = []
	for p in c.tessellate(4, 3.0):
		sl.append(p)
		so.append(Vector3(0.12, 0.1, 1.0).normalized())
	_koord(sl, so, 0.0075, 0.0075, _mat(Color(0.06, 0.06, 0.065), 0.5))


# ================================================================== buitenboordmotor
func _build_motor() -> void:
	var m := Buitenboordmotor.new()
	m.build(root, Vector3(TRANSOM_X - 0.025, SPIEGEL_Y, 0.0))
	motor_pivot = m.pivot
	motor_tilt = m.tilt
	prop = m.prop
	tiller_grip = m.tiller_grip


## motor volgt stuur, trim en toerental
func pose(steer_ang: float, trim_ang: float, rpm: float, dt: float) -> void:
	motor_pivot.rotation.y = steer_ang
	motor_tilt.rotation.z = trim_ang
	prop.rotation.x += rpm / 60.0 * TAU * dt * 0.25   # (gestroboscopeerd, anders is het een waas)


# ================================================================== helpers
## Baan langs het tube-pad van i0 tot i1, `lift` boven het doek; a0..a1 = deel van de omtrek
## (0 = buitenkant horizontaal, + = omhoog). UV = meters langs de tube / om de tube heen.
func _sweep(lift: float, a0: float, a1: float, seg: int, i0: int = 0, i1: int = -1) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if i1 < 0:
		i1 = _path.size() - 1
	for i in range(i0, i1 + 1):
		var p: Vector3 = _path[i]
		var tn: Vector3 = (_path[mini(i + 1, _path.size() - 1)] - _path[maxi(i - 1, 0)]).normalized()
		var s := tn.cross(Vector3.UP).normalized()
		var u := s.cross(tn).normalized()
		var sp: float = _path_s[i]
		var r := _tube_r(sp) + lift
		# helling van de kegel: de normaal kantelt naar het uiteinde
		var dr := (_tube_r(sp + 0.002) - _tube_r(maxf(sp - 0.002, 0.0))) / 0.004
		var naar_punt := -tn if i < _path.size() / 2 else tn
		for k in seg + 1:
			var a := lerpf(a0, a1, float(k) / seg)
			var n := s * cos(a) + u * sin(a)
			st.set_uv(Vector2(sp - 0.17, a * TUBE_R))
			st.set_normal((n + naar_punt * clampf(dr, 0.0, 20.0)).normalized())
			st.add_vertex(p + n * r)
	var w := seg + 1
	for i in i1 - i0:
		for k in seg:
			var q := i * w + k
			for idx: int in [q, q + w + 1, q + w, q, q + 1, q + w + 1]:
				st.add_index(idx)
	return st.commit()


## Losse vaste onderdelen per materiaal in één mesh: veel minder tekenopdrachten.
## Wat beweegt (alles onder motor_pivot) blijft los.
func _voeg_samen() -> void:
	var per := {}
	for c in root.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			# alleen meshes met dezelfde velden (wel/geen UV) mogen samen, anders vallen er stukken weg
			var velden: int = mi.mesh.surface_get_format(0) & (Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TANGENT) if mi.mesh is ArrayMesh else -1
			var sleutel := [mi.material_override, velden]
			if not per.has(sleutel):
				per[sleutel] = []
			(per[sleutel] as Array).append(mi)
	for sleutel: Array in per:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for mi: MeshInstance3D in per[sleutel]:
			st.append_from(mi.mesh, 0, mi.transform)
			root.remove_child(mi)
			mi.free()
		_mi(st.commit(), sleutel[0])
	for c in root.get_children():
		if not c is MeshInstance3D:
			root.move_child(c, -1)


## doos met ronde hoeken
func _vorm(size: Vector3, r: float, mat: Material, p: Vector3) -> MeshInstance3D:
	var mi := _mi(Vormen.doos(size, r), mat)
	mi.position = p
	return mi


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


func _mat(c: Color, rough: float, metaal: float = 0.0) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f" % [c.to_html(), rough, metaal]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metaal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m
