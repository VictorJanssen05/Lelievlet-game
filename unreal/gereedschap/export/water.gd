extends "basis.gd"
# Het net voor het water, en het ijkblokje waarmee Unreal de assen controleert.

func water() -> void:
	# een rooster dat naar buiten toe grover wordt
	var n := 220      # vakjes van 0,25 m bij de boot; VletWater.cpp schuift het net met dezelfde stap
	var lijn := PackedFloat32Array()
	for i in range(-n, n + 1):
		var t := absf(i) / float(n)
		lijn.append(signf(i) * (t * 55.0 + pow(t, 6.0) * 5000.0))
	var W := lijn.size()
	var V := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var I := PackedInt32Array()
	for z in W:
		for x in W:
			V.append(Vector3(lijn[x], 0, lijn[z])); N.append(Vector3.UP); U.append(Vector2(x, z) / W)
	for z in W - 1:
		for x in W - 1:
			var a := z * W + x
			I.append_array([a, a + 1, a + W, a + 1, a + W + 1, a + W])
	var b := Bak.new()
	b.delen[vlak("water", Color(.02, .05, .06), 0.05)] = [V, N, U, I]
	bewaar(b, "water")

func ijk() -> void:
	var b := Bak.new()
	var bm := BoxMesh.new(); bm.size = Vector3(.5, .5, .5)
	erbij(b, vlak("ijk", Color.RED, .5), bm.get_mesh_arrays(), Transform3D(Basis.IDENTITY, Vector3(1, 2, 3)), PackedVector2Array())
	bewaar(b, "ijk")
