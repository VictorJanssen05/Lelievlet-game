class_name Harderwijk
extends RefCounted
## De twee gebouwen waaraan je Harderwijk vanaf het water herkent en die de 3DBAG te grof heeft: woontoren De Vuurtoren op het
## Noordereiland en de koepel van het Dolfinarium. Plek, vorm en hoogte komen uit de hoogtekaart AHN en de luchtfoto; de indeling
## van de ramen is geschat (ONDERZOEK-HARDERHAVEN.md). De rest van de stad staat er met de echte vorm in (Omgeving).

const TOREN := Vector2(-310.0, 995.0)
const TOREN_HOEK := -0.7854          # assen van het gebouw: +X naar het zuidoosten, +Z naar het zuidwesten
const KOEPEL := Vector2(-155.2, 1228.5)
## Dak van de koepel volgens de AHN: [afstand tot het midden, hoogte boven het water]
const KOEPEL_DAK := [[2.4, 20.3], [5.0, 19.9], [8.0, 19.5], [11.0, 18.7], [14.0, 17.7], [17.0, 16.4], [20.0, 14.9], [23.0, 13.0], [26.0, 10.7], [28.2, 9.0]]


static var raam_mat: StandardMaterial3D = null      # ramen waar 's avonds iemand thuis is


static func _m(c: Color, ruw := 0.7, metaal := 0.0) -> StandardMaterial3D:
	return TerreinMaterialen.std(c, ruw, metaal)


static func bouw(w: Node3D) -> void:
	_vuurtoren(w)
	_koepel(w)


## 's Avonds licht achter een deel van de ramen, even sterk als de straatlantaarns in de stad.
static func werk_bij() -> void:
	if raam_mat != null and Omgeving.lamp_mat != null:
		raam_mat.emission_energy_multiplier = Omgeving.lamp_mat.emission_energy_multiplier * 0.22


# ------------------------------------------------------------------ De Vuurtoren (2019, 14 lagen, 52 m)
static func _vuurtoren(w: Node3D) -> void:
	var g := Node3D.new()
	g.name = "DeVuurtoren"
	g.transform = Transform3D(Basis(Vector3.UP, TOREN_HOEK), Vector3(TOREN.x, 0.0, TOREN.y))
	w.add_child(g)
	var tb := TerreinBouwer.new()
	var wit := _m(Color(0.86, 0.86, 0.83), 0.75)
	var steen := _m(Color(0.25, 0.135, 0.105), 0.9)
	var pan := _m(Color(0.42, 0.12, 0.075), 0.8)
	var blauw := _m(Color(0.33, 0.42, 0.50), 0.7)
	var glas := _m(Color(0.10, 0.14, 0.17), 0.06, 0.35)
	raam_mat = _m(Color(0.10, 0.14, 0.17), 0.06, 0.35)
	raam_mat.emission_enabled = true
	raam_mat.emission = Color(1.0, 0.74, 0.44)
	raam_mat.emission_energy_multiplier = 0.0
	var hek := _m(Color(0.72, 0.74, 0.75), 0.4, 0.4)
	# witte toren: onderstuk tot de omloop, dan een smaller deel
	tb.doos(-9.0, 8.0, 1.0, 44.0, -10.0, 6.0, wit)
	tb.doos(-9.6, 8.6, 43.6, 44.2, -10.6, 6.6, wit)
	tb.doos(-6.4, 5.6, 44.2, 48.2, -7.4, 4.6, wit)
	tb.doos(-6.8, 6.0, 48.0, 48.4, -7.8, 5.0, wit)
	_hek(tb, -9.4, 8.4, -10.4, 6.4, 44.2, hek)
	for v in 13:
		_ramen(tb, -9.0, 8.0, -10.0, 6.0, 2.6 + 3.15 * v, 1.95, 4, glas)
	_ramen(tb, -6.4, 5.6, -7.4, 4.6, 45.2, 2.0, 3, glas)
	# lantaarn met rode kap
	var c := Vector3(-0.5, 0.0, -1.6)
	tb.buis(c + Vector3.UP * 48.2, c + Vector3.UP * 49.4, 2.5, 2.5, wit, 20)
	tb.buis(c + Vector3.UP * 49.4, c + Vector3.UP * 52.0, 2.2, 2.2, glas, 20)
	for i in 10:
		var h := TAU * i / 10.0
		var p := c + Vector3(cos(h) * 2.24, 49.4, sin(h) * 2.24)
		tb.balk(p, p + Vector3.UP * 2.6, 0.1, 0.1, wit, Vector3(cos(h), 0, sin(h)))
	var kap := _m(Color(0.62, 0.10, 0.08), 0.45)
	for i in 6:
		var a := PI * 0.5 * i / 6.0
		var b := PI * 0.5 * (i + 1) / 6.0
		tb.buis(c + Vector3.UP * (52.0 + sin(a) * 2.6), c + Vector3.UP * (52.0 + sin(b) * 2.6), cos(a) * 2.7, maxf(cos(b) * 2.7, 0.02), kap, 20)
	tb.buis(c + Vector3.UP * 54.5, c + Vector3.UP * 55.6, 0.06, 0.03, hek, 6)
	# twee donkere vleugels met een rood pannendak: de westelijke 33 tot 35 m hoog, de noordelijke 24 tot 25,5 m
	_vleugel(tb, -16.5, -8.0, -15.8, 3.4, 33.0, 35.0, false, 10, steen, pan, glas)
	_vleugel(tb, -8.0, 9.0, -16.4, -10.0, 23.8, 25.6, true, 7, steen, pan, glas)
	# balkons aan de lage koppen
	for v in 9:
		tb.doos(-16.2, -9.0, 3.9 + 3.15 * v, 4.1 + 3.15 * v, 3.4, 5.4, wit)
		tb.doos(-16.2, -9.0, 4.1 + 3.15 * v, 5.1 + 3.15 * v, 5.34, 5.4, glas)
	for v in 6:
		tb.doos(9.0, 11.2, 3.9 + 3.15 * v, 4.1 + 3.15 * v, -16.0, -10.4, wit)
		tb.doos(11.14, 11.2, 4.1 + 3.15 * v, 5.1 + 3.15 * v, -16.0, -10.4, glas)
	# blokjesrand langs de dakvoet, zoals op de luchtfoto
	for i in 13:
		tb.doos(-16.62, -16.5, 32.1, 33.0, -15.8 + 1.48 * i, -15.8 + 1.48 * (i + 1), blauw if i % 2 else wit)
	for i in 17:
		tb.doos(-8.0 + i, -7.0 + i, 22.9, 23.8, -16.52, -16.4, blauw if i % 2 else wit)
	tb.klaar(g)


## Ramen in alle vier de gevels van een blok.
static func _ramen(tb: TerreinBouwer, x0: float, x1: float, z0: float, z1: float, y: float, h: float, n: int, m: Material) -> void:
	for i in n:
		var a := (i + 0.22) / n
		var b := (i + 0.78) / n
		for z: Array in [[z0 - 0.04, z0], [z1, z1 + 0.04]]:
			tb.doos(lerpf(x0, x1, a), lerpf(x0, x1, b), y, y + h, z[0], z[1], _licht(m, i, y, float(z[0])))
		for x: Array in [[x0 - 0.04, x0], [x1, x1 + 0.04]]:
			tb.doos(x[0], x[1], y, y + h, lerpf(z0, z1, a), lerpf(z0, z1, b), _licht(m, i, y, float(x[0])))


## Ongeveer een op de drie ramen is 's avonds verlicht, elke keer dezelfde.
static func _licht(glas: Material, i: int, y: float, kant: float) -> Material:
	return raam_mat if posmod(hash(Vector3i(i, int(y * 10.0), int(kant * 10.0))), 3) == 0 else glas


static func _vleugel(tb: TerreinBouwer, x0: float, x1: float, z0: float, z1: float, goot: float, nok: float, langs_x: bool, lagen: int, wand: Material, dak: Material, glas: Material) -> void:
	tb.doos(x0, x1, 1.0, goot, z0, z1, wand)
	for v in lagen:
		_ramen(tb, x0, x1, z0, z1, 2.4 + 3.15 * v, 1.9, 4, glas)
	var xm := (x0 + x1) * 0.5
	var zm := (z0 + z1) * 0.5
	for s: float in [-1.0, 1.0]:
		if langs_x:
			var z := z0 if s < 0.0 else z1
			tb.vlak([Vector3(x0, goot, z), Vector3(x1, goot, z), Vector3(x1, nok, zm), Vector3(x0, nok, zm)], Vector3(0, absf(z1 - z0) * 0.5, s * (nok - goot)).normalized(), dak)
			var x := x0 if s < 0.0 else x1
			tb.vlak([Vector3(x, goot, z0), Vector3(x, goot, z1), Vector3(x, nok, zm)], Vector3(s, 0, 0), wand)
		else:
			var x := x0 if s < 0.0 else x1
			tb.vlak([Vector3(x, goot, z0), Vector3(x, goot, z1), Vector3(xm, nok, z1), Vector3(xm, nok, z0)], Vector3(s * (nok - goot), absf(x1 - x0) * 0.5, 0).normalized(), dak)
			var z := z0 if s < 0.0 else z1
			tb.vlak([Vector3(x0, goot, z), Vector3(x1, goot, z), Vector3(xm, nok, z)], Vector3(0, 0, s), wand)


static func _hek(tb: TerreinBouwer, x0: float, x1: float, z0: float, z1: float, y: float, m: Material) -> void:
	var h := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
	for i in 4:
		var a: Vector3 = h[i]
		var b: Vector3 = h[(i + 1) % 4]
		for r: float in [0.55, 1.1]:
			tb.balk(a + Vector3.UP * r, b + Vector3.UP * r, 0.06, 0.06, m)
		var n := 8
		for k in n:
			var p := a.lerp(b, float(k) / n)
			tb.balk(p, p + Vector3.UP * 1.1, 0.06, 0.06, m, Vector3.RIGHT)


# ------------------------------------------------------------------ koepel van het Dolfinarium
static func _koepel(w: Node3D) -> void:
	var g := Node3D.new()
	g.name = "Dolfinarium"
	g.position = Vector3(KOEPEL.x, 0.0, KOEPEL.y)
	w.add_child(g)
	const N := 72
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var licht := Color(0.62, 0.77, 0.77)
	var blauw := Color(0.16, 0.30, 0.50)
	# fijnere ringen dan de meting, anders wordt de golvende rand van de lichte verf hoekig
	var ringen: Array = []
	for i in KOEPEL_DAK.size() - 1:
		for k in 4:
			ringen.append(Vector2(KOEPEL_DAK[i][0], KOEPEL_DAK[i][1]).lerp(Vector2(KOEPEL_DAK[i + 1][0], KOEPEL_DAK[i + 1][1]), k / 4.0))
	ringen.append(Vector2(KOEPEL_DAK[-1][0], KOEPEL_DAK[-1][1]))
	for r: Vector2 in ringen:
		for j in N + 1:
			var h := TAU * j / N
			var rand := 23.4 + 1.5 * cos(h * 7.0 + 0.6)      # de lichte verf heeft zeven golven
			st.set_color(blauw if r.x > rand else licht)
			st.add_vertex(Vector3(cos(h) * r.x, r.y, sin(h) * r.x))
	for i in ringen.size() - 1:
		for j in N:
			var a := i * (N + 1) + j
			for q: int in [a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1]:
				st.add_index(q)
	st.generate_normals()
	var m := _m(Color.WHITE, 0.55)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	g.add_child(mi)
	var tb := TerreinBouwer.new()
	var wit := _m(Color(0.80, 0.82, 0.82), 0.6)
	tb.buis(Vector3(0, 1.0, 0), Vector3(0, 8.7, 0), 26.6, 26.6, _m(Color(0.55, 0.62, 0.66), 0.8), 48)
	tb.buis(Vector3(0, 8.6, 0), Vector3(0, 9.05, 0), 28.3, 28.3, _m(Color(0.75, 0.78, 0.78), 0.6), 48)
	tb.buis(Vector3(0, 20.1, 0), Vector3(0, 20.6, 0), 2.5, 2.4, wit, 20)
	tb.buis(Vector3(0, 20.6, 0), Vector3(0, 21.4, 0), 2.4, 0.3, _m(Color(0.55, 0.60, 0.60), 0.2, 0.2), 20)
	for r: Array in [[14.0, 32, 17.7], [11.0, 28, 18.7], [8.0, 14, 19.5]]:      # ronde lichtkoepeltjes in drie kringen
		for i in int(r[1]):
			var h := TAU * i / float(r[1])
			var p := Vector3(cos(h) * float(r[0]), float(r[2]) - 0.1, sin(h) * float(r[0]))
			tb.buis(p, p + Vector3.UP * 0.55, 0.55, 0.3, wit, 7)
	tb.klaar(g)
