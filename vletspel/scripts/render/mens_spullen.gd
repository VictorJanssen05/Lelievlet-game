class_name MensSpullen
extends RefCounted
## Wat een echt mens (Mens) aan heeft naast shirt en broek: de das van de scouts en iets op het hoofd.
## Alle maten in de skeletruimte van Joe in rust: +Z voor, +X zijn linkerkant, voeten op 0.

const HOED_PLEK := Vector3(0.0, 1.622, 0.030)      # midden van de rand van de hoed, op zijn voorhoofd
const HOED_MAAT := Vector2(0.105, 0.112)          # halve breedte en halve lengte, ruim om het haar
# omtrek van elke hoed van rand naar kruin: [straal als deel van HOED_MAAT, hoogte]
const HOEDEN := {
	"pet": [[0.98, -0.012], [1.0, 0.0], [1.0, 0.03], [0.96, 0.062], [0.84, 0.088], [0.62, 0.104], [0.32, 0.112], [0.0, 0.114]],
	"muts": [[1.0, -0.022], [1.07, -0.018], [1.09, 0.0], [1.07, 0.022], [1.02, 0.027], [1.03, 0.045], [0.97, 0.078], [0.82, 0.105], [0.55, 0.125], [0.25, 0.134], [0.0, 0.136]],
	"zonnehoed": [[1.62, -0.034], [1.63, -0.030], [1.3, -0.012], [1.03, 0.0], [1.0, 0.012], [0.97, 0.06], [0.92, 0.09], [0.78, 0.106], [0.4, 0.113], [0.0, 0.114]],
	"scoutshoed": [[1.85, 0.004], [1.86, 0.008], [1.4, 0.004], [1.03, 0.002], [1.0, 0.012], [0.99, 0.05], [0.95, 0.09], [0.8, 0.122], [0.5, 0.140], [0.2, 0.140], [0.0, 0.134]],
}
const DAS_TOT := 60.0              # m: verder weg zie je de das niet meer
const ROL := 0.013                 # dikte van de opgerolde das
# linkerhelft van de opgerolde das, van de nek naar de dasring; rechts is het spiegelbeeld
const OM_NEK := [Vector3(0.0, 1.472, -0.080), Vector3(0.050, 1.470, -0.064), Vector3(0.080, 1.458, -0.018),
	Vector3(0.071, 1.430, 0.042), Vector3(0.045, 1.396, 0.090), Vector3(0.016, 1.356, 0.118), Vector3(0.004, 1.340, 0.124)]
const SLIP := [Vector3(0.004, 1.340, 0.124), Vector3(0.015, 1.300, 0.136), Vector3(0.026, 1.250, 0.142), Vector3(0.034, 1.195, 0.141)]
# de punt op de rug: [hoogte, z van het shirt daar]
const RUG := [[1.468, -0.074], [1.435, -0.092], [1.40, -0.109], [1.37, -0.120], [1.34, -0.127], [1.31, -0.130], [1.27, -0.129]]
const RUG_BREED := 0.105
const RAND := 0.016

static var _das: ArrayMesh
static var _hoeden := {}
static var _stof := {}


static func hoed(sk: Skeleton3D) -> MeshInstance3D:
	var a := BoneAttachment3D.new()
	sk.add_child(a)
	a.bone_name = "Head"
	var mi := MeshInstance3D.new()
	mi.name = "Hoed"
	mi.layers = Sailor.LAYER
	mi.visibility_range_end = Mens.VER
	mi.transform = sk.get_bone_global_rest(sk.find_bone("Head")).affine_inverse()
	a.add_child(mi)
	return mi


static func zet_op(mi: MeshInstance3D, soort: String, kleur: String) -> void:
	mi.visible = HOEDEN.has(soort)
	if not mi.visible:
		return
	if not _hoeden.has(soort):
		_hoeden[soort] = _maak_hoed(soort)
	mi.mesh = _hoeden[soort]
	mi.set_surface_override_material(0, _doek(kleur))
	if mi.mesh.get_surface_count() > 1:
		mi.set_surface_override_material(1, _doek("#ecf0f1" if soort == "muts" else "#3a2a1c"))


static func _maak_hoed(soort: String) -> ArrayMesh:
	const RONDOM := 28
	var stof := SurfaceTool.new()
	stof.begin(Mesh.PRIMITIVE_TRIANGLES)
	stof.set_smooth_group(1)
	var lijn: Array = HOEDEN[soort]
	var punt := func(q: Array, k: int) -> Vector3:
		var h := TAU * (k % RONDOM) / RONDOM
		var r: float = q[0]
		if soort == "scoutshoed" and q[1] > 0.06:      # vier deuken in de bol
			r *= 1.0 - 0.13 * maxf(0.0, cos(h * 4.0 + PI)) * smoothstep(0.06, 0.12, q[1])
		return HOED_PLEK + Vector3(sin(h) * r * HOED_MAAT.x, q[1], cos(h) * r * HOED_MAAT.y)
	for i in lijn.size() - 1:
		for k in RONDOM:
			_vierkant(stof, punt.call(lijn[i], k), punt.call(lijn[i], k + 1), punt.call(lijn[i + 1], k), punt.call(lijn[i + 1], k + 1))
	if soort == "pet":      # klep
		for i in 3:
			for k in 12:
				var klep := func(u: float, v: float) -> Vector3:
					var h := lerpf(-1.05, 1.05, v)
					var uit := u * 0.072 * sqrt(maxf(0.0, cos(h * 1.45)))
					return HOED_PLEK + Vector3(sin(h) * HOED_MAAT.x, -0.006 - uit * 0.28 - 0.012 * h * h * u, cos(h) * HOED_MAAT.y + uit)
				_vierkant(stof, klep.call((i + 1) / 3.0, k / 12.0), klep.call((i + 1) / 3.0, (k + 1) / 12.0), klep.call(i / 3.0, k / 12.0), klep.call(i / 3.0, (k + 1) / 12.0))
	stof.generate_normals()
	var uit := ArrayMesh.new()
	stof.commit(uit)
	if soort in ["muts", "scoutshoed"]:
		var extra := SurfaceTool.new()
		extra.begin(Mesh.PRIMITIVE_TRIANGLES)
		if soort == "muts":      # pompon
			extra.append_from(Sailor._sphere(0.027, 12), 0, Transform3D(Basis.IDENTITY, HOED_PLEK + Vector3(0, 0.150, 0)))
		else:                    # leren band
			extra.set_smooth_group(1)
			for k in RONDOM:
				_vierkant(extra, punt.call([1.035, 0.004], k), punt.call([1.035, 0.004], k + 1), punt.call([1.02, 0.024], k), punt.call([1.02, 0.024], k + 1))
			extra.generate_normals()
		extra.commit(uit)
	return uit


static func _vierkant(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for q: Vector3 in [a, c, b, b, c, d]:
		st.add_vertex(q)


static func das(sk: Skeleton3D) -> MeshInstance3D:
	if _das == null:
		_das = _maak_das()
	var a := BoneAttachment3D.new()
	sk.add_child(a)
	a.bone_name = "Chest"
	var mi := MeshInstance3D.new()
	mi.name = "Das"
	mi.mesh = _das
	mi.layers = Sailor.LAYER
	mi.visibility_range_end = DAS_TOT
	mi.transform = sk.get_bone_global_rest(sk.find_bone("Chest")).affine_inverse()
	a.add_child(mi)
	return mi


static func kleur_das(mi: MeshInstance3D, doek: String, rand: String) -> void:
	mi.set_surface_override_material(0, _doek(doek))
	mi.set_surface_override_material(1, _doek(rand))


static func _doek(kleur: String) -> StandardMaterial3D:
	if not _stof.has(kleur):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color.html(kleur)
		m.roughness = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_stof[kleur] = m
	return _stof[kleur]


static func _maak_das() -> ArrayMesh:
	var doek := SurfaceTool.new()
	var rand := SurfaceTool.new()
	doek.begin(Mesh.PRIMITIVE_TRIANGLES)
	rand.begin(Mesh.PRIMITIVE_TRIANGLES)
	for kant: float in [1.0, -1.0]:
		_koord(doek, OM_NEK, kant, func(_t: float) -> Vector2: return Vector2(ROL, ROL))
		# de slippen zijn plat en worden naar onderen breder
		_koord(doek, SLIP, kant, func(t: float) -> Vector2: return Vector2(lerpf(0.011, 0.024, t), lerpf(0.011, 0.005, t)))
	for r in RUG.size() - 1:
		var boven: Array = RUG[r]
		var onder: Array = RUG[r + 1]
		var bb := _half(boven[0])
		var bo := _half(onder[0])
		_strook(doek, boven, onder, -maxf(bb - RAND, 0.0), -maxf(bo - RAND, 0.0), maxf(bb - RAND, 0.0), maxf(bo - RAND, 0.0))
		for kant: float in [1.0, -1.0]:
			_strook(rand, boven, onder, kant * maxf(bb - RAND, 0.0), kant * maxf(bo - RAND, 0.0), kant * bb, kant * bo)
	var ring := [Vector3(0.0, 1.352, 0.120), Vector3(0.0, 1.322, 0.131)]      # dasring
	_koord(rand, ring, 1.0, func(_t: float) -> Vector2: return Vector2(0.021, 0.019))
	var uit := ArrayMesh.new()
	for st: SurfaceTool in [doek, rand]:
		st.generate_normals()
		st.commit(uit)
	return uit


static func _half(y: float) -> float:
	var boven: float = RUG[0][0]
	var onder: float = RUG[-1][0]
	return RUG_BREED * (y - onder) / (boven - onder)


static func _strook(st: SurfaceTool, boven: Array, onder: Array, b0: float, o0: float, b1: float, o1: float) -> void:
	# naar de zijkant buigt de rug iets naar voren
	var p := func(x: float, q: Array) -> Vector3: return Vector3(x, q[0], float(q[1]) + x * x * 1.6)
	const N := 4
	for i in N:
		var u := float(i) / N
		var v := float(i + 1) / N
		var a: Vector3 = p.call(lerpf(b0, b1, u), boven)
		var b: Vector3 = p.call(lerpf(b0, b1, v), boven)
		var c: Vector3 = p.call(lerpf(o0, o1, u), onder)
		var d: Vector3 = p.call(lerpf(o0, o1, v), onder)
		for q: Vector3 in [a, b, c, b, d, c]:
			st.add_vertex(q)


## Ronde of platte slang langs punten; dikte(t) = halve breedte en halve dikte. kant -1 = spiegelbeeld.
static func _koord(st: SurfaceTool, punten: Array, kant: float, dikte: Callable) -> void:
	const RONDOM := 8
	var kromme := Curve3D.new()
	for i in punten.size():
		var raak: Vector3 = (punten[mini(i + 1, punten.size() - 1)] - punten[maxi(i - 1, 0)]) / 6.0
		kromme.add_point(punten[i], -raak, raak)
	var n := (punten.size() - 1) * 3
	var ringen := []
	for i in n + 1:
		var t := float(i) / n
		var p := kromme.samplef(t * (punten.size() - 1))
		var langs := (kromme.samplef(minf(t + 0.02, 1.0) * (punten.size() - 1)) - kromme.samplef(maxf(t - 0.02, 0.0) * (punten.size() - 1))).normalized()
		var breed := langs.cross(Vector3.BACK).normalized() if absf(langs.z) < 0.95 else Vector3.RIGHT
		var diep := breed.cross(langs).normalized()
		var d: Vector2 = dikte.call(t)
		var ring := []
		for k in RONDOM:
			var h := TAU * k / RONDOM
			var q := p + breed * cos(h) * d.x + diep * sin(h) * d.y
			ring.append(Vector3(q.x * kant, q.y, q.z))
		ringen.append(ring)
	st.set_smooth_group(1)
	for i in n:
		for k in RONDOM:
			var k2 := (k + 1) % RONDOM
			for q: Vector3 in [ringen[i][k], ringen[i][k2], ringen[i + 1][k], ringen[i][k2], ringen[i + 1][k2], ringen[i + 1][k]]:
				st.add_vertex(q)
