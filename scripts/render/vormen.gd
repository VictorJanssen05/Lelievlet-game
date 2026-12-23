class_name Vormen
extends RefCounted
## Gladde vormen in code, met de voorkant en de normalen altijd naar buiten:
##   * loft  = doorsneden (superellipsen) langs een as
##   * slab  = plat profiel met dikte
##   * doos  = doos met afgeronde hoeken


# ================================================================== loft
## Superellips-component: sign(c) * |c|^(2/n)
static func se(c: float, n: float) -> float:
	return signf(c) * pow(absf(c), 2.0 / n)


## Punt op een loft. f(s) -> Vector3(c1, h1, h2): middelpunt langs u, halve maat langs u en langs v.
## axis "y": u = x, v = z (doorsneden liggen horizontaal); axis "x": u = y, v = z.
static func _pt(f: Callable, s: float, th: float, n_pos: float, n_neg: float, axis: String) -> Vector3:
	var p: Vector3 = f.call(s)
	var c := cos(th)
	var n := n_pos if c >= 0.0 else n_neg
	var u := p.x + p.y * se(c, n)
	var v := p.z * se(sin(th), n)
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
			driehoek(st, r0[i], r1[i], r1[j], n0[i], n1[i], n1[j])
			driehoek(st, r0[i], r1[j], r0[j], n0[i], n1[j], n0[j])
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
			driehoek(st, cp, r[i], r[j], nrm, nrm, nrm)
	return st.commit()


## Driehoek met de voorkant aan de kant van de normalen. Staat hij andersom, dan draait Godot de
## normaal om (cull_disabled) en krijgt het vlak het licht van de verkeerde kant: bruin i.p.v. grijs.
static func driehoek(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var om := (c - a).cross(b - a).dot(na + nb + nc) < 0.0
	st.set_normal(na)
	st.add_vertex(a)
	st.set_normal(nc if om else nb)
	st.add_vertex(c if om else b)
	st.set_normal(nb if om else nc)
	st.add_vertex(b if om else c)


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
			var nn := up * side
			driehoek(st, to3.call(poly[tri[i]], h * side), to3.call(poly[tri[i + 1]], h * side), to3.call(poly[tri[i + 2]], h * side), nn, nn, nn)
	for i in poly.size():
		var a := poly[i]; var b := poly[(i + 1) % poly.size()]
		var e := (b - a).normalized()
		var n2 := Vector2(e.y, -e.x)
		var nn := Vector3(n2.x, n2.y, 0.0) if plane == "xy" else Vector3(n2.x, 0.0, n2.y)
		if Geometry2D.is_polygon_clockwise(poly):
			nn = -nn
		driehoek(st, to3.call(a, h), to3.call(b, h), to3.call(b, -h), nn, nn, nn)
		driehoek(st, to3.call(a, h), to3.call(b, -h), to3.call(a, -h), nn, nn, nn)
	return st.commit()


## Afgeronde doos (plattegrond superellips, boven/onder afgerond) rond de oorsprong.
static func doos(size: Vector3, r: float) -> ArrayMesh:
	var hx := size.x * 0.5; var hy := size.y * 0.5; var hz := size.z * 0.5
	var f := func(y: float) -> Vector3:
		var sh := 0.0
		var d := hy - absf(y)
		if d < r:
			var t := clampf(1.0 - d / r, 0.0, 0.985)
			sh = r * (1.0 - sqrt(1.0 - t * t))
		return Vector3(0.0, maxf(hx - sh, 0.002), maxf(hz - sh, 0.002))
	return loft(stations(-hy, hy, 10), f, 24, 6.0, 6.0, "y", [true, true])
