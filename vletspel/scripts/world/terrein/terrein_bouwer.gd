class_name TerreinBouwer
extends RefCounted
## Verzamelt vlakken per materiaal en maakt er één mesh per materiaal van. Assen: x = richting water, z = richting Aeolus.
## Elk vlak krijgt UV = (meters langs de nerf, meters dwars) en UV2.x = eigen getal per stuk, voor het houtmateriaal.

var facet := {}              # materiaal -> afschuining van de randen (m)
var nerf := Vector3.UP       # nerfrichting voor losse vlakken

var _st := {}
var _stuk := 0.0

func _s(m: Material) -> SurfaceTool:
	if not _st.has(m):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[m] = s
	return _st[m]

func vlak(p: Array, n: Vector3, m: Material, nn: Array = []) -> void:
	_stuk = fposmod(_stuk + 0.6180339, 1.0)
	_vlak(p, n, m, nn)

func _vlak(p: Array, n: Vector3, m: Material, nn: Array = []) -> void:
	var s := _s(m)
	var la := nerf - n * nerf.dot(n)
	if la.length_squared() < 0.01:
		la = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT)
	la = la.normalized()
	var dw := n.cross(la)
	for i in range(1, p.size() - 1):
		var ids := [0, i, i + 1]
		var k: Vector3 = (p[i] - p[0]).cross(p[i + 1] - p[0])
		if k.length_squared() < 1e-14:
			continue
		if k.dot(n) > 0.0:
			ids = [0, i + 1, i]
		for q in ids:
			s.set_normal(nn[q] if nn.size() > 0 else n)
			s.set_uv(Vector2(p[q].dot(la), p[q].dot(dw)))
			s.set_uv2(Vector2(_stuk, 0.0))
			s.add_vertex(p[q])

func doos(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, m: Material) -> void:
	balk_as(Vector3((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), Vector3(absf(x1 - x0) / 2, 0, 0), Vector3(0, absf(y1 - y0) / 2, 0), Vector3(0, 0, absf(z1 - z0) / 2), m)

## Balk met halve assen a, b, d. De nerf loopt over de langste as; hout krijgt afgeschuinde randen.
func balk_as(c: Vector3, a: Vector3, b: Vector3, d: Vector3, m: Material) -> void:
	_stuk = fposmod(_stuk + 0.6180339, 1.0)
	var oud := nerf
	nerf = a
	if b.length() > nerf.length():
		nerf = b
	if d.length() > nerf.length():
		nerf = d
	nerf = nerf.normalized()
	var ax := [a, b, d]
	var f: float = minf(facet.get(m, 0.0), minf(a.length(), minf(b.length(), d.length())) * 0.45)
	for i in 3:
		var q: Vector3 = ax[i]
		var r: Vector3 = ax[(i + 1) % 3]
		var s: Vector3 = ax[(i + 2) % 3]
		if q.length() < 1e-6 or r.length() < 1e-6 or s.length() < 1e-6:
			continue
		var qn := q.normalized()
		var rn := r.normalized()
		var r1 := r - rn * f
		var s1 := s - s.normalized() * f
		for t in [1.0, -1.0]:
			var mid: Vector3 = c + q * t
			_vlak([mid - r1 - s1, mid + r1 - s1, mid + r1 + s1, mid - r1 + s1], qn * t, m)
			if f > 0.0:
				# schuine rand tussen vlak q en vlak r
				for u in [1.0, -1.0]:
					var e0: Vector3 = c + q * t + r1 * u
					var e1: Vector3 = c + (q - qn * f) * t + r * u
					_vlak([e0 - s1, e0 + s1, e1 + s1, e1 - s1], (qn * t + rn * u).normalized(), m)
	if f > 0.0:
		var an := a.normalized() * f
		var bn := b.normalized() * f
		var dn := d.normalized() * f
		for i in [1.0, -1.0]:
			for j in [1.0, -1.0]:
				for k in [1.0, -1.0]:
					var h: Vector3 = c + a * i + b * j + d * k
					_vlak([h - bn * j - dn * k, h - an * i - dn * k, h - an * i - bn * j], (an * i + bn * j + dn * k).normalized(), m)
	nerf = oud

func balk(p: Vector3, q: Vector3, br: float, ho: float, m: Material, op := Vector3.UP) -> void:
	var l := q - p
	var zij := l.cross(op)
	if zij.length() < 1e-4:
		zij = l.cross(Vector3.RIGHT)
	zij = zij.normalized()
	var o := zij.cross(l).normalized()
	balk_as((p + q) / 2, l / 2, o * ho / 2, zij * br / 2, m)

func buis(p: Vector3, q: Vector3, r0: float, r1: float, m: Material, n := 14) -> void:
	var l := (q - p).normalized()
	var a := l.cross(Vector3.UP if absf(l.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := l.cross(a)
	var oud := nerf
	nerf = l
	for i in n:
		var u0 := TAU * i / n
		var u1 := TAU * (i + 1) / n
		var n0 := a * cos(u0) + b * sin(u0)
		var n1 := a * cos(u1) + b * sin(u1)
		_vlak([p + n0 * r0, p + n1 * r0, q + n1 * r1, q + n0 * r1], (n0 + n1).normalized(), m, [n0, n1, n1, n0])
		_vlak([q, q + n0 * r1, q + n1 * r1], l, m)
	nerf = oud

## Golfplaat vanaf hoek p: golven naast elkaar over `breed`, aflopend over `helling`.
func golf(p: Vector3, breed: Vector3, helling: Vector3, m: Material) -> void:
	var r := breed.normalized()
	var up := helling.cross(r).normalized()
	if up.y < 0.0:
		up = -up
	var steek := 0.146
	var n := int(breed.length() / steek * (8.0 if Grafisch.wil("detail") else 4.0))
	var pr: Array = []
	for i in n + 1:
		var x := breed.length() * float(i) / n
		var f := x / steek * TAU
		pr.append([p + r * x + up * 0.024 * cos(f), (up + r * 0.024 * TAU / steek * sin(f)).normalized()])
	for i in n:
		_vlak([pr[i][0], pr[i + 1][0], pr[i + 1][0] + helling, pr[i][0] + helling], up, m, [pr[i][1], pr[i + 1][1], pr[i + 1][1], pr[i][1]])

func klaar(ouder: Node3D, schaduw := true) -> void:
	for m in _st:
		var mi := MeshInstance3D.new()
		mi.mesh = MeshLod.maak(_st[m].commit())
		mi.material_override = m
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		if not schaduw:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ouder.add_child(mi)
	_st.clear()
