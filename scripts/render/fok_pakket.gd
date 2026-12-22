class_name FokPakket
extends RefCounted
## Het fokkenpakketje: de gestreken fok. Bij het strijken valt het doek zigzag op elkaar (één plooi naar bakboord, de volgende
## naar stuurboord), die stapel wordt naar achter gelegd en van de schoothoek af naar voren opgerold tot aan de voorstag, en
## dan met de fokkenschoot dichtgebonden. Zo ligt er een rol dwars op de voorstag, met de tophoek nog aan de val.
## Naar foto's van een vlet van Maasgroep 18. Eén mesh voor alle boten.

const HALF := 0.33                 # m, halve lengte van de rol (dwarsscheeps)
const SLAGEN := 3.3                # zo vaak om zichzelf heen
const R0 := 0.020
const R1 := 0.112                  # m, buitenkant
const STUKJES := 34                # per slag
const BREED := 22
const HOOG := 0.225                # m, het hart van de rol boven de voorplaat
const STAG := Vector2(-0.27, 1.0)  # hellingsrichting van de voorstag

static var _doek: ArrayMesh
static var _touw: ArrayMesh
static var _ruis: FastNoiseLite


## Het pakketje; de oorsprong is het oog op de voorplaat, voorkant naar +x.
static func maak(doek: Material) -> Node3D:
	if _doek == null:
		_ruis = FastNoiseLite.new()
		_ruis.seed = 11
		_ruis.frequency = 1.0
		_ruis.fractal_type = FastNoiseLite.FRACTAL_NONE
		_doek = _rol()
		_touw = _touwen()
	var g := Node3D.new()
	g.name = "FokPakket"
	var schoot := StandardMaterial3D.new()
	schoot.albedo_color = Color(0.74, 0.70, 0.58)
	schoot.roughness = 0.9
	for x: Array in [[_doek, doek], [_touw, schoot]]:
		var mi := MeshInstance3D.new()
		mi.mesh = x[0]
		mi.material_override = x[1]
		mi.position.y = HOOG
		mi.rotation = Vector3(0.10, 0.12, 0.0)      # nooit helemaal recht
		g.add_child(mi)
	return g


## Alle lagen vervormen hetzelfde, dan blijven ze netjes op elkaar liggen.
static func _vorm(om: float, r: float, z: float) -> Vector3:
	var deel := r / R1
	var knijp := 1.0 - 0.36 * exp(-pow(z / 0.05, 2.0))      # de schoot trekt het midden in
	knijp *= 1.0 + 0.14 * smoothstep(0.10, 0.28, absf(z))
	var d := Vector3(cos(om), sin(om), z * 3.2)
	knijp *= 1.0 + deel * 0.16 * _ruis.get_noise_3dv(d * 0.9)
	# plooien die vanaf het touw uitwaaieren
	knijp *= 1.0 + deel * 0.055 * sin(om * 6.0 + 9.0 * z) * exp(-pow((absf(z) - 0.09) / 0.07, 2.0))
	var q := Vector3(cos(om) * 1.06, sin(om) * 0.94, 0.0) * r * knijp
	return q + Vector3(0.0, -0.45 * z * z + 0.012 * sin(z * 9.0), z)      # de einden hangen iets door


static func _rol() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := int(SLAGEN * STUKJES)
	var steek := (R1 - R0) / SLAGEN
	var om_heen := 2 * (BREED + 1)
	for i in n + 1:
		var slag := float(i) / STUKJES
		var om := TAU * slag + 0.4
		var dicht := smoothstep(0.0, 0.10, slag) * smoothstep(SLAGEN, SLAGEN - 0.12, slag)      # begin en eind lopen dun uit
		var dik := steek * 0.47 * (0.25 + 0.75 * dicht)
		# de zigzagplooien zijn niet even lang: elke slag steekt anders uit
		var links := HALF + 0.030 * sin(slag * 4.1 + 0.6) + 0.022 * sin(slag * 9.7)
		var rechts := HALF + 0.034 * sin(slag * 3.3 + 2.2) + 0.020 * sin(slag * 8.9 + 1.0)
		var r := R0 + steek * slag
		for kant: float in [1.0, -1.0]:
			for j in BREED + 1:
				var t := (2.0 * j / BREED - 1.0) * kant
				t = signf(t) * pow(absf(t), 0.75)      # meer punten bij de randen
				var rand := sqrt(maxf(0.0, 1.0 - pow(absf(t), 14.0)))      # omgevouwen, dus een ronde rand
				var z := t * (rechts if t > 0.0 else links)
				st.set_uv(Vector2(slag * 0.35, t * 0.45))
				st.add_vertex(_vorm(om, r + kant * dik * rand, z))
	for i in n:
		for j in om_heen:
			var a := i * om_heen + j
			var b := i * om_heen + (j + 1) % om_heen
			for q: int in [a, b, a + om_heen, b, b + om_heen, a + om_heen]:
				st.add_index(q)
	# de tophoek: een punt doek van onder het touw omhoog naar de val, aan twee kanten zichtbaar
	var basis := (n + 1) * om_heen
	var stag := Vector3(STAG.x, STAG.y, 0.0).normalized()
	for kant: float in [1.0, -1.0]:
		for i in 9:
			var f := i / 8.0
			var w := lerpf(0.075, 0.008, pow(f, 0.8))
			var m := Vector3(0.0, R1 * 0.55, 0.0) + stag * 0.31 * f
			for j in 5:
				var t := j / 2.0 - 1.0
				st.set_uv(Vector2(f * 0.3, t * 0.1))
				st.add_vertex(m + Vector3(0.022 * (1.0 - f) * cos(t * 4.0) + kant * 0.0025, 0.0, t * w))
	for kant in 2:
		for i in 8:
			for j in 4:
				var a := basis + kant * 45 + i * 5 + j
				var h: Array = [a, a + 5, a + 1, a + 1, a + 5, a + 6]
				if kant == 0:
					h.reverse()
				for q: int in h:
					st.add_index(q)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## De fokkenschoot: een paar slagen om het midden, een knoop en twee losse einden.
static func _touwen() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for w: Array in [[-0.030, 0.10], [0.004, -0.02], [0.034, -0.14], [0.0, 0.42]]:      # [plek, hoe schuin]
		var lijn := PackedVector3Array()
		for i in 41:
			var om := TAU * i / 40.0
			lijn.append(_vorm(om, R1 * 1.05 + 0.004, float(w[0]) + float(w[1]) * 0.14 * cos(om)))
		_buis(st, lijn)
	var k := _vorm(1.9, R1 * 1.08, 0.01)
	var knoop := PackedVector3Array()
	for i in 25:
		var om := TAU * i / 12.0
		knoop.append(k + Vector3(0.016 * cos(om), 0.010 + 0.0006 * i, 0.016 * sin(om)))
	_buis(st, knoop)
	for e: float in [-1.0, 1.0]:      # de einden vallen achter de rol langs naar beneden
		var eind := PackedVector3Array()
		for i in 13:
			var f := i / 12.0
			eind.append(k + Vector3(-0.115 * sin(minf(1.0, f * 2.2) * PI * 0.5) - 0.02 * f, 0.02 * sin(f * 9.0) * (1.0 - f) - 0.27 * f * f, e * (0.012 + 0.05 * f)))
		_buis(st, eind)
	st.generate_normals()
	return st.commit()


static func _buis(st: SurfaceTool, lijn: PackedVector3Array, r := 0.0065) -> void:
	var ring := []
	for i in lijn.size():
		var d := (lijn[mini(i + 1, lijn.size() - 1)] - lijn[maxi(i - 1, 0)]).normalized()
		var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := d.cross(u)
		var rij := []
		for j in 7:
			rij.append(lijn[i] + (u * cos(TAU * j / 6.0) + v * sin(TAU * j / 6.0)) * r)
		ring.append(rij)
	for i in lijn.size() - 1:
		for j in 6:
			var h := [ring[i][j], ring[i][j + 1], ring[i + 1][j + 1], ring[i + 1][j]]
			for q: int in [0, 2, 1, 0, 3, 2]:
				st.add_vertex(h[q])
