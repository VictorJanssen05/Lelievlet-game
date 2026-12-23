extends SceneTree
## Headless test voor de tekenvolgorde van het bos (BosVolgorde) en de strakke kaartjes (Bos).
## Run: godot --headless --path . --script res://tests/test_bos.gd

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	print("== volgorde binnen een vak")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := 700
	var per := BosVolgorde.PER_BOOM
	var g := PackedFloat32Array()
	g.resize(n * per)
	for i in n:
		g[i * per + 3] = rng.randf() * Bos.VAK
		g[i * per + 11] = rng.randf() * Bos.VAK
		g[i * per + 19] = i      # nummer van de boom
	var oog := Vector2(-30, 50)
	var s := BosVolgorde.gesorteerd(g, oog)
	var goed := s.size() == g.size()
	var gezien := {}
	var vorige := 0.0
	for i in n:
		var nr := int(s[i * per + 19])
		gezien[nr] = true
		var d := Vector2(s[i * per + 3], s[i * per + 11]).distance_to(oog)
		goed = goed and d >= vorige - 0.02 and s[i * per + 3] == g[nr * per + 3] and s[i * per + 11] == g[nr * per + 11]
		vorige = d
	_assert(goed, "bomen staan van dichtbij naar ver, met hun eigen gegevens")
	_assert(gezien.size() == n, "geen boom kwijt of dubbel")

	print("== het echte bos")
	var lake := LakeData.new()
	lake.load_from_file("res://data/plas.json")
	var wereld := Node3D.new()
	root.add_child(wereld)
	var cam := Camera3D.new()
	wereld.add_child(cam)
	cam.current = true
	cam.position = Vector3(250, 2.4, 0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrein/boomkaart.gdshader")
	var bos := Bos.new()
	bos.zet(wereld, lake, MaasgroepSite.new(lake), [], mat)
	_assert(bos.aantal() > 10000, "%d bomen" % bos.aantal())
	_assert((mat.get_shader_parameter("u_rand") as PackedVector2Array).size() == Bos.SOORTEN.size() * 8, "elke soort heeft een omtrek van 8 punten")
	await process_frame
	await process_frame
	_assert(_ringen_goed(wereld, bos, cam), "dichtbij wordt eerst getekend")
	cam.position = Vector3(-450, 2.4, 100)
	await process_frame
	await process_frame
	_assert(_ringen_goed(wereld, bos, cam), "ook na verplaatsen van de camera")
	print("DONE: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _ringen_goed(wereld: Node3D, bos: Bos, cam: Camera3D) -> bool:
	var oog := Vector2(cam.position.x, cam.position.z)
	var n := 0
	for mi in wereld.get_children():
		if not mi is MultiMeshInstance3D:
			continue
		var hoek := Vector2(mi.custom_aabb.position.x + 20.0, mi.custom_aabb.position.z + 20.0)
		var ring := bos.mats.find(mi.material_override)
		var af := BosVolgorde.afstand(hoek, oog)
		if af > Bos.RINGEN[ring] or (ring > 0 and af <= Bos.RINGEN[ring - 1]) or mi.material_override.render_priority != ring + 1:
			return false
		n += 1
	return n > 50
