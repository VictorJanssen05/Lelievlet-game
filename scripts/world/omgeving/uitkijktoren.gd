class_name Uitkijktoren
extends RefCounted
## De uitkijktoren op de punt bij The Boathouse, naar een foto van Victor: vier stalen palen, een wenteltrap en een rond platform met
## houten latten onder een plat rond dak. Plek, grootte en hoogte (11,3 m) uit de AHN. Alleen om naar te kijken.

const PLEK := Vector2(-456.0, -93.0)
const STAAL := Color(0.115, 0.125, 0.130)
const DAK := Color(0.030, 0.030, 0.032)
const VLOER := 8.45
const TOP := 11.3
const PAAL_R := 1.62
const KORF_R := 2.0
const TRAP_R := 1.0


static func bouw(ouder: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hoeken: Array[Vector3] = []
	for i in 4:
		var h := TAU * (i + 0.5) / 4.0
		hoeken.append(Vector3(cos(h), 0, sin(h)) * PAAL_R)
		_buis(st, hoeken[i] + Vector3(0, -0.4, 0), hoeken[i] + Vector3(0, TOP - 0.1, 0), 0.105, STAAL, 12)
	_buis(st, Vector3(0, -0.4, 0), Vector3(0, VLOER + 1.0, 0), 0.075, STAAL, 10)      # spil van de trap
	var lagen := [0.25, 2.75, 5.6, VLOER - 0.15]
	for l in lagen.size():
		for i in 4:
			var a := hoeken[i]
			var b := hoeken[(i + 1) % 4]
			var y0 := Vector3(0, lagen[l], 0)
			if l == 1 or l == 2:
				_buis(st, a + y0, b + y0, 0.05, STAAL, 8)
				_buis(st, a + y0, y0, 0.035, STAAL, 6)
			if l < 3:      # trekstangen kruislings
				var y1 := Vector3(0, lagen[l + 1], 0)
				_buis(st, a + y0, b + y1, 0.012, STAAL, 5)
				_buis(st, b + y0, a + y1, 0.012, STAAL, 5)
	# wenteltrap: 40 treden, met leuning en spijlen aan de buitenkant
	var treden := 40
	var vorig := Vector3.ZERO
	for i in treden:
		var h := i * TAU * 3.0 / treden
		var y := 0.2 + (VLOER - 0.2) * (i + 1) / treden
		var r := Vector3(cos(h), 0, sin(h))
		var z := Vector3(-r.z, 0, r.x)
		_plaat(st, [Vector3(0, y, 0) + r * 0.07 - z * 0.05, r * TRAP_R - z * 0.17 + Vector3(0, y, 0), r * TRAP_R + z * 0.17 + Vector3(0, y, 0), Vector3(0, y, 0) + r * 0.07 + z * 0.05], 0.035, STAAL)
		var top := r * TRAP_R + Vector3(0, y + 1.0, 0)
		_buis(st, r * TRAP_R + Vector3(0, y, 0), top, 0.010, STAAL, 4)
		if i > 0:
			_buis(st, vorig, top, 0.022, STAAL, 6)
			var half := h - TAU * 1.5 / treden
			var m := Vector3(cos(half), 0, sin(half)) * TRAP_R
			_buis(st, m + Vector3(0, y - 0.1, 0), m + Vector3(0, y + 0.9, 0), 0.010, STAAL, 4)
		vorig = top
	# platform: ring met het trapgat open, en liggers eronder
	_ring(st, TRAP_R + 0.12, KORF_R, VLOER, 0.12, STAAL)
	_ring(st, KORF_R - 0.05, KORF_R + 0.02, VLOER + 0.05, 0.28, STAAL)
	# latten van verweerd hout
	var latten := 76
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	for i in latten:
		var h := TAU * i / latten
		var r := Vector3(cos(h), 0, sin(h))
		var z := Vector3(-r.z, 0, r.x) * 0.062
		var kl := Color(0.27, 0.235, 0.19) * rng.randf_range(0.75, 1.2)
		var p := r * (KORF_R + 0.045)
		var o := Vector3(0, VLOER - 0.30, 0)
		var b := Vector3(0, VLOER + 1.15, 0)
		for kant: float in [0.0, -0.035]:
			_vier(st, p + r * kant - z + o, p + r * kant + z + o, p + r * kant + z + b, p + r * kant - z + b, r if kant == 0.0 else -r, kl)
	_ring(st, KORF_R - 0.02, KORF_R + 0.0, VLOER + 0.95, 0.06, STAAL)
	_ring(st, 0.0, 2.38, TOP, 0.10, DAK)      # rond dak
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.6
	mat.metallic_specular = 0.4
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Uitkijktoren"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = Vector3(PLEK.x, OmgevingData.hoogte(PLEK.x, PLEK.y), PLEK.y)
	ouder.add_child(mi)


static func _vier(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, kl: Color) -> void:
	for p: Vector3 in ([a, b, c, a, c, d] if (b - a).cross(c - a).dot(n) < 0.0 else [a, c, b, a, d, c]):
		st.set_normal(n)
		st.set_color(kl)
		st.add_vertex(p)


static func _buis(st: SurfaceTool, a: Vector3, b: Vector3, r: float, kl: Color, n: int) -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := d.cross(x)
	for i in n:
		var p := x * cos(TAU * i / n) + y * sin(TAU * i / n)
		var q := x * cos(TAU * (i + 1) / n) + y * sin(TAU * (i + 1) / n)
		_vier(st, a + p * r, a + q * r, b + q * r, b + p * r, ((p + q) * 0.5).normalized(), kl)


static func _plaat(st: SurfaceTool, p: Array, dik: float, kl: Color) -> void:
	var o := Vector3(0, -dik, 0)
	_vier(st, p[0], p[1], p[2], p[3], Vector3.UP, kl)
	_vier(st, p[0] + o, p[1] + o, p[2] + o, p[3] + o, Vector3.DOWN, kl)
	for i in 4:
		var q: Vector3 = p[(i + 1) % 4]
		_vier(st, p[i], q, q + o, p[i] + o, (q - p[i]).cross(Vector3.UP).normalized(), kl)


static func _ring(st: SurfaceTool, r0: float, r1: float, y: float, dik: float, kl: Color) -> void:
	for i in 40:
		var a := Vector3(cos(TAU * i / 40.0), 0, sin(TAU * i / 40.0))
		var b := Vector3(cos(TAU * (i + 1) / 40.0), 0, sin(TAU * (i + 1) / 40.0))
		var o := Vector3(0, y, 0)
		_plaat(st, [a * r0 + o, a * r1 + o, b * r1 + o, b * r0 + o], dik, kl)

