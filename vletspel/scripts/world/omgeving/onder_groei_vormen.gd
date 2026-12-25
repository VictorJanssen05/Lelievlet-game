class_name OnderGroeiVormen
extends RefCounted
## Het gazon van OnderGroei: een lapje van 1 x 1 m op ware hoogte.

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## Lapje kort gras van 1 x 1 m; een lichtere versie heeft minder maar bredere sprieten. bloemen = madeliefjes erin.
static func gazon(sprieten: int, breed: float, bloemen := 0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var st := _st()
	for i in sprieten:
		var p := Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5)
		var r := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var h := rng.randf_range(0.035, 0.085)
		var kl := Color(0.92, 1.0, 0.85).lerp(Color(1.35, 1.12, 1.0), rng.randf() * rng.randf()) * rng.randf_range(0.8, 1.15)
		for q: Array in [[p - r * breed * 0.5, 0.0], [p + r * breed * 0.5, 0.0], [p + Vector3(rng.randf_range(-0.03, 0.03), h, rng.randf_range(-0.03, 0.03)), 1.0]]:
			st.set_color(kl)
			st.set_uv(Vector2(0.0, q[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(q[0])
	for i in bloemen:
		var p := Vector3(rng.randf() - 0.5, rng.randf_range(0.055, 0.085), rng.randf() - 0.5)
		for a in 5:
			for q: Array in [[Vector3.ZERO, Color(7.0, 3.6, 0.6)], [Vector3.RIGHT.rotated(Vector3.UP, a * TAU / 5.0) * 0.016, Color(7.0, 4.8, 18.0)], [Vector3.RIGHT.rotated(Vector3.UP, (a + 1) * TAU / 5.0) * 0.016, Color(7.0, 4.8, 18.0)]]:
				st.set_color(q[1])
				st.set_uv(Vector2(0.0, 0.7))
				st.set_normal(Vector3.UP)
				st.add_vertex(p + q[0])
	return st.commit()
