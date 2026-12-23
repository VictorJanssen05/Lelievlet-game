class_name SluisBouw
extends Node3D
## Sluis Kralingseverlaat zoals hij er nu bij ligt, naar foto's van Victor, de luchtfoto (PDOK) en de BGT: stenen kolk met touwen en
## ladders, betegelde kades, groene huisjes, wachtsteigers aan beide kanten, de Langepadbrug en een nette oever langs de vaargeul.
## De deuren en lampen draaien in RouteSluizen, het rekenwerk staat in Vaarroute.
##
## Assen: l = langs de kolk vanaf de deur aan de Boezem (naar de plas), d = dwars (+ = noord, de kant van het sluishuis), y = hoogte.

const KADE := 2.2             # m boven de plas (AHN); 0,85 m boven de Boezem
const TOT := 15.5             # m voorbij de deur aan de plas: daar houdt de Langepadbrug op
const BRUG_VAN := 2.6         # m voorbij die deur begint de brug
const NOORD := 4.6            # m breed, kade aan de kant van het huis
const ZUID := 3.7
const STEIGER := 0.45         # m boven het water

## Steigers om aan te leggen: [van, tot, breed, water (Vaarroute.PEIL)]. De drie bij de Boezem en het vlondertje bij de brug zijn echt (BGT,
## luchtfoto); de wachtsteiger aan de plaskant is van ons, want daar ligt in het echt alleen een lage wal.
const STEIGERS := [[Vector2(-874.6, 105.4), Vector2(-847.2, 117.9), 1.2, 1], [Vector2(-852.0, 134.2), Vector2(-850.3, 130.0), 1.1, 1],
	[Vector2(-850.3, 130.0), Vector2(-846.6, 131.5), 1.1, 1], [Vector2(-792.5, 137.8), Vector2(-773.0, 138.7), 1.2, 0]]

var _s: Dictionary
var _t: TerreinBouwer
var _m: Dictionary


static func deel(s: Dictionary, l: float, d: float) -> Vector2:
	return s["a"] + s["r"] * l + s["q"] * d


## Kades, brug en steigers voor Havens: [capsule, begaanbaar, bots je ertegen]
static func vast() -> Array:
	var uit := []
	var s: Dictionary = Vaarroute.sluizen[0]
	var half: float = s["half"]
	var lang: float = s["lang"]
	for k: Array in [[NOORD, 1.0], [ZUID, -1.0]]:
		var r: float = k[0] * 0.5
		uit.append([{"a": deel(s, -5.0 + r, k[1] * (half + r)), "b": deel(s, lang + BRUG_VAN, k[1] * (half + r)), "r": r, "h": KADE, "mat": "steen"}, true, true])
	for l: float in [2.6, 6.4, 10.2]:
		uit.append([{"a": deel(s, lang + BRUG_VAN + l, -9.0), "b": deel(s, lang + BRUG_VAN + l, 10.0), "r": 2.6, "h": Vaarroute.LANGEPADBRUG + 0.45}, true, false])
	for w: Array in STEIGERS:
		uit.append([{"a": w[0], "b": w[1], "r": float(w[2]) * 0.5, "h": Vaarroute.PEIL[w[3]] + STEIGER}, true, true])
	return uit


func bouw() -> void:
	name = "SluisKralingseverlaat"
	_s = Vaarroute.sluizen[0]
	_t = TerreinBouwer.new()
	_m = TerreinMaterialen.new().m
	_m["muur"] = steen(1, _s, Color(0.40, 0.37, 0.33), Color(0.22, 0.20, 0.18), 1.35)
	_m["deksteen"] = steen(1, _s, Color(0.58, 0.56, 0.51), Color(0.36, 0.34, 0.31))
	_m["tegel"] = steen(2, _s, Color(0.50, 0.47, 0.42), Color(0.28, 0.27, 0.23))
	_m["baksteen"] = steen(0, _s, Color(0.36, 0.19, 0.14), Color(0.42, 0.39, 0.35), 0.0)
	_m["gras"] = TerreinMaterialen.std(Color(0.085, 0.135, 0.04), 0.95)
	_m["groen"] = _m.loodsgroen
	_m["roze"] = TerreinMaterialen.std(Color(0.90, 0.10, 0.28), 0.5)
	_m["oranje_boei"] = TerreinMaterialen.std(Color(0.95, 0.28, 0.05), 0.5)
	_m["wit_glad"] = TerreinMaterialen.std(Color(0.86, 0.87, 0.86), 0.5)
	_m["blauw"] = TerreinMaterialen.std(Color(0.02, 0.10, 0.42), 0.45)
	_m["wegdek"] = TerreinMaterialen.std(Color(0.12, 0.12, 0.125), 0.92)
	_kolk()
	_kades()
	_brug()
	_oever()
	for w: Array in STEIGERS:
		_steiger(w[0], w[1], w[2], Vaarroute.PEIL[w[3]])
	_borden()
	_t.klaar(self)
	for c: Node in get_children():
		(c as MeshInstance3D).visibility_range_end = 900.0


static func steen(soort: int, s: Dictionary, kleur: Color, voeg: Color, nat := -9.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/route/sluis.gdshader")
	m.set_shader_parameter("u_soort", soort)
	m.set_shader_parameter("u_as", s["r"])
	m.set_shader_parameter("u_kleur", kleur)
	m.set_shader_parameter("u_voeg", voeg)
	m.set_shader_parameter("u_nat", nat)
	return m


func _p(l: float, d: float, y: float) -> Vector3:
	var q := deel(_s, l, d)
	return Vector3(q.x, y, q.y)


## Blok van (l0, d0, y0) tot (l1, d1, y1) in de assen van de sluis.
func _blok(l0: float, l1: float, d0: float, d1: float, y0: float, y1: float, m: Material) -> void:
	var r := Vector3(_s["r"].x, 0.0, _s["r"].y)
	var q := Vector3(_s["q"].x, 0.0, _s["q"].y)
	_t.balk_as(_p((l0 + l1) * 0.5, (d0 + d1) * 0.5, (y0 + y1) * 0.5), r * absf(l1 - l0) * 0.5, Vector3.UP * (y1 - y0) * 0.5, q * absf(d1 - d0) * 0.5, m)


func _kolk() -> void:
	var half: float = _s["half"]
	var lang: float = _s["lang"]
	for k: float in [-1.0, 1.0]:
		_blok(-5.0, lang + BRUG_VAN, k * half, k * (half + 0.5), -2.4, KADE - 0.16, _m.muur)
		_blok(-5.06, lang + BRUG_VAN, k * (half - 0.04), k * (half + 0.55), KADE - 0.16, KADE + 0.03, _m.deksteen)
		# touwen langs de muur, in bogen van ring naar ring
		var n := 9
		var stap := (lang - 5.0) / n
		for i in n:
			_boog(_p(2.5 + i * stap, k * (half - 0.06), KADE - 0.42), _p(2.5 + (i + 1) * stap, k * (half - 0.06), KADE - 0.42), 0.38)
		for i in n + 1:
			_t.buis(_p(2.5 + i * stap, k * (half + 0.02), KADE - 0.42), _p(2.5 + i * stap, k * (half - 0.09), KADE - 0.42), 0.035, 0.035, _m.roest, 6)
		# ladders tot onder het laagste water
		for l: float in [8.0, lang - 8.0]:
			for dl: float in [-0.2, 0.2]:
				_t.buis(_p(l + dl, k * (half - 0.05), -0.6), _p(l + dl, k * (half - 0.05), KADE + 0.02), 0.02, 0.02, _m.staal, 6)
			for y in 9:
				_t.buis(_p(l - 0.2, k * (half - 0.05), -0.4 + y * 0.3), _p(l + 0.2, k * (half - 0.05), -0.4 + y * 0.3), 0.015, 0.015, _m.staal, 5)
		# bolders op de kade
		for l: float in [4.0, lang * 0.36, lang * 0.64, lang - 4.0]:
			_t.buis(_p(l, k * (half + 0.95), KADE), _p(l, k * (half + 0.95), KADE + 0.28), 0.075, 0.09, _m.mastzwart, 10)


func _boog(a: Vector3, b: Vector3, zak: float) -> void:
	var v := a
	for i in range(1, 9):
		var f := i / 8.0
		var w := a.lerp(b, f) - Vector3.UP * 4.0 * zak * f * (1.0 - f)
		_t.buis(v, w, 0.016, 0.016, _m.touw, 5)
		v = w


func _kades() -> void:
	var half: float = _s["half"]
	var lang: float = _s["lang"]
	for k: Array in [[1.0, NOORD], [-1.0, ZUID]]:
		var z: float = k[0]
		var uit: float = half + k[1]
		_blok(-5.0, lang + BRUG_VAN, z * (half + 0.5), z * uit, KADE - 0.12, KADE, _m.tegel)
		_blok(-5.0, lang + BRUG_VAN, z * uit, z * (uit + 1.6), KADE - 0.3, KADE - 0.055, _m.gras)      # de grond loopt hier schuin onder de kade
		_blok(-5.0, -4.6, z * (half + 0.5), z * uit, -1.4, KADE - 0.12, _m.muur)
		_blok(-5.0, lang + BRUG_VAN, z * (uit - 0.2), z * uit, -1.4, KADE - 0.12, _m.muur)
		_blok(-5.12, -5.0, z * half, z * uit, KADE - 0.75, KADE - 0.45, _m.paal)      # houten stootrand aan de Boezem
		for d: float in [half + 0.3, uit - 0.3]:
			_t.buis(_p(-5.25, z * d, -0.6), _p(-5.25, z * d, KADE + 0.25), 0.13, 0.12, _m.paal, 10)
	# hoge lichtmasten
	for q: Array in [[1.5, -(half + 1.3)], [lang - 1.0, -(half + 1.3)], [lang * 0.5, half + 4.2]]:
		_t.buis(_p(q[0], q[1], KADE), _p(q[0], q[1], KADE + 5.2), 0.055, 0.04, _m.zink, 8)
		_blok(q[0] - 0.12, q[0] + 0.12, q[1] - 0.35 * signf(q[1]), q[1] + 0.05, KADE + 5.15, KADE + 5.25, _m.wit_glad)
	# de groene huisjes bij de deur aan de Boezem: het bedieningshuisje (plat dak) en de kas aan de overkant
	_huisje(2.6, 5.6, half + 1.9, half + 4.4, 2.35)
	_blok(-1.9, -0.9, half + 2.6, half + 3.2, KADE, KADE + 1.5, _m.wit_glad)
	var d0 := -(half + 1.9)
	_blok(1.6, 4.4, d0 - 1.5, d0, KADE, KADE + 1.35, _m.groen)
	for h: Array in [[d0 + 0.06, d0 - 0.75], [d0 - 1.56, d0 - 0.75]]:
		_t.balk((_p(1.5, h[0], KADE + 1.33) + _p(4.5, h[0], KADE + 1.33) + _p(1.5, h[1], KADE + 1.85) + _p(4.5, h[1], KADE + 1.85)) * 0.25 - _r() * 1.5,
			(_p(1.5, h[0], KADE + 1.33) + _p(4.5, h[0], KADE + 1.33) + _p(1.5, h[1], KADE + 1.85) + _p(4.5, h[1], KADE + 1.85)) * 0.25 + _r() * 1.5,
			0.98, 0.05, _m.groen, (_p(0.0, h[1], 0.52) - _p(0.0, h[0], 0.0)).cross(_r()) * (1.0 if h[0] > h[1] else -1.0))
	# bloembakken langs het huis
	for i in 6:
		var l := 9.0 + i * 2.1
		_t.buis(_p(l, half + 3.9, KADE), _p(l, half + 3.9, KADE + 0.35), 0.16, 0.22, _m.baksteen, 10)
		_t.buis(_p(l, half + 3.9, KADE + 0.35), _p(l, half + 3.9, KADE + 0.62), 0.24, 0.10, _m.gras, 8)
	# hekje achter de zuidelijke kade
	for i in 17:
		var l := 6.0 + i * 1.5
		_t.buis(_p(l, -(half + ZUID - 0.1), KADE), _p(l, -(half + ZUID - 0.1), KADE + 1.2), 0.02, 0.02, _m.mastgroen, 5)
	for y: float in [0.35, 0.75, 1.18]:
		_t.buis(_p(6.0, -(half + ZUID - 0.1), KADE + y), _p(30.0, -(half + ZUID - 0.1), KADE + y), 0.012, 0.012, _m.mastgroen, 5)
	# reddingsboei op een paal
	var b := _p(lang - 2.2, half + 1.1, 0.0)
	_t.buis(b + Vector3.UP * KADE, b + Vector3.UP * (KADE + 1.25), 0.045, 0.045, _m.wit_glad, 8)
	_blok(lang - 2.5, lang - 1.9, half + 1.02, half + 1.10, KADE + 1.0, KADE + 1.75, _m.roze)
	for i in 14:
		var u0 := TAU * i / 14.0
		var u1 := TAU * (i + 1) / 14.0
		var c := b + Vector3.UP * (KADE + 1.38) - _q() * 0.12
		_t.buis(c + (_r() * cos(u0) + Vector3.UP * sin(u0)) * 0.24, c + (_r() * cos(u1) + Vector3.UP * sin(u1)) * 0.24, 0.05, 0.05, _m.oranje_boei, 7)


func _r() -> Vector3:
	return Vector3(_s["r"].x, 0.0, _s["r"].y)


func _q() -> Vector3:
	return Vector3(_s["q"].x, 0.0, _s["q"].y)


func _huisje(l0: float, l1: float, d0: float, d1: float, h: float) -> void:
	_blok(l0, l1, d0, d1, KADE, KADE + h, _m.groen)
	_blok(l0 - 0.2, l1 + 0.2, d0 - 0.25, d1 + 0.2, KADE + h, KADE + h + 0.14, _m.mastzwart)
	_blok(l0 + 0.25, l1 - 0.9, d0 - 0.03, d0, KADE + 1.0, KADE + 1.95, _m.glasdicht)
	_blok(l0 + 0.2, l1 - 0.85, d0 - 0.05, d0, KADE + 0.94, KADE + 1.0, _m.wit)
	_blok(l0 - 0.03, l0, d0 + 0.3, d1 - 0.4, KADE + 1.0, KADE + 1.95, _m.glasdicht)
	_blok(l1 - 0.75, l1 - 0.1, d0 - 0.04, d0, KADE + 0.05, KADE + 2.05, _m.deurgroen)


func _brug() -> void:
	var half: float = _s["half"]
	var l0: float = float(_s["lang"]) + BRUG_VAN
	var l1: float = float(_s["lang"]) + TOT
	var onder := Vaarroute.LANGEPADBRUG
	var boven := onder + 0.45
	for k: float in [-1.0, 1.0]:
		_blok(l0, l1, k * half, k * (half + 2.6), -2.4, onder, _m.baksteen)
		# hoofd aan de plas: een brede bakstenen muur, schuin aflopend naar de oever
		_blok(l1 - 0.5, l1, k * half, k * 9.5, -1.6, boven, _m.baksteen)
		_blok(l1 - 0.6, l1 + 0.08, k * half, k * 9.6, boven - 0.12, boven + 0.03, _m.deksteen)
		_blok(l0, l0 + 0.5, k * half, k * 5.5, KADE - 0.3, boven, _m.baksteen)
	_blok(l0, l1, -9.6, 9.6, onder, boven - 0.02, _m.beton)
	_blok(l1 - 0.02, l1 + 0.06, -half, half, onder, boven, _m.deksteen)
	_blok(l0 + 0.2, l1 - 0.6, -9.6, 9.6, boven - 0.02, boven, _m.wegdek)      # met daarop de grond van de kaart (wegdek)
	# houten hekken aan beide kanten
	for q: Array in [[l1 - 0.3, 9.6], [l0 + 0.25, 5.4]]:
		var n := int(float(q[1]) * 2.0 / 1.6)
		for i in n + 1:
			var d := lerpf(-q[1], q[1], float(i) / n)
			_blok(q[0] - 0.06, q[0] + 0.06, d - 0.06, d + 0.06, boven, boven + 1.12, _m.oud_hout)
		for y: float in [0.45, 0.78, 1.08]:
			_blok(q[0] - 0.03, q[0] + 0.03, -q[1], q[1], boven + y - 0.07, boven + y + 0.07, _m.oud_hout)


## Het wegdek van de brug krijgt dezelfde ondergrond als de weg ernaast: rijbaan, fietspaden en stoep lopen dan gewoon door.
func wegdek(grond: ShaderMaterial) -> void:
	var mat := grond.duplicate() as ShaderMaterial
	mat.set_shader_parameter("u_dek", Vaarroute.LANGEPADBRUG + 0.47)
	var q := _q()
	mat.set_shader_parameter("u_dek_as", Vector4(q.x, q.z, q.dot(_p(0.0, 0.0, 0.0)), 6.0))
	var l0: float = float(_s["lang"]) + BRUG_VAN
	var l1: float = float(_s["lang"]) + TOT - 0.6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := [_p(l0, -9.6, 0.0), _p(l1, -9.6, 0.0), _p(l1, 9.6, 0.0), _p(l0, 9.6, 0.0)]
	if ((h[1] - h[0]) as Vector3).cross(h[2] - h[0]).y > 0.0:      # Godot ziet een vlak van de kant waar de punten met de klok mee lopen
		h.reverse()
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.add_vertex(h[i])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.custom_aabb = mi.mesh.get_aabb().grow(4.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 900.0
	add_child(mi)


## Houten beschoeiing met een strook gras erachter, zodat er nergens modder in de vaargeul ligt.
func _oever() -> void:
	for lijn: Array in Vaarroute.route.get("wal", []):
		for i in lijn.size() - 1:
			var a := Vaarroute._v(lijn[i])
			var b := Vaarroute._v(lijn[i + 1])
			var m := (a + b) * 0.5
			var l: float = (m - (_s["a"] as Vector2)).dot(_s["r"])
			var d: float = absf((m - (_s["a"] as Vector2)).dot(_s["q"]))
			if a.distance_to(b) < 0.3 or l > -5.5 and l < float(_s["lang"]) + TOT + 0.3 and d < 9.5:
				continue
			var y := Vaarroute.peil_vast(m.x, m.y)
			var r := (b - a).normalized()
			var land := r.orthogonal()
			if Geometry2D.is_point_in_polygon(m + land * 0.4, _water(m)):
				land = -land
			var va := Vector3(a.x, y, a.y)
			var vb := Vector3(b.x, y, b.y)
			_t.balk(va + Vector3.UP * -0.35, vb + Vector3.UP * -0.35, 0.06, 1.3, _m.beschoeiing)
			_t.balk(va + Vector3.UP * 0.32, vb + Vector3.UP * 0.32, 0.18, 0.06, _m.paal)
			var o := Vector3(land.x, 0.0, land.y)
			_t.vlak([va + Vector3.UP * 0.3, vb + Vector3.UP * 0.3, vb + o * 2.2 + Vector3.UP * 0.42, va + o * 2.2 + Vector3.UP * 0.42], Vector3.UP, _m.gras)
			var n := maxi(1, int(a.distance_to(b) / 1.6))
			for k in n:
				var p := va.lerp(vb, (k + 0.5) / n) - o * 0.09
				_t.buis(p + Vector3.UP * -1.0, p + Vector3.UP * 0.36, 0.07, 0.065, _m.paal, 8)


func _water(m: Vector2) -> PackedVector2Array:
	var beste := PackedVector2Array()
	var ver := INF
	for g: Array in Vaarroute.route["geul"]:
		var v := PackedVector2Array()
		for q: Array in g:
			v.append(Vaarroute._v(q))
		var d := v[0].distance_to(m)
		for i in v.size():
			d = minf(d, Geometry2D.get_closest_point_to_segment(m, v[i], v[(i + 1) % v.size()]).distance_to(m))
		if d < ver:
			ver = d
			beste = v
	return beste


func _steiger(a: Vector2, b: Vector2, breed: float, water: float) -> void:
	var r := (b - a).normalized()
	var q := r.orthogonal()
	var y := water + STEIGER
	var lang := a.distance_to(b)
	var v := func(l: float, d: float, h: float) -> Vector3:
		var p := a + r * l + q * d
		return Vector3(p.x, h, p.y)
	var n := int(lang / 0.155)
	for i in n:
		var l := (i + 0.5) * lang / n
		_t.balk(v.call(l, -breed * 0.5, y - 0.02), v.call(l, breed * 0.5, y - 0.02), lang / n - 0.012, 0.04, _m.dek)
	for d: float in [-1.0, 1.0]:
		_t.balk(v.call(0.0, d * (breed * 0.5 - 0.06), y - 0.13), v.call(lang, d * (breed * 0.5 - 0.06), y - 0.13), 0.08, 0.18, _m.beschoeiing)
	var m := maxi(1, roundi(lang / 4.5))
	for i in m + 1:
		var l := clampf(lang * i / m, 0.15, lang - 0.15)
		for d: float in [-1.0, 1.0]:
			_t.buis(v.call(l, d * (breed * 0.5 + 0.05), water - 1.6), v.call(l, d * (breed * 0.5 + 0.05), y + 0.42), 0.10, 0.095, _m.paal, 10)
			_t.buis(v.call(l, d * (breed * 0.5 + 0.05), y + 0.42), v.call(l, d * (breed * 0.5 + 0.05), y + 0.47), 0.105, 0.03, _m.wit, 10)


func _borden() -> void:
	var half: float = _s["half"]
	var lang: float = _s["lang"]
	# de knop voor de schipper: een geel kastje op een paal, bij beide steigers en aan beide deuren
	for q: Vector3 in [_p(-3.6, half + 0.9, KADE), _p(lang + 1.2, half + 0.9, KADE), Vector3(-849.6, 1.35 + STEIGER, 117.3), Vector3(-789.5, STEIGER, 138.4)]:
		_t.buis(q, q + Vector3.UP * 1.05, 0.05, 0.05, _m.mastzwart, 8)
		_t.balk(q + Vector3.UP * 1.0, q + Vector3.UP * 1.38, 0.24, 0.16, _m.geel, _r())
		_t.buis(q + Vector3(0.0, 1.24, 0.0) - _r() * 0.10, q + Vector3(0.0, 1.24, 0.0) + _r() * 0.10, 0.045, 0.045, _m.rood, 10)
	# aanlegborden (blauw) op de steigers
	for q: Vector3 in [Vector3(-868.0, 1.35 + STEIGER, 107.7), Vector3(-780.0, STEIGER, 138.0)]:
		_t.buis(q, q + Vector3.UP * 1.6, 0.03, 0.03, _m.zink, 7)
		_t.balk(q + Vector3.UP * 1.25, q + Vector3.UP * 1.75, 0.5, 0.03, _m.blauw, Vector3(0.0, 0.0, 1.0))
