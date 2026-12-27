extends "haven.gd"
# De twee sluizen van de vaarroute: kades, brug en steigers in route_sluis; deurbladen en lampen los, want die beweegt het spel (VletSluis.cpp).
const BEELD := 256             # beeldpunten per plaatje van de stenen
const STENEN := [[Vector2(0.22, 0.065), Vector2i(8, 16), 0.006], [Vector2(0.95, 0.42), Vector2i(4, 4), 0.012], [Vector2(0.6, 0.6), Vector2i(4, 4), 0.012]]      # maat (m), stenen per plaatje, voeg (m)

func sluis(klein) -> void:
	var groot := palet_img.duplicate() as Image
	groot.resize(1024, 1024, Image.INTERPOLATE_NEAREST)
	var pal := beeldmat("palet", ImageTexture.create_from_image(groot), klein.roughness)
	var bouw := SluisBouw.new()
	bouw.bouw()
	v.add_child(bouw)
	var deuren := RouteSluizen.new()
	deuren.bouw(v.env, v.lake.route)
	v.add_child(deuren)
	var los_ := {}      # wat het spel zelf beweegt
	var bol: MeshInstance3D = null
	for d: Array in deuren._deuren:
		for blad: Node3D in d[2]: los_[blad] = true
		for n in deuren.get_children():
			if n is MeshInstance3D and n.material_override == d[3]:
				los_[n] = true
				bol = n
		if d[1] == 0:
			var b := Bak.new()
			var blad: Node3D = d[2][0]
			for n: MeshInstance3D in blad.get_children(): erin(b, n, blad.global_transform.affine_inverse(), pal)
			bewaar(b, "sluis_deur_%d" % d[0]["nr"])
	for licht: Array in [["groen", Color(0.05, 0.9, 0.25)], ["rood", Color(0.95, 0.06, 0.03)]]:
		var b := Bak.new()
		var m := vlak("lamp_" + licht[0], licht[1], 0.4)
		m.emission_enabled = true
		m.emission = licht[1].srgb_to_linear().srgb_to_linear()      # Godot schrijft deze kleur twee keer te licht weg: zonder dit is rood bijna roze
		m.emission_energy_multiplier = 1.0
		erbij(b, m, bol.mesh.surface_get_arrays(0) if bol.mesh is ArrayMesh else (bol.mesh as PrimitiveMesh).get_mesh_arrays(), Transform3D.IDENTITY, PackedVector2Array())
		bewaar(b, "sluis_lamp_" + licht[0])
	var vast := Bak.new()
	var blad := Bak.new()      # planten; die zijn er hier niet
	for n: Node in bouw.get_children() + deuren.get_children():
		if not n is MeshInstance3D or los_.has(n) or n.mesh == null: continue
		var mt = n.material_override
		if mt is ShaderMaterial and mt.shader.resource_path.get_file() == "sluis.gdshader": _steen(vast, n, mt)
		else: haven_deel(vast, blad, n, null, Transform3D.IDENTITY, pal)
	bewaar(vast, "route_sluis")
	bouw.free()
	deuren.free()

## Metselwerk, blokken of tegels: dezelfde maten als shaders/route/sluis.gdshader, met de voegen in een plaatje.
func _steen(b: Bak, n: MeshInstance3D, mt: ShaderMaterial) -> void:
	var soort: int = _p(mt, "u_soort", 0)
	var langs: Vector2 = _p(mt, "u_as", Vector2.RIGHT)
	var dwars := Vector2(-langs.y, langs.x)
	var maat: Vector2 = STENEN[soort][0] * Vector2(STENEN[soort][1])
	if not mat_cache.has(mt): mat_cache[mt] = beeldmat("steen_%d" % mat_cache.size(), _stenen(soort, _p(mt, "u_kleur", Color.GRAY), _p(mt, "u_voeg", Color.DIM_GRAY)), 0.9)
	for s in n.mesh.get_surface_count():
		var a := n.mesh.surface_get_arrays(s)
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var U := PackedVector2Array(); U.resize(V.size())
		for i in V.size():
			var w := n.global_transform * V[i]
			var q := (n.global_transform.basis * N[i]).normalized()
			var l := Vector2(w.x, w.z).dot(langs)
			var d := Vector2(w.x, w.z).dot(dwars)
			U[i] = (Vector2(l, d) if absf(q.y) > 0.6 else Vector2(l if absf(Vector2(q.x, q.z).dot(dwars)) > 0.7 else d, -w.y)) / maat
		erbij(b, mat_cache[mt], a, n.global_transform, U)

func _stenen(soort: int, kleur: Color, voeg: Color) -> ImageTexture:
	var aantal: Vector2i = STENEN[soort][1]
	var maat: Vector2 = STENEN[soort][0]
	var im := Image.create(BEELD * 2, BEELD * 2, false, Image.FORMAT_RGB8)
	im.fill(voeg)
	var vak := Vector2(im.get_size()) / Vector2(aantal)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8 + soort
	var rand := maxf(1.0, STENEN[soort][2] / maat.x * vak.x)
	for j in aantal.y:
		for i in range(-1, aantal.x):
			var toon := rng.randf_range(0.80, 1.15)
			if i == -1 and j % 2 == 1:      # de halve steen links is het eind van de laatste steen rechts
				toon = 1.0
			if i == aantal.x - 1 and j % 2 == 1: toon = 1.0
			var van := Vector2((i + 0.5 * (j % 2)) * vak.x, j * vak.y)
			im.fill_rect(Rect2i(Vector2i((van + Vector2(rand, rand)).round()), Vector2i((vak - Vector2(rand, rand) * 2.0).round())), Color(kleur.r * toon, kleur.g * toon, kleur.b * toon))
	return ImageTexture.create_from_image(im)
