class_name LoodsHout
extends Node3D
## Het houtwerk in de botenloods waar je zelf aan kunt klussen: de giek op de schragen en de riem op de werkbank.
## Beeld en vorm komen uit dezelfde driehoeken, zodat BootSchade er net als op een romp plekken op kan leggen.
##
## Assen van een stuk: x langs het hout (naar -a), y omhoog, z naar de kant waar je staat (+d); 0 = het midden.

const EERSTE := 100               # nummer van het eerste stuk, naast de boten van Vloot.BOTEN
const NAMEN := ["giek", "riem"]
const KLEUR := [Color(0.52, 0.24, 0.08), Color(0.60, 0.40, 0.18)]
## midden (a, d), hoogte boven de tegels, halve lengte
const LIGT := [[Vector2(10.0, -20.25), 0.905, 1.55], [Vector2(5.1, -19.94), 0.945, 1.4]]
## waar bij het begin de lak kapot is (x)
const OUD := [[0.0, 0.8], [-1.0, 0.3]]
const HOEKEN := 20
const STUKJE := 0.125             # m, zo vaak is de vorm in de lengte gedeeld

var stukken: Array[Node3D] = []
var _vorm := []                   # per stuk [punten, normalen]


static func is_hout(i: int) -> bool:
	return i >= EERSTE and i < EERSTE + NAMEN.size()


static func naam(i: int) -> String:
	return NAMEN[i - EERSTE]


static func kleur(i: int) -> Color:
	return KLEUR[i - EERSTE]


func bouw(tm: TerreinMaterialen) -> void:
	name = "LoodsHout"
	for i in NAMEN.size():
		var pts := PackedVector3Array()
		var nrm := PackedVector3Array()
		if i == 0:
			_buis(pts, nrm, -1.55, 1.55, 0.045, 0.058)
		else:
			_buis(pts, nrm, -0.62, 1.4, 0.024, 0.024)
			_blad(pts, nrm, -1.4, -0.6, Vector2(0.015, 0.06))
		_vorm.append([pts, nrm])
		var g := Node3D.new()
		g.name = NAMEN[i]
		var m: Vector2 = LIGT[i][0]
		g.transform = Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT),
			Vector3(m.y, MaasgroepSite.QUAY_H + float(LIGT[i][1]), m.x))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in pts.size():
			st.set_normal(nrm[j])
			st.set_uv(Vector2(pts[j].x, pts[j].z + pts[j].y))
			st.set_uv2(Vector2(0.37 + 0.31 * i, 0.0))
			st.add_vertex(pts[j])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = tm.hout(KLEUR[i], {"ruw": [0.3, 0.5][i], "nerf": [0.8, 1.0][i], "slijt": 0.0, "vuil_onder": 0.0})
		g.add_child(mi)
		add_child(g)
		stukken.append(g)


func stuk(i: int) -> Node3D:
	return stukken[i - EERSTE]


## Het punt (a, d) van stuk i dat het dichtst bij p ligt.
static func dichtst(i: int, p: Vector2) -> Vector2:
	var l: Array = LIGT[i - EERSTE]
	var m: Vector2 = l[0]
	return Vector2(clampf(p.x, m.x - float(l[2]), m.x + float(l[2])), m.y)


## De vorm zoals BootSchade die van een romp bijhoudt: {zone: per vak [punten, normalen]}.
func romp(i: int) -> Dictionary:
	var uit := []
	for k in BootSchade.VAKKEN:
		uit.append([PackedVector3Array(), PackedVector3Array()])
	var pts: PackedVector3Array = _vorm[i - EERSTE][0]
	var nrm: PackedVector3Array = _vorm[i - EERSTE][1]
	for j in range(0, pts.size(), 3):
		var vak: Array = uit[BootSchade._vak((pts[j].x + pts[j + 1].x + pts[j + 2].x) / 3.0)]
		for q in 3:
			vak[0].append(pts[j + q])
			vak[1].append(nrm[j + q])
	return {"lak": uit}


# ------------------------------------------------------------------ vorm
static func _vlak(pts: PackedVector3Array, nrm: PackedVector3Array, q: Array, n: Array) -> void:
	for d: Array in [[0, 1, 2], [0, 2, 3]]:
		var om: bool = (q[d[1]] - q[d[0]]).cross(q[d[2]] - q[d[0]]).dot(n[d[0]]) > 0.0      # met de klok mee = voorkant
		for j: int in ([d[0], d[2], d[1]] if om else d):
			pts.append(q[j])
			nrm.append(n[j])


static func _buis(pts: PackedVector3Array, nrm: PackedVector3Array, x0: float, x1: float, r0: float, r1: float) -> void:
	var delen := ceili((x1 - x0) / STUKJE)
	for h in HOEKEN:
		var n0 := Vector3(0, cos(TAU * h / HOEKEN), sin(TAU * h / HOEKEN))
		var n1 := Vector3(0, cos(TAU * (h + 1) / HOEKEN), sin(TAU * (h + 1) / HOEKEN))
		for i in delen:
			var f0 := float(i) / delen
			var f1 := float(i + 1) / delen
			var a := Vector3(lerpf(x0, x1, f0), 0, 0)
			var b := Vector3(lerpf(x0, x1, f1), 0, 0)
			_vlak(pts, nrm, [a + n0 * lerpf(r0, r1, f0), a + n1 * lerpf(r0, r1, f0), b + n1 * lerpf(r0, r1, f1), b + n0 * lerpf(r0, r1, f1)], [n0, n1, n1, n0])
		for e: Array in [[x0, r0, Vector3.LEFT], [x1, r1, Vector3.RIGHT]]:
			var c := Vector3(e[0], 0, 0)
			_vlak(pts, nrm, [c, c + n0 * e[1], c + n1 * e[1], c], [e[2], e[2], e[2], e[2]])


## Het blad van de riem: een platte plank met ronde zijkanten.
static func _blad(pts: PackedVector3Array, nrm: PackedVector3Array, x0: float, x1: float, half: Vector2) -> void:
	var rond := []
	for h in HOEKEN:
		var w := TAU * h / HOEKEN
		var z := signf(sin(w)) * (half.y - half.x) if absf(sin(w)) > 0.01 else 0.0
		rond.append([Vector3(0, half.x * cos(w), z + half.x * sin(w)), Vector3(0, cos(w), sin(w))])
	var delen := ceili((x1 - x0) / STUKJE)
	for h in HOEKEN:
		var p0: Vector3 = rond[h][0]
		var p1: Vector3 = rond[(h + 1) % HOEKEN][0]
		for i in delen:
			var a := Vector3(lerpf(x0, x1, float(i) / delen), 0, 0)
			var b := Vector3(lerpf(x0, x1, float(i + 1) / delen), 0, 0)
			_vlak(pts, nrm, [a + p0, a + p1, b + p1, b + p0], [rond[h][1], rond[(h + 1) % HOEKEN][1], rond[(h + 1) % HOEKEN][1], rond[h][1]])
		for e: Array in [[x0, Vector3.LEFT], [x1, Vector3.RIGHT]]:
			var c := Vector3(e[0], 0, 0)
			_vlak(pts, nrm, [c, c + p0, c + p1, c], [e[1], e[1], e[1], e[1]])
