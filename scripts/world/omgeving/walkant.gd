class_name Walkant
extends RefCounted
## Laat het land precies bij de beschoeiing ophouden (data/omgeving/wal.json, zie tools/omgeving/maak_wal.py). De hoogtekaart heeft
## een punt om de 2 m en liep daardoor als een modderrand buiten de planken door. Nu zakt de grond aan de waterkant weg en ligt er
## aan de landkant een smalle strook tot aan de planken. Alleen beeld: varen, lopen en golven rekenen met LakeData.

const BREED := 3.2          # m, strook aan de landkant; breder dan een vakje van de hoogtekaart
const BUITEN := 4.5         # m, zo ver zakt de grond aan de waterkant weg
const DIEP := -1.3
const LAAG := 0.24          # m boven het water, net onder de bovenkant van de planken (0,30)
const VAK := 200.0

var lijnen: Array[PackedVector2Array] = []


func _init() -> void:
	var pad := Kaart.map(OmgevingData.kaart) + "wal.json"
	if not FileAccess.file_exists(pad):
		return
	for l: Array in JSON.parse_string(FileAccess.get_file_as_string(pad))["lijnen"]:
		var v := PackedVector2Array()
		for i in range(0, l.size(), 2):
			v.append(Vector2(l[i], l[i + 1]))
		lijnen.append(v)


## Verlaagt de punten van de hoogtekaart net buiten de beschoeiing. site: het terrein van Maasgroep 18 heeft een eigen kade.
func verlaag(h: PackedFloat32Array, site: MaasgroepSite, lake: LakeData) -> void:
	var n := OmgevingData.FIJN_N
	var stap := OmgevingData.FIJN_STAP
	var beste := {}      # punt -> [afstand, aan de waterkant]
	for v in lijnen:
		for i in v.size() - 1:
			var a := v[i]
			var b := v[i + 1]
			var r := (b - a).normalized()
			var links := Vector2(r.y, -r.x)
			var lo := (a.min(b) - Vector2.ONE * (BUITEN - OmgevingData.FIJN_HALF)) / stap
			var hi := (a.max(b) + Vector2.ONE * (BUITEN + OmgevingData.FIJN_HALF)) / stap
			for y in range(maxi(ceili(lo.y), 0), mini(floori(hi.y), n - 1) + 1):
				for x in range(maxi(ceili(lo.x), 0), mini(floori(hi.x), n - 1) + 1):
					var p := Vector2(x, y) * stap - Vector2.ONE * OmgevingData.FIJN_HALF
					var q := Geometry2D.get_closest_point_to_segment(p, a, b)
					var d := p.distance_to(q)
					var k := y * n + x
					if d < BUITEN and (not beste.has(k) or d < beste[k][0] - 0.001):
						beste[k] = [d, (p - q).dot(links) < 0.0, p]
	for k: int in beste:
		var p: Vector2 = beste[k][2]
		if beste[k][1] and not site.contains(p.x, p.y, 1.0) and lake.land_sdf(p.x, p.y) < 6.0:      # voorbij het eind van een stuk kan het weer land zijn
			h[k] = minf(h[k], DIEP)


## De strook langs de landkant, per vak een mesh.
func bouw(ouder: Node3D, site: MaasgroepSite, grond: ShaderMaterial) -> void:
	var mat: ShaderMaterial = grond.duplicate()
	mat.set_shader_parameter("u_strook", true)
	var vakken := {}
	for v in lijnen:
		var dicht := v[0].distance_to(v[-1]) < 0.3
		var naar := PackedVector2Array()      # verstekrichting naar het land, per hoek
		for i in v.size():
			var voor := (v[i] - v[i - 1]).normalized() if i > 0 else Vector2.ZERO
			var na := (v[i + 1] - v[i]).normalized() if i < v.size() - 1 else Vector2.ZERO
			if dicht and i == 0:
				voor = (v[-1] - v[-2]).normalized()
			if dicht and i == v.size() - 1:
				na = (v[1] - v[0]).normalized()
			var r := (voor + na).normalized()
			var m := Vector2(r.y, -r.x)
			var haaks := Vector2(na.y, -na.x) if na != Vector2.ZERO else Vector2(voor.y, -voor.x)
			naar.append(m / maxf(m.dot(haaks), 0.6))
		for i in v.size() - 1:
			var stukken := maxi(1, ceili(v[i].distance_to(v[i + 1]) / 2.0))
			for s in stukken:
				var a := v[i].lerp(v[i + 1], float(s) / stukken)
				var b := v[i].lerp(v[i + 1], float(s + 1) / stukken)
				if site.contains(a.x, a.y, 1.0) or site.contains(b.x, b.y, 1.0):
					continue
				var a2 := a + naar[i].lerp(naar[i + 1], float(s) / stukken) * BREED
				var b2 := b + naar[i].lerp(naar[i + 1], float(s + 1) / stukken) * BREED
				var k := Vector2i((a / VAK).floor())
				# de binnenrand duikt onder de grond, zodat er geen naad te zien is
				var p := [_punt(a, 0.0), _punt(b, 0.0), _punt(b2, -0.06), _punt(a2, -0.06)]
				var lijst: PackedVector3Array = vakken.get(k, PackedVector3Array())
				lijst.append_array([p[0], p[1], p[2], p[0], p[2], p[3]])
				vakken[k] = lijst
	for k: Vector2i in vakken:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = vakken[k]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 900.0
		ouder.add_child(mi)


static func _punt(p: Vector2, extra: float) -> Vector3:
	return Vector3(p.x, maxf(OmgevingData.hoogte(p.x, p.y) + 0.03, LAAG) + extra, p.y)
