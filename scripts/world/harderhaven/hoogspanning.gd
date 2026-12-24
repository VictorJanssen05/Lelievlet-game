class_name Hoogspanning
extends RefCounted
## De hoogspanningsleiding over het Veluwemeer: vier masten staan op eigen stenen eilandjes in het water. Plekken uit de
## luchtfoto, hoogte (55 m) uit de AHN; de indeling van het vakwerk is vereenvoudigd. Draden hangen boven de 20 m.

const MASTEN := [Vector2(-48.0, -1228.0), Vector2(200.0, -970.0), Vector2(450.0, -710.0), Vector2(728.0, -424.0), Vector2(1004.0, -136.0), Vector2(1281.0, 152.0)]
const HOOG := 55.0
const ARMEN := [[31.0, 13.6], [42.0, 9.6]]      # hoogte, halve lengte
const VAN_VER := 260.0                           # m
const VOET := 5.6                                # halve maat van de voet


static func botsing() -> Array:
	var uit: Array = []
	for p: Vector2 in MASTEN.slice(1, 5):
		uit.append({"a": p, "b": p, "r": 6.0, "mat": "beton"})
	return uit


static func bouw(ouder: Node3D, lake: LakeData) -> void:
	var g := Node3D.new()
	g.name = "Hoogspanning"
	ouder.add_child(g)
	var staal := TerreinMaterialen.std(Color(0.52, 0.55, 0.56), 0.55, 0.5)
	for i in MASTEN.size():
		var p: Vector2 = MASTEN[i]
		var langs: Vector2 = (MASTEN[mini(i + 1, MASTEN.size() - 1)] - MASTEN[maxi(i - 1, 0)] as Vector2).normalized()
		var h := OmgevingData.hoogte_in(lake._hoogte, p.x, p.y) if not lake._hoogte.is_empty() else 0.5
		var m := Node3D.new()
		m.position = Vector3(p.x, h - 0.3, p.y)
		m.rotation.y = -atan2(langs.y, langs.x)
		g.add_child(m)
		# van dichtbij het echte vakwerk, van ver dikkere staven: anders zijn ze dunner dan een pixel en valt de mast weg
		for ver: bool in [false, true]:
			var n := Node3D.new()
			m.add_child(n)
			var tb := TerreinBouwer.new()
			_mast(tb, staal, 3.0 if ver else 1.0)
			tb.klaar(n, not ver)
			for mi: Node in n.get_children():
				if mi is GeometryInstance3D:
					(mi as GeometryInstance3D).set("visibility_range_begin" if ver else "visibility_range_end", VAN_VER)
	_draden(g)


static func _half(y: float) -> float:      # halve breedte van de mast op hoogte y
	return lerpf(VOET, 1.15, y / 28.0) if y < 28.0 else lerpf(1.15, 0.25, (y - 28.0) / (HOOG - 28.0))


static func _mast(tb: TerreinBouwer, staal: Material, maal := 1.0) -> void:
	var trap := [0.0, 7.0, 13.0, 18.0, 22.0, 25.5, 28.0, 31.0, 34.5, 38.0, 42.0, 46.0, 50.0, HOOG]
	var hoek := [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]
	for k in trap.size() - 1:
		var y0: float = trap[k]
		var y1: float = trap[k + 1]
		var a := _half(y0)
		var b := _half(y1)
		var dik := (0.22 if y0 < 20.0 else 0.13) * maal
		for i in 4:
			var p: Vector2 = hoek[i]
			var q: Vector2 = hoek[(i + 1) % 4]
			var p0 := Vector3(p.x * a, y0, p.y * a)
			var q0 := Vector3(q.x * a, y0, q.y * a)
			var p1 := Vector3(p.x * b, y1, p.y * b)
			var q1 := Vector3(q.x * b, y1, q.y * b)
			tb.balk(p0, p1, dik, dik, staal, Vector3.RIGHT)
			tb.balk(p0, q1, dik * 0.55, dik * 0.55, staal)
			tb.balk(q0, p1, dik * 0.55, dik * 0.55, staal)
			tb.balk(p1, q1, dik * 0.55, dik * 0.55, staal)
	for arm: Array in ARMEN:
		var y: float = arm[0]
		var l: float = arm[1]
		for z: float in [-1.0, 1.0]:
			var punt := Vector3(0.0, y + 0.3, z * l)
			for x: float in [-1.0, 1.0]:
				var h := _half(y)
				tb.balk(Vector3(x * h, y, z * h), punt, 0.13 * maal, 0.13 * maal, staal)
				tb.balk(Vector3(x * _half(y + 2.2), y + 2.2, z * _half(y + 2.2)), punt, 0.11 * maal, 0.11 * maal, staal)
				for f: float in ([0.25, 0.5, 0.75] if maal < 2.0 else []):
					var o := Vector3(x * h, y, z * h).lerp(punt, f)
					var b := Vector3(x * _half(y + 2.2), y + 2.2, z * _half(y + 2.2)).lerp(punt, f)
					tb.balk(o, b, 0.07, 0.07, staal)
			for f: float in _haken(l):      # isolatoren
				tb.buis(Vector3(0.0, y, z * f), Vector3(0.0, y - 3.2, z * f), 0.10, 0.10, staal, 6)


static func _haken(l: float) -> Array:
	return [l - 0.3, l * 0.58] if l > 11.0 else [l - 0.3]


static func _draden(g: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	for i in MASTEN.size() - 1:
		var a: Vector2 = MASTEN[i]
		var b: Vector2 = MASTEN[i + 1]
		var zij := (b - a).normalized().orthogonal()
		var punten: Array = [[0.0, HOOG]]
		for arm: Array in ARMEN:
			for f: float in _haken(arm[1]):
				for z: float in [-1.0, 1.0]:
					punten.append([z * f, float(arm[0]) - 3.2])
		for q: Array in punten:
			var vorige := Vector3.ZERO
			for k in 25:
				var t := k / 24.0
				var w := a.lerp(b, t) + zij * float(q[0])
				var p := Vector3(w.x, float(q[1]) + 0.6 - 4.0 * 7.0 * t * (1.0 - t), w.y)
				if k > 0:
					st.add_vertex(vorige)
					st.add_vertex(p)
				vorige = p
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.17, 0.19, 0.21, 0.42)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = TerreinGroen.LAAG_KLEIN      # niet in de spiegeling: daar worden de draden dikke strepen
	g.add_child(mi)
