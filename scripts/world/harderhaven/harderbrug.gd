class_name Harderbrug
extends RefCounted
## De Harderbrug (N302) tussen de Harderdijk en het eiland met het aquaduct: vaste brug, twee doorvaartopeningen van 20 m,
## 7,20 m hoog (Rijkswaterstaat). Dek, pijlers en landhoofden komen uit de BGT en de AHN, de witte geleiding uit de luchtfoto.
## Botsing alleen op pijlers en geleiding: onder het dek kun je overal varen waar water is.

const DEK := [Vector2(-583.6, 243.3), Vector2(-562.0, 226.3), Vector2(-585.6, 206.8), Vector2(-605.3, 190.0), Vector2(-625.3, 172.0),
	Vector2(-645.7, 153.0), Vector2(-666.4, 169.9), Vector2(-645.9, 189.7), Vector2(-625.7, 208.1), Vector2(-604.9, 226.0)]
const ZUID := [Vector2(-666.4, 169.9), Vector2(-645.9, 189.7), Vector2(-625.7, 208.1), Vector2(-604.9, 226.0), Vector2(-583.6, 243.3)]
const NOORD := [Vector2(-645.7, 153.0), Vector2(-625.3, 172.0), Vector2(-605.3, 190.0), Vector2(-585.6, 206.8), Vector2(-562.0, 226.3)]
const HOOG := [8.35, 8.55, 8.72, 8.58, 8.35]      # m boven het water, bovenkant weg per veld (AHN)
const DOORVAART := 7.2
const PIJLERS := [Vector2(-630.2, 176.3), Vector2(-609.9, 194.7), Vector2(-600.1, 221.3), Vector2(-641.2, 185.0), Vector2(-620.9, 203.4), Vector2(-589.1, 212.7)]
const PIJLER_AS := Vector2(-0.77, 0.638)
## De voeten van de pijlers met de geleiding eromheen, en de witte bochten daaraan
const VOETEN := [[Vector2(-624.6, 171.7), Vector2(-646.6, 189.4)], [Vector2(-604.2, 190.1), Vector2(-626.4, 207.9)], [Vector2(-583.2, 208.0), Vector2(-605.9, 225.8)]]
const GELEIDING := [
	[Vector2(-624.0, 172.6), Vector2(-619.3, 168.6), Vector2(-618.1, 167.4), Vector2(-618.5, 166.5), Vector2(-619.4, 166.2)],
	[Vector2(-606.2, 188.6), Vector2(-600.3, 184.9), Vector2(-598.5, 185.0), Vector2(-597.6, 186.2), Vector2(-598.0, 187.6), Vector2(-602.6, 191.4)],
	[Vector2(-585.0, 206.3), Vector2(-579.6, 202.9), Vector2(-577.7, 202.6), Vector2(-576.7, 203.2), Vector2(-576.5, 204.2)],
	[Vector2(-644.4, 190.4), Vector2(-650.6, 194.4), Vector2(-652.3, 194.9), Vector2(-653.5, 194.2), Vector2(-653.6, 193.1)],
	[Vector2(-627.8, 206.0), Vector2(-632.8, 210.6), Vector2(-633.6, 212.0), Vector2(-632.8, 213.3), Vector2(-631.2, 213.5), Vector2(-624.0, 209.3)],
	[Vector2(-606.9, 223.8), Vector2(-611.9, 228.4), Vector2(-612.6, 229.6), Vector2(-612.2, 230.7), Vector2(-611.2, 231.6)],
]


static func botsing() -> Array:
	var uit: Array = []
	for v: Array in VOETEN:
		uit.append({"a": v[0], "b": v[1], "r": 1.35, "mat": "beton"})
	for g: Array in GELEIDING:
		for i in g.size() - 1:
			uit.append({"a": g[i], "b": g[i + 1], "r": 0.22, "mat": "staal"})
	return uit


## Punt op het dek: t = 0..4 langs de weg, o = 0 (zuidwest) .. 1 (noordoost).
static func _op(t: float, o: float, y := 0.0) -> Vector3:
	var i := clampi(int(t), 0, 3)
	var f := t - i
	var w: Vector2 = (ZUID[i] as Vector2).lerp(ZUID[i + 1], f).lerp((NOORD[i] as Vector2).lerp(NOORD[i + 1], f), o)
	return Vector3(w.x, lerpf(HOOG[i], HOOG[i + 1], f) + y, w.y)


static func bouw(ouder: Node3D, tm: TerreinMaterialen) -> void:
	var tb := TerreinBouwer.new()
	var beton: Material = tm.m.beton
	var asfalt: Material = tm.m.asfalt
	var rood := TerreinMaterialen.std(Color(0.20, 0.215, 0.22), 0.9)      # fietspad: grijs, zie de luchtfoto
	var verf := TerreinMaterialen.std(Color(0.86, 0.86, 0.84), 0.7)
	var staal := TerreinMaterialen.std(Color(0.40, 0.43, 0.45), 0.5, 0.6)
	var wit := TerreinMaterialen.std(Color(0.88, 0.88, 0.84), 0.45)
	const N := 16
	for k in N:
		var t0 := 4.0 * k / N
		var t1 := 4.0 * (k + 1) / N
		# dek met randbalken: bovenkant volgt de weg, onderkant blijft op doorvaarthoogte of hoger
		var rand := [0.0, 0.0, 1.0, 1.0]
		var y0 := -1.25
		_strook(tb, t0, t1, 0.0, 1.0, -0.02, asfalt)
		tb.vlak([_op(t0, 0.03, y0), _op(t1, 0.03, y0), _op(t1, 0.97, y0), _op(t0, 0.97, y0)], Vector3.DOWN, beton)
		for o: float in [0.0, 1.0]:
			var n := (_op(t0, o) - _op(t0, 0.5)).normalized()
			tb.vlak([_op(t0, o, 0.22), _op(t1, o, 0.22), _op(t1, o, -0.75), _op(t0, o, -0.75)], n, beton)
			var i := absf(o - 0.03)
			tb.vlak([_op(t0, o, -0.75), _op(t1, o, -0.75), _op(t1, i, y0), _op(t0, i, y0)], (n + Vector3.DOWN).normalized(), beton)
			var b := absf(o - 0.018)
			tb.vlak([_op(t0, o, 0.22), _op(t1, o, 0.22), _op(t1, b, 0.22), _op(t0, b, 0.22)], Vector3.UP, beton)
			tb.vlak([_op(t0, b, 0.22), _op(t1, b, 0.22), _op(t1, b, 0.0), _op(t0, b, 0.0)], -n, beton)
		# fietspad aan de zuidwestkant, de betonnen scheiding, twee rijbanen en de middenberm
		_strook(tb, t0, t1, 0.02, 0.225, 0.0, rood)
		for s: Array in [[0.235, 0.252, 0.0], [0.27, 0.276, 0.0], [0.555, 0.561, 0.0], [0.62, 0.626, 0.0], [0.955, 0.961, 0.0]]:
			_strook(tb, t0, t1, s[0], s[1], s[2], verf)
		for o: float in [0.245, 0.585]:
			tb.balk(_op(t0, o, 0.42), _op(t1, o, 0.42), 0.18, 0.8, beton)
		# leuningen en vangrails
		for q: Array in [[0.009, 1.32], [0.009, 0.95], [0.009, 0.6], [0.991, 1.25], [0.991, 0.85], [0.965, 0.72], [0.605, 0.72]]:
			tb.balk(_op(t0, q[0], q[1]), _op(t1, q[0], q[1]), 0.06 if q[1] > 0.75 else 0.05, 0.06 if q[1] != 0.72 else 0.3, staal)
	for k in 60:      # stijlen en de onderbroken strepen
		var t := 4.0 * (k + 0.5) / 60.0
		for o: float in [0.009, 0.991]:
			tb.balk(_op(t, o, 0.2), _op(t, o, 1.32 if o < 0.5 else 1.25), 0.05, 0.05, staal, Vector3.RIGHT)
		if k % 5 < 1:
			for o: float in [0.415, 0.79]:
				_strook(tb, t, t + 0.09, o, o + 0.005, 0.0, verf)
	for t: float in [0.75, 2.05, 3.45]:      # lantaarns in de middenberm
		var p := _op(t, 0.595)
		tb.buis(p, p + Vector3.UP * 9.0, 0.09, 0.05, staal, 8)
		for o: float in [-1.0, 1.0]:
			var q := (_op(t, 0.75) - _op(t, 0.45)).normalized() * o
			tb.balk(p + Vector3.UP * 9.0, p + Vector3.UP * 9.2 + q * 1.8, 0.07, 0.07, staal)
	# pijlers: slanke ovalen op een lage voet, met daarboven een draagbalk
	for p: Vector2 in PIJLERS:
		_ovaal(tb, p, 3.5, 1.0, -3.4, DOORVAART + 0.2, beton)
	for v: Array in VOETEN:
		var a := Vector3(v[0].x, 0.0, v[0].y)
		var b := Vector3(v[1].x, 0.0, v[1].y)
		tb.balk(a + Vector3.UP * -1.6, b + Vector3.UP * -1.6, 2.3, 3.9, beton)
		for zij: float in [-1.0, 1.0]:
			var q := (b - a).cross(Vector3.UP).normalized() * zij * 1.28
			tb.balk(a + q + Vector3.UP * 0.75, b + q + Vector3.UP * 0.75, 0.18, 0.3, tm.m.paal)
	for g: Array in GELEIDING:
		for i in g.size() - 1:
			var a := Vector3(g[i].x, 1.15, g[i].y)
			var b := Vector3(g[i + 1].x, 1.15, g[i + 1].y)
			tb.balk(a, b, 0.42, 0.5, wit)
			tb.buis(a + Vector3.DOWN * 4.0, a + Vector3.UP * 0.1, 0.16, 0.16, staal, 8)
	# landhoofden met een schuin talud ervoor (de grond zelf komt uit de AHN)
	for e: Array in [[0.0, 1], [4.0, -1]]:
		var t: float = e[0]
		var langs := (_op(clampf(t + 0.2 * e[1], 0.0, 4.0), 0.5) - _op(t, 0.5)).normalized()
		tb.balk(_op(t, 0.0, -2.6) + langs * 0.5, _op(t, 1.0, -2.6) + langs * 0.5, 1.4, 3.2, beton)
	var g := Node3D.new()
	g.name = "Harderbrug"
	ouder.add_child(g)
	tb.klaar(g)
	for o: float in [0.02, 0.98]:      # doorvaartborden: hoogte 7,2 m
		_bord(g, o)


static func _strook(tb: TerreinBouwer, t0: float, t1: float, o0: float, o1: float, y: float, m: Material) -> void:
	var h := y + 0.012 * (1.0 if y >= 0.0 else 0.0)
	tb.vlak([_op(t0, o0, h), _op(minf(t1, 4.0), o0, h), _op(minf(t1, 4.0), o1, h), _op(t0, o1, h)], Vector3.UP, m)


static func _ovaal(tb: TerreinBouwer, p: Vector2, lang: float, breed: float, y0: float, y1: float, m: Material) -> void:
	const N := 20
	var q := Vector2(-PIJLER_AS.y, PIJLER_AS.x)
	var rij: Array = []
	for i in N + 1:
		var h := TAU * i / N
		var w := p + PIJLER_AS * cos(h) * lang + q * sin(h) * breed
		var n := (PIJLER_AS * cos(h) / lang + q * sin(h) / breed).normalized()
		rij.append([Vector3(w.x, 0.0, w.y), Vector3(n.x, 0.0, n.y)])
	for i in N:
		var a: Vector3 = rij[i][0]
		var b: Vector3 = rij[i + 1][0]
		tb.vlak([a + Vector3.UP * y0, b + Vector3.UP * y0, b + Vector3.UP * y1, a + Vector3.UP * y1], (rij[i][1] + rij[i + 1][1]).normalized(), m,
			[rij[i][1], rij[i + 1][1], rij[i + 1][1], rij[i][1]])


## Gele ruit midden boven elke opening: aanbevolen doorvaart, tegenliggers mogelijk (BPR D.1a). De plek van het bord is geschat.
static func _bord(ouder: Node3D, o: float) -> void:
	var geel := TerreinMaterialen.std(Color(0.95, 0.75, 0.05), 0.5)
	for t: float in [1.42, 2.43]:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.8, 0.8)
		mi.mesh = q
		mi.material_override = geel
		var p := _op(t, o, -0.45)
		var langs := (_op(t + 0.1, o) - _op(t - 0.1, o)).normalized()
		var uit := (_op(t, o) - _op(t, 0.5)).normalized()
		mi.transform = Transform3D(Basis(langs, Vector3.UP, langs.cross(Vector3.UP)) * Basis(Vector3.BACK, PI * 0.25), p + uit * 0.75)
		ouder.add_child(mi)
