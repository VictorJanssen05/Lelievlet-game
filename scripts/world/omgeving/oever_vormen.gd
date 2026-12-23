class_name OeverVormen
extends RefCounted
## Vormen voor OeverGroen: polletjes van 1 m hoog, de plek bepaalt de maat. Kleur = hoekpunt x kleur per pol.
## UV.y = hoogte langs de spriet, UV2.x = 1: verkleurt mee bij golden hour (shaders/omgeving/oever.gdshader).

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## Gebogen spriet van voet p, richting r, hoogte h, uitwijking u, breedte b; kleur onder en boven.
static func _spriet(st: SurfaceTool, p: Vector3, r: Vector3, h: float, u: float, b: float, k0: Color, k1: Color, t0 := 0.0) -> void:
	var z := Vector3(-r.z, 0, r.x) * b * 0.5
	var n := (Vector3.UP * 0.75 + r * 0.45).normalized()
	var m := p + r * u * 0.32 + Vector3(0, h * 0.58, 0)
	var top := p + r * u + Vector3(0, h, 0)
	for q in [[p - z, 0.0], [p + z, 0.0], [m + z * 0.85, 0.58], [p - z, 0.0], [m + z * 0.85, 0.58], [m - z * 0.85, 0.58], [m - z * 0.85, 0.58], [m + z * 0.85, 0.58], [top, 1.0]]:
		st.set_color(k0.lerp(k1, q[1]))
		st.set_normal(n)
		st.set_uv(Vector2(u * 9.0, lerpf(t0, 1.0, q[1])))
		st.set_uv2(Vector2.RIGHT)
		st.add_vertex(q[0])


## Blad opzij van een stengel: omhoog en dan overhangend.
static func _blad(st: SurfaceTool, p: Vector3, r: Vector3, l: float, b: float, k0: Color, k1: Color, t: float) -> void:
	var z := Vector3(-r.z, 0, r.x) * b * 0.5
	var m := p + r * l * 0.5 + Vector3(0, l * 0.30, 0)
	var e := p + r * l + Vector3(0, l * 0.12, 0)
	for q in [[p - z * 0.6, k0], [p + z * 0.6, k0], [m + z, k1], [p - z * 0.6, k0], [m + z, k1], [m - z, k1], [m - z, k1], [m + z, k1], [e, k1]]:
		st.set_color(q[1])
		st.set_normal((Vector3.UP * 0.8 + r * 0.3).normalized())
		st.set_uv(Vector2(t * 7.0, t))
		st.set_uv2(Vector2.RIGHT)
		st.add_vertex(q[0])


static func gras(n: int, b: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var st := _st()
	for i in n:
		var r := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var h := rng.randf_range(0.45, 1.0)
		var kl := Color(1, 1, 1) * rng.randf_range(0.75, 1.2)
		_spriet(st, r * 0.2 * sqrt(rng.randf()), Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU), h, rng.randf_range(0.04, 0.16) * 0.9, b * rng.randf_range(0.7, 1.3), kl * 0.8, kl * 1.15)
	return st.commit()


const PLUIM := Color(1.3, 0.72, 1.5)      # x de kleur van de pol

## sliertjes = aantal per pluim: ver weg een paar dikke in plaats van veel dunne
static func riet(stengels: int, bladeren: int, dik: float, sliertjes: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var st := _st()
	for i in stengels:
		var p := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * 0.42 * sqrt(rng.randf())
		var r := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var h := rng.randf_range(0.72, 1.0)
		var u := rng.randf_range(0.03, 0.14)
		var kl := Color(1, 1, 1) * rng.randf_range(0.8, 1.2)
		_spriet(st, p, r, h, u, 0.014 * dik, kl, kl)
		# lange bladeren, afwisselend links en rechts, met een knik omlaag
		for b in bladeren:
			var t := 0.25 + 0.7 / bladeren * b + rng.randf() * 0.06
			var v := p + r * u * t * t + Vector3(0, h * t, 0)
			var br := r.rotated(Vector3.UP, PI * b + rng.randf_range(-0.7, 0.7))
			_blad(st, v, br, rng.randf_range(0.26, 0.42), 0.030 * dik, kl * 0.95, kl * 1.2, t)
		if i % 3 != 2:      # pluim
			# losse sliertjes die naar één kant hangen
			var top := p + r * u + Vector3(0, h - 0.10, 0)
			for a in sliertjes:
				var hoog := (a + 0.5) / sliertjes
				var v := top + Vector3(0, 0.12 * hoog, 0)
				var ri := r.rotated(Vector3.UP, rng.randf_range(-1.3, 1.3))
				var z := Vector3(-ri.z, 0, ri.x) * 0.010 * dik * sqrt(7.0 / sliertjes)
				var e := v + ri * rng.randf_range(0.035, 0.075) + Vector3(0, rng.randf_range(0.05, 0.09), 0)
				var m := v.lerp(e, 0.5) + Vector3(0, 0.018, 0)
				for q: Vector3 in [v, m + z, e, v, e, m - z]:
					st.set_color(PLUIM * (0.8 + 0.3 * hoog))
					st.set_normal((Vector3.UP + r * 0.4).normalized())
					st.set_uv(Vector2(u, 1.0))
					st.set_uv2(Vector2.ZERO)
					st.add_vertex(q)
	return st.commit()


static func bloem(kl: Color, r: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var st := _st()
	var gr := Color(0.10, 0.20, 0.04)
	for i in 5:
		var p := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
		var ri := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var h := rng.randf_range(0.75, 1.1)
		_spriet(st, p, ri, h, 0.05, 0.008, gr, gr)
		var top := p + ri * 0.05 + Vector3(0, h, 0)
		for a in 6:
			var u := Vector3.RIGHT.rotated(Vector3.UP, a * TAU / 6.0)
			var w := Vector3.RIGHT.rotated(Vector3.UP, (a + 1) * TAU / 6.0)
			for q in [top + Vector3(0, -0.01, 0), top + u * r + Vector3(0, 0.03, 0), top + w * r + Vector3(0, 0.03, 0)]:
				st.set_color(kl)
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(0, 1))
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(q)
	return st.commit()


## Kattenstaart: hoge paarse aren.
static func aar(kl: Color) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var st := _st()
	var gr := Color(0.11, 0.19, 0.05)
	for i in 6:
		var p := Vector3(rng.randf_range(-0.18, 0.18), 0, rng.randf_range(-0.18, 0.18))
		var ri := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var h := rng.randf_range(0.8, 1.35)
		_spriet(st, p, ri, h, 0.05, 0.012, gr, gr)
		for b in 6:
			_blad(st, p + Vector3(0, h * (0.12 + 0.08 * b), 0), ri.rotated(Vector3.UP, b * 2.4), 0.13, 0.03, gr, gr * 1.4, 0.4)
		for a in 3:
			var z := Vector3.RIGHT.rotated(Vector3.UP, a * PI / 3.0) * 0.026
			var v0 := p + ri * 0.02 + Vector3(0, h * 0.60, 0)
			var v1 := p + ri * 0.05 + Vector3(0, h * 1.04, 0)
			for q in [v0 - z, v0 + z, v1, v0 - z * 0.9, v0 + z * 0.9, v0 - Vector3(0, 0.04, 0)]:
				st.set_color(kl * rng.randf_range(0.8, 1.2))
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(0, 0.9))
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(q)
	return st.commit()


## Drijvend blad met een inkeping, soms met een witte bloem.
static func lelie() -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for k in 5:
		var c := Vector3(rng.randf_range(-0.55, 0.55), 0.004 * k, rng.randf_range(-0.55, 0.55))
		var r := rng.randf_range(0.11, 0.19)
		var d := rng.randf() * TAU
		var kl := Color(0.045, 0.125, 0.03).lerp(Color(0.12, 0.20, 0.045), rng.randf())
		for a in 11:
			var u := Vector3.RIGHT.rotated(Vector3.UP, d + a * TAU * 0.94 / 11.0) * r
			var w := Vector3.RIGHT.rotated(Vector3.UP, d + (a + 1) * TAU * 0.94 / 11.0) * r
			for q in [c, c + u + Vector3(0, 0.008, 0), c + w + Vector3(0, 0.008, 0)]:
				st.set_color(kl if q == c else kl * 1.2)
				st.set_normal(Vector3.UP)
				st.add_vertex(q)
		if k == 0:
			for laag in 2:
				for a in 8:
					var u := Vector3.RIGHT.rotated(Vector3.UP, a * TAU / 8.0 + laag * 0.4)
					var z := Vector3(-u.z, 0, u.x) * 0.022
					var t := c + Vector3(0, 0.02, 0)
					var e := t + u * (0.085 - 0.03 * laag) + Vector3(0, 0.035 + 0.04 * laag, 0)
					for q in [t, t + u * 0.045 + z + Vector3(0, 0.02, 0), e, t, e, t + u * 0.045 - z + Vector3(0, 0.02, 0)]:
						st.set_color(Color(0.92, 0.90, 0.86) if laag == 0 else Color(0.95, 0.85, 0.55))
						st.set_normal(Vector3.UP)
						st.add_vertex(q)
	return st.commit()
