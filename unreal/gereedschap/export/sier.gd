extends "basis.gd"
# Kozijnen, deuren, goten, lijsten en balkons van de huizen langs het water. Een raam rekt in Godot in de shader; hier krijgt elke soort
# een paar modellen op maat (sier_*.glb), waar plas/sier.py het model kiest dat het dichtst bij de echte maat zit.

## Welke modellen er zijn: soort * 100 + breedte * 10 + hoogte. De maten die in de plas en Harderhaven meer dan 60 keer voorkomen.
const MODELLEN := [2, 11, 12, 102, 112, 121, 122, 131, 132, 203, 213, 221, 223, 313, 403, 413, 423, 433, 502, 510, 511, 512, 520, 521, 522, 621]
const MATEN_B := [0.7, 1.0, 1.5, 2.2, 3.2]
const MATEN_H := [0.7, 1.1, 1.6, 2.3, 3.2]

func sier(modellen := true) -> void:
	var d := OmgevingData.lees("sier.bin")
	if d.is_empty(): return
	var ramen := StreamPeerBuffer.new()
	var balken := StreamPeerBuffer.new()
	var tel := {}
	var n := Vector2i.ZERO
	for deel: Dictionary in d["delen"]:
		var r: PackedFloat32Array = deel["raam"]
		for i in range(0, r.size(), 9):
			# x y z draai, dan de rek in de breedte en de hoogte, model en kleur
			var k := _dichtst(int(r[i + 6]), r[i + 4], r[i + 5])
			tel[k] = tel.get(k, 0) + 1
			for q in [r[i], r[i + 1], r[i + 2], r[i + 3], r[i + 4] / MATEN_B[k / 10 % 10], r[i + 5] / MATEN_H[k % 10], k, r[i + 8]]: ramen.put_float(q)
			n.x += 1
		var b: PackedFloat32Array = deel["balk"]
		for i in range(0, b.size(), 9):
			for q in 9: balken.put_float(b[i + q])
			n.y += 1
	var f := FileAccess.open(UIT + "sier.bin", FileAccess.WRITE)
	f.store_32(n.x)
	f.store_32(n.y)
	f.store_buffer(ramen.data_array)
	f.store_buffer(balken.data_array)
	f.close()
	print("sier: ", n.x, " ramen, ", n.y, " balken, ", tel.size(), " maten")
	if modellen: _modellen()

func _dichtst(soort: int, b: float, h: float) -> int:
	var beste := INF
	var keus := 0
	for k: int in MODELLEN:
		var rek := absf(log(MATEN_B[k / 10 % 10] / b)) + absf(log(MATEN_H[k % 10] / h))
		if k / 100 == soort and rek < beste:
			beste = rek
			keus = k
	return keus

## Alle maten van alle soorten, zodat Harderhaven dezelfde modellen kan gebruiken.
func _modellen() -> void:
	var maker := Sier.new()
	Sier.raam_mat = ShaderMaterial.new()
	var stof := {Sier.LIJST: vlak("sier_lijst", Color.WHITE, 0.45), Sier.GLAS: vlak("sier_glas", Color(0.05, 0.05, 0.05), 0.05), Sier.DORPEL: vlak("sier_dorpel", Color(0.636, 0.628, 0.6), 0.85), Sier.PANEEL: vlak("sier_paneel", Color.WHITE, 0.45)}
	for k: int in MODELLEN:
		var a := maker._raam(k / 100, true).surface_get_arrays(0)
		var b := Bak.new()
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for deel: int in [Sier.LIJST, Sier.GLAS, Sier.DORPEL, Sier.PANEEL]:
			var e := []
			e.resize(Mesh.ARRAY_MAX)
			e[Mesh.ARRAY_VERTEX] = PackedVector3Array()
			e[Mesh.ARRAY_NORMAL] = PackedVector3Array()
			for i in V.size():
				if int(a[Mesh.ARRAY_TEX_UV2][i].x) != deel: continue
				var q: Vector2 = a[Mesh.ARRAY_TEX_UV][i]
				e[Mesh.ARRAY_VERTEX].append(V[i] + Vector3(q.x * MATEN_B[k / 10 % 10], q.y * MATEN_H[k % 10], 0.0))
				e[Mesh.ARRAY_NORMAL].append(a[Mesh.ARRAY_NORMAL][i])
			if not e[Mesh.ARRAY_VERTEX].is_empty(): erbij(b, stof[deel], e, Transform3D.IDENTITY, PackedVector2Array())
		bewaar(b, "sier_%d" % k)
	maker.free()
	var kist := Bak.new()
	erbij(kist, stof[Sier.LIJST], BoxMesh.new().get_mesh_arrays(), Transform3D.IDENTITY, PackedVector2Array())
	bewaar(kist, "sier_balk")
