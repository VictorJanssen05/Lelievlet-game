class_name FokPakket
extends RefCounted
## Het fokkenpakketje: de gestreken fok zit niet opgerold, maar als een strak, bol pakketje (als een ingepakte slaapzak)
## met zwarte banden eromheen op de voorsteven, met de tophoek nog aan de val. Naar een foto van een vlet van Maasgroep 18.
## Eén mesh voor alle boten.

const MAAT := Vector3(0.27, 0.215, 0.185)      # m, halve lengte, hoogte en breedte
const SCHEEF := 0.30                           # rad, de voorkant hangt hoger
const RONDTES := 96
const RINGEN := 56
const BANDEN := [[Vector3(0.93, 0.20, 0.31), 0.10], [Vector3(0.62, -0.72, 0.31), -0.05]]      # [vlak, hoe ver uit het midden]
const BAND := 0.035

static var _doek: ArrayMesh
static var _band: ArrayMesh


## Het pakketje met de onderkant op de oorsprong, voorkant naar +x.
static func maak(doek: Material) -> Node3D:
	if _doek == null:
		_bouw()
	var g := Node3D.new()
	g.name = "FokPakket"
	for x: Array in [[_doek, doek], [_band, _zwart()]]:
		var mi := MeshInstance3D.new()
		mi.mesh = x[0]
		mi.material_override = x[1]
		mi.position.y = MAAT.y * 0.70
		mi.rotation.z = SCHEEF
		g.add_child(mi)
	return g


static func _zwart() -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.035, 0.034, 0.036)
	m.roughness = 0.82
	return m


static var _bol: FastNoiseLite


static func _bouw() -> void:
	_bol = FastNoiseLite.new()
	_bol.seed = 7
	_bol.frequency = 0.9
	_bol.fractal_type = FastNoiseLite.FRACTAL_NONE      # alleen grote, ronde vormen
	_doek = _schil()
	_band = _banden()


## Hoe ver het doek in richting d van het midden zit (1 = op de ellips).
static func _straal(d: Vector3) -> float:
	var scheef := _bol.get_noise_3dv(d * 1.1)
	var r := 1.0 + 0.20 * _bol.get_noise_3dv(d * 0.8 + Vector3.ONE * 3.0)
	# grote plooien die samenkomen in de top, waar het doek bij elkaar gebonden is: ronde banen met een scherpe naad ertussen
	var om := atan2(d.z, d.x) + 0.55 * d.y + 1.1 * scheef
	r += 0.105 * (sqrt(absf(sin(om * 3.5))) - 0.75) * smoothstep(-0.9, 0.2, d.y) * smoothstep(0.0, 0.25, Vector2(d.x, d.z).length())
	# twee flappen die eroverheen geslagen zijn
	for v: Vector3 in [Vector3(0.5, 0.65, 0.57), Vector3(-0.45, 0.35, -0.82)]:
		r += 0.05 * smoothstep(-0.03, 0.04, d.dot(v) - 0.42 + 0.35 * scheef)
	r -= 0.22 * smoothstep(-0.55, -1.0, d.y)      # onderkant plat op het dek
	r += 0.10 * smoothstep(0.75, 1.0, d.y)      # de tophoek trekt omhoog
	for b: Array in BANDEN:      # de banden knijpen het doek in
		var af := absf(d.dot((b[0] as Vector3).normalized()) - float(b[1]))
		r -= 0.10 * exp(-pow(af / 0.13, 2.0))
	return r


static func _schil() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in RINGEN + 1:
		var a := PI * j / RINGEN
		for i in RONDTES + 1:
			var b := TAU * (i % RONDTES) / RONDTES
			var d := Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
			st.set_uv(Vector2(float(i) / RONDTES * 1.4, float(j) / RINGEN * 0.7))
			st.add_vertex(d * _straal(d) * MAAT)
	for j in RINGEN:
		for i in RONDTES:
			var k := j * (RONDTES + 1) + i
			for q: int in [k, k + RONDTES + 1, k + 1, k + 1, k + RONDTES + 1, k + RONDTES + 2]:
				st.add_index(q)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## Banden die het doek volgen, plus de lus omhoog naar het voorstag.
static func _banden() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Array in BANDEN:
		var n := (b[0] as Vector3).normalized()
		var u := n.cross(Vector3.UP).normalized()
		var v := u.cross(n)
		var c := float(b[1])
		var h := sqrt(1.0 - c * c)
		var rij := []
		for i in 49:
			var w := TAU * i / 48.0
			var d := n * c + (u * cos(w) + v * sin(w)) * h
			rij.append([d * (_straal(d) + 0.035) * MAAT, (d / MAAT).normalized()])
		for i in 48:
			_strook(st, rij[i], rij[i + 1], (n * MAAT).normalized())
	var top := Vector3(0.02, MAAT.y * 1.0, 0.0)
	var eind := Vector3(0.09, MAAT.y * 1.0 + 0.20, 0.0)
	for kant: Vector3 in [Vector3.BACK, Vector3.RIGHT]:      # de lus: twee gekruiste stroken
		_strook(st, [top, kant], [eind, kant], Vector3.RIGHT if kant == Vector3.BACK else Vector3.BACK)
	st.generate_normals()
	return st.commit()


static func _strook(st: SurfaceTool, p: Array, q: Array, breed: Vector3) -> void:
	var w := breed * BAND * 0.5
	var dik := 0.004
	for laag: float in [1.0, -1.0]:
		var a: Vector3 = p[0] + p[1] * dik * laag
		var b: Vector3 = q[0] + q[1] * dik * laag
		var h := [a - w, a + w, b + w, b - w]
		if (h[1] - h[0]).cross(h[2] - h[0]).dot(p[1]) * laag > 0.0:      # Godot: met de klok mee is de voorkant
			h.reverse()
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(h[i])
