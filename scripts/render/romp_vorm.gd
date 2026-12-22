class_name RompVorm
extends RefCounted
## De echte vorm van een vletromp, met deuken. Een deuk is een vloeiende kuil: hoeveel een punt opschuift hangt alleen af van
## waar het zit, dus romp, berghout, dolboord en binnenkant blijven op elkaar aansluiten en er komen geen gaten in.
## Grote platen worden rond een deuk plaatselijk fijner verdeeld; de rest van het model blijft zoals het was.
## Alles hier is rekenwerk zonder scène en mag op een andere kern draaien. Elke boot met deuken krijgt een eigen mesh; de
## gedeelde basis verandert nooit.
##
## Een deuk: {"p": [x, y, z], "n": [x, y, z] naar buiten, "r": straal in m, "diep": m, "zaad": int}, boot-lokaal.

const VAK := 0.25                  # m, vakken langs de boot om snel de driehoeken bij een deuk te vinden
const VAKKEN := 26
const FIJN := 6.0                  # rond een deuk zijn de randen hoogstens straal / FIJN lang
const FIJN_MIN := 0.018            # m
const DIEPST := 24                 # noodrem; buren verdelen een gedeelde rand altijd gelijk, dus hier mag hij nooit aan komen
const LOD_VER := 0.02              # m: een lichtere versie kent de fijne verdeling niet, dus pas als 2 cm nog één beeldpunt is (circa 18 m)

static var _index := {}            # mesh-id en oppervlak -> Array[PackedInt32Array] (begin van elke driehoek, per vak)
static var _arrays := {}           # mesh-id en oppervlak -> arrays van de gave mesh
static var _slot := Mutex.new()


# ------------------------------------------------------------------ de vorm
## Deuken als losse kuilen [punt, normaal, straal, diepte]. Een klap maakt geen zuivere kom: naast de grote kuil zitten er
## twee kleinere in, op een plek die bij het zaad van de deuk hoort.
static func kuilen(deuken: Array) -> Array:
	var uit := []
	for d: Dictionary in deuken:
		var p := vec(d["p"])
		var n := vec(d["n"]).normalized()
		var r := float(d["r"])
		var diep := float(d["diep"])
		var a := Vector3.UP.cross(n)
		a = a.normalized() if a.length() > 0.1 else Vector3.RIGHT
		var b := n.cross(a)
		uit.append([p, n, r, diep * 0.80])
		var h := float(int(d["zaad"]) % 628) * 0.01
		for k in 2:
			var w := h + k * 2.4
			uit.append([p + (a * cos(w) + b * sin(w)) * r * 0.34, n, r * (0.52 - 0.12 * k), diep * 0.26])
	return uit


static func vec(a: Variant) -> Vector3:
	return a if a is Vector3 else Vector3(a[0], a[1], a[2])


## Waar komt punt q terecht, en hoe staat de romp daar dan? -> [punt, normaal]
static func duw(q: Vector3, n: Vector3, kuil: Array) -> Array:
	var u := Vector3.ZERO
	var m := n
	for k: Array in kuil:
		var d: Vector3 = q - k[0]
		var rr: float = k[2] * k[2]
		var s := d.length_squared() / rr
		if s >= 1.0:
			continue
		var kn: Vector3 = k[1]
		var kant := _kant(q, k[0], kn)
		var e := (1.0 - s) * kant
		u -= kn * (k[3] * e * (1.0 - s))
		m += d * (-4.0 * k[3] * e / rr) * kn.dot(n)      # helling van de kuil
	return [q + u, m.normalized()]


## Vlak bij de boeg liggen beide boorden binnen de straal: een klap op stuurboord duwt bakboord niet naar buiten.
static func _kant(q: Vector3, p: Vector3, n: Vector3) -> float:
	if absf(n.z) < 0.35 or absf(p.z) < 0.03:
		return 1.0
	return smoothstep(0.0, minf(0.06, absf(p.z)), q.z * signf(p.z))


static func bij_deuk(a: Vector3, b: Vector3, kuil: Array) -> float:
	var kleinst := INF
	for k: Array in kuil:
		if Geometry3D.get_closest_point_to_segment(k[0], a, b).distance_squared_to(k[0]) < k[2] * k[2]:
			kleinst = minf(kleinst, maxf(FIJN_MIN, k[2] / FIJN))
	return kleinst


## Ligt de deuk midden op een grote plaat, zonder een rand te raken? Dan komt er een punt in het midden van de plaat bij.
static func _middenin(a: Vector3, b: Vector3, c: Vector3, kuil: Array) -> bool:
	var m := (a + b + c) / 3.0
	var groot := maxf(m.distance_squared_to(a), maxf(m.distance_squared_to(b), m.distance_squared_to(c)))
	for k: Array in kuil:
		if groot < pow(maxf(FIJN_MIN, k[2] / FIJN), 2.0) or m.distance_to(k[0]) > sqrt(groot) + k[2]:
			continue
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-14:
			continue
		n = n.normalized()
		var q: Vector3 = k[0] - n * n.dot(k[0] - a)
		if q.distance_to(k[0]) < k[2] and n.dot((b - a).cross(q - a)) >= 0.0 and n.dot((c - b).cross(q - b)) >= 0.0 and n.dot((a - c).cross(q - c)) >= 0.0:
			return true
	return false


# ------------------------------------------------------------------ losse driehoeken (naam en schrammen op de romp)
## Verdeel driehoeken precies zoals de romp eronder en buig ze mee, til m erboven. Daarna mag het fijner (hoogstens rand m),
## maar dan op dezelfde platte stukjes: zo ligt er nooit een hoekje onder de romp.
## -> [punten, normalen, de punten op de gave romp]
static func op_huid(punten: PackedVector3Array, normalen: PackedVector3Array, kuil: Array, til: float, rand := INF) -> Array:
	var uit := PackedVector3Array()
	var un := PackedVector3Array()
	var vlak := PackedVector3Array()
	var stapel := []
	var fijner := []
	var alle := kuil
	for i in range(0, punten.size(), 3):
		var mid := (punten[i] + punten[i + 1] + punten[i + 2]) / 3.0
		var groot := sqrt(maxf(mid.distance_squared_to(punten[i]), maxf(mid.distance_squared_to(punten[i + 1]), mid.distance_squared_to(punten[i + 2]))))
		kuil = []
		for k: Array in alle:
			if mid.distance_to(k[0]) < k[2] + groot + 0.001:
				kuil.append(k)
		stapel.append([punten[i], punten[i + 1], punten[i + 2], normalen[i], normalen[i + 1], normalen[i + 2], 0])
		while not stapel.is_empty():
			var t: Array = stapel.pop_back()
			if not kuil.is_empty() and t[6] < DIEPST:
				var m := [false, false, false]
				for e in 3:
					m[e] = t[e].distance_to(t[(e + 1) % 3]) > bij_deuk(t[e], t[(e + 1) % 3], kuil)
				if m[0] or m[1] or m[2]:
					_splits(t, m, stapel)
					continue
				if _middenin(t[0], t[1], t[2], kuil):
					var mp: Vector3 = (t[0] + t[1] + t[2]) / 3.0
					var mn: Vector3 = (t[3] + t[4] + t[5]).normalized()
					for e in 3:
						stapel.append([t[e], t[(e + 1) % 3], mp, t[3 + e], t[3 + (e + 1) % 3], mn, int(t[6]) + 1])
					continue
			# de drie hoeken staan vast; verder alles recht ertussen
			var f := [t[0], t[1], t[2], [], [], []]
			for e in 3:
				f[3 + e] = duw(t[e], t[3 + e], kuil) if not kuil.is_empty() else [t[e], t[3 + e]]
			fijner.append([f, 0])
			while not fijner.is_empty():
				var g: Array = fijner.pop_back()
				var h: Array = g[0]
				var m := [false, false, false]
				if g[1] < 6:
					for e in 3:
						m[e] = h[e].distance_to(h[(e + 1) % 3]) > rand
				if m[0] or m[1] or m[2]:
					for e in 3:
						h.append((h[e] + h[(e + 1) % 3]) * 0.5)
					var hoek := [h[0], h[1], h[2], h[6], h[7], h[8]]
					var bij := [h[3], h[4], h[5]]
					for e in 3:
						var x: Array = h[3 + e]
						var y: Array = h[3 + (e + 1) % 3]
						bij.append([(x[0] + y[0]) * 0.5, (x[1] + y[1]).normalized()])
					for s: Array in _patroon(m):
						fijner.append([[hoek[s[0]], hoek[s[1]], hoek[s[2]], bij[s[0]], bij[s[1]], bij[s[2]]], int(g[1]) + 1])
					continue
				for e in 3:
					var w: Array = h[3 + e]
					vlak.append(h[e])
					un.append(w[1])
					uit.append(w[0] + w[1] * til)
	return [uit, un, vlak]


static func _splits(t: Array, m: Array, stapel: Array) -> void:
	var w := []
	var wn := []
	for e in 3:
		w.append((t[e] + t[(e + 1) % 3]) * 0.5)
		wn.append((t[3 + e] + t[3 + (e + 1) % 3]).normalized())
	for s: Array in _patroon(m):
		var nieuw := []
		var nn := []
		for j: int in s:
			nieuw.append(t[j] if j < 3 else w[j - 3])
			nn.append(t[3 + j] if j < 3 else wn[j - 3])
		stapel.append(nieuw + nn + [int(t[6]) + 1])


## Welke stukken blijven over als deze randen doormidden gaan? 0-2 = hoeken, 3-5 = midden van rand 0-1, 1-2, 2-0.
static func _patroon(m: Array) -> Array:
	match int(m[0]) + int(m[1]) * 2 + int(m[2]) * 4:
		1: return [[0, 3, 2], [3, 1, 2]]
		2: return [[1, 4, 0], [4, 2, 0]]
		4: return [[2, 5, 1], [5, 0, 1]]
		3: return [[3, 1, 4], [0, 3, 4], [0, 4, 2]]
		6: return [[4, 2, 5], [1, 4, 5], [1, 5, 0]]
		5: return [[5, 0, 3], [2, 5, 3], [2, 3, 1]]
		7: return [[0, 3, 5], [3, 1, 4], [5, 4, 2], [3, 4, 5]]
	return [[0, 1, 2]]


# ------------------------------------------------------------------ de romp zelf
## Arrays van de gave mesh, één keer gelezen (dat gaat langs de videokaart, dus op de hoofdlijn en één keer per model).
static func lees(mesh: Mesh, s: int) -> Array:
	var k := "%d_%d" % [mesh.get_instance_id(), s]
	if not _arrays.has(k):
		_arrays[k] = mesh.surface_get_arrays(s)
	return _arrays[k]


## Driehoeken per vak van oppervlak s. Reken dit één keer uit; daarna is een deuk zoeken gratis.
static func _vakken(k: String, a: Array) -> Array:
	_slot.lock()
	if not _index.has(k):
		var uit: Array[PackedInt32Array] = []
		uit.resize(VAKKEN)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):
			var x0 := v[ix[t]].x
			var x1 := x0
			for j in [1, 2]:
				x0 = minf(x0, v[ix[t + j]].x)
				x1 = maxf(x1, v[ix[t + j]].x)
			for i in range(_vak(x0), _vak(x1) + 1):
				uit[i].append(t)
		_index[k] = uit
	var u: Array = _index[k]
	_slot.unlock()
	return u


static func _vak(x: float) -> int:
	return clampi(floori(x / VAK) + VAKKEN / 2, 0, VAKKEN - 1)


## De arrays van een oppervlak met deuken, of [] als er hier geen enkele deuk zit.
static func vervorm(sleutel: String, bron: Array, kuil: Array, fijn := true) -> Array:
	var vak := _vakken(sleutel, bron)
	var v0: PackedVector3Array = bron[Mesh.ARRAY_VERTEX]
	var n0: PackedVector3Array = bron[Mesh.ARRAY_NORMAL]
	var ix0: PackedInt32Array = bron[Mesh.ARRAY_INDEX]
	var raak := {}      # driehoek -> de kuilen die erbij in de buurt liggen (de rest kan hem nooit raken)
	for k: Array in kuil:
		for i in range(_vak(k[0].x - k[2]), _vak(k[0].x + k[2]) + 1):
			for t: int in vak[i]:
				if raak.has(t) and is_same(raak[t][-1], k):      # een driehoek kan in twee vakken staan
					continue
				var a := v0[ix0[t]]
				var b := v0[ix0[t + 1]]
				var c := v0[ix0[t + 2]]
				var mid := (a + b + c) / 3.0
				var groot := sqrt(maxf(mid.distance_squared_to(a), maxf(mid.distance_squared_to(b), mid.distance_squared_to(c))))
				if mid.distance_to(k[0]) < k[2] + groot:
					if raak.has(t):
						raak[t].append(k)
					else:
						raak[t] = [k]
	if raak.is_empty():
		return []
	var v := v0.duplicate()
	var n := n0.duplicate()
	var ix := ix0.duplicate()
	var tan: PackedFloat32Array = bron[Mesh.ARRAY_TANGENT].duplicate() if bron[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var kleur: PackedColorArray = bron[Mesh.ARRAY_COLOR].duplicate() if bron[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var uv: PackedVector2Array = bron[Mesh.ARRAY_TEX_UV].duplicate() if bron[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var midden := {}      # rand (twee hoekpunten) -> nieuw punt
	var doen := {}
	for t: int in raak:
		var bij: Array = raak[t]
		var stapel := [[ix0[t], ix0[t + 1], ix0[t + 2], 0]]
		var eerste := true
		while not stapel.is_empty():
			var q: Array = stapel.pop_back()
			var m := [false, false, false]
			var iets := false
			if fijn and q[3] < DIEPST:
				for e in 3:
					var a := v[q[e]]
					var b := v[q[(e + 1) % 3]]
					m[e] = a.distance_to(b) > bij_deuk(a, b, bij)
					iets = iets or m[e]
			if iets:
				var h: Array = [q[0], q[1], q[2], -1, -1, -1]
				for e in 3:
					if not m[e]:
						continue
					var i: int = q[e]
					var j: int = q[(e + 1) % 3]
					var r := Vector2i(mini(i, j), maxi(i, j))
					if not midden.has(r):
						midden[r] = v.size()
						v.append((v[i] + v[j]) * 0.5)
						n.append((n[i] + n[j]).normalized())
						if not uv.is_empty():
							uv.append((uv[i] + uv[j]) * 0.5)
						if not kleur.is_empty():
							kleur.append(kleur[i].lerp(kleur[j], 0.5))
						if not tan.is_empty():
							for c in 4:
								tan.append((tan[i * 4 + c] + tan[j * 4 + c]) * 0.5 if c < 3 else tan[i * 4 + 3])
					h[3 + e] = midden[r]
				for s: Array in _patroon(m):
					stapel.append([h[s[0]], h[s[1]], h[s[2]], int(q[3]) + 1])
				continue
			if fijn and q[3] < DIEPST and _middenin(v[q[0]], v[q[1]], v[q[2]], bij):
				var mi := v.size()
				var i0: int = q[0]
				var i1: int = q[1]
				var i2: int = q[2]
				v.append((v[i0] + v[i1] + v[i2]) / 3.0)
				n.append((n[i0] + n[i1] + n[i2]).normalized())
				if not uv.is_empty():
					uv.append((uv[i0] + uv[i1] + uv[i2]) / 3.0)
				if not kleur.is_empty():
					kleur.append(kleur[i0])
				if not tan.is_empty():
					for c in 4:
						tan.append(tan[i0 * 4 + c])
				for e in 3:
					stapel.append([q[e], q[(e + 1) % 3], mi, int(q[3]) + 1])
				continue
			for e in 3:
				doen[q[e]] = true
				if eerste:
					ix[t + e] = q[e]
				else:
					ix.append(q[e])
			eerste = false
	for i: int in doen:
		var q := duw(v[i], n[i], kuil)
		v[i] = q[0]
		n[i] = q[1]
	var uit := bron.duplicate()
	uit[Mesh.ARRAY_VERTEX] = v
	uit[Mesh.ARRAY_NORMAL] = n
	uit[Mesh.ARRAY_INDEX] = ix
	if not uv.is_empty():
		uit[Mesh.ARRAY_TEX_UV] = uv
	if not kleur.is_empty():
		uit[Mesh.ARRAY_COLOR] = kleur
	if not tan.is_empty():
		uit[Mesh.ARRAY_TANGENT] = tan
	return uit


## Alles wat bij een deuk meebuigt, als werk voor een andere kern: [{mi, mesh, vlak: [arrays per oppervlak]}].
## Het beslag in vfit schuift mee zonder fijnere verdeling, anders steekt het door de ingedeukte romp naar buiten.
static func werk(groep: Node3D) -> Array:
	var uit := []
	for naam: String in ["vhull", "vhull_lo", "vfit", "Berghout", "Dolboord"]:
		var mi := groep.find_child(naam, true, false) as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if not mi.has_meta("gaaf"):
			mi.set_meta("gaaf", mi.mesh)
		var mesh: Mesh = mi.get_meta("gaaf")
		var vlak := []
		var fijn := []
		for s in mesh.get_surface_count():
			vlak.append(lees(mesh, s))
			fijn.append(naam != "vfit" or mi.get_surface_override_material(s) == BoatMaterials.haal("casco_binnen"))
		uit.append({"mi": mi, "mesh": mesh, "vlak": vlak, "fijn": fijn})
	return uit


## Rekenwerk (elke kern). Vult per onderdeel "nieuw": arrays per oppervlak, [] = onveranderd.
static func reken(klus: Array, deuken: Array) -> void:
	var kuil := kuilen(deuken)
	for w: Dictionary in klus:
		var nieuw := []
		var vlak: Array = w["vlak"]
		for s in vlak.size():
			nieuw.append(vervorm("%d_%d" % [(w["mesh"] as Mesh).get_instance_id(), s], vlak[s], kuil, w["fijn"][s]) if not kuil.is_empty() else [])
		w["nieuw"] = nieuw


## Zet de uitkomst op de boot (hoofdlijn). Zonder deuken komt de gedeelde, gave mesh terug.
static func zet(klus: Array) -> void:
	for w: Dictionary in klus:
		if not is_instance_valid(w["mi"]):
			continue
		var mi: MeshInstance3D = w["mi"]
		var bron: Mesh = w["mesh"]
		var nieuw: Array = w["nieuw"]
		if nieuw.all(func(a: Array) -> bool: return a.is_empty()):
			mi.mesh = bron
			continue
		var mat := []
		for s in mi.get_surface_override_material_count():
			mat.append(mi.get_surface_override_material(s))
		var m := ArrayMesh.new()
		m.resource_name = bron.resource_name
		for s in bron.get_surface_count():
			var a: Array = nieuw[s] if not (nieuw[s] as Array).is_empty() else lees(bron, s)
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods(bron, s))
			m.surface_set_material(s, bron.surface_get_material(s))
		mi.mesh = m
		for s in mat.size():
			mi.set_surface_override_material(s, mat[s])


static var _lods := {}

## De lichtere versies voor op afstand (MeshLod) blijven bruikbaar: ze gebruiken dezelfde punten, en die zijn meegebogen.
static func lods(bron: Mesh, s: int) -> Dictionary:
	if DisplayServer.get_name() == "headless":
		return {}
	var k := "%d_%d" % [bron.get_instance_id(), s]
	if not _lods.has(k):
		var uit := {}
		var d := RenderingServer.mesh_get_surface(bron.get_rid(), s)
		var klein := int(d.get("vertex_count", 0)) <= 65536
		for l: Dictionary in d.get("lods", []):
			var b: PackedByteArray = l["index_data"]
			var ix := PackedInt32Array()
			if klein:
				ix.resize(b.size() / 2)
				for i in ix.size():
					ix[i] = b.decode_u16(i * 2)
			else:
				ix = b.to_int32_array()
			uit[maxf(float(l["edge_length"]), LOD_VER + uit.size() * 0.004)] = ix
		_lods[k] = uit
	return _lods[k]
