extends SceneTree
## Headless test: kleine dingen vallen op afstand uit schaduw en spiegeling (KleinSpul), en de spiegeling slaat over
## als er geen water in beeld is (WaterSystem.ziet_water).
## Run: godot --headless --path . --script res://tests/test_klein_spul.gd

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_go.call_deferred()


func _doos(ouder: Node3D, maat: float, x: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3.ONE * maat / sqrt(3.0)
	mi.mesh = b
	mi.position.x = x
	ouder.add_child(mi)
	return mi


func _go() -> void:
	print("== kleine dingen")
	var w := Node3D.new()
	root.add_child(w)
	var klein := _doos(w, 0.3, 0.0)
	var groot := _doos(w, 6.0, 0.0)
	var zonder := _doos(w, 0.3, 0.0)
	zonder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ks := KleinSpul.new()
	w.add_child(ks)
	ks.set_process(false)
	ks.erbij(w)
	_assert(ks.aantal() == 2, "grote dingen doen niet mee")
	var aan := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	ks.werk_bij(Vector3(3, 0, 0), 10)
	_assert(klein.cast_shadow == aan and klein.layers == 1, "dichtbij: schaduw en spiegeling")
	ks.werk_bij(Vector3(200, 0, 0), 10)
	_assert(klein.cast_shadow != aan and klein.layers == TerreinGroen.LAAG_KLEIN and klein.visible, "ver weg: geen van beide, wel zichtbaar")
	_assert(groot.cast_shadow == aan and groot.layers == 1, "groot blijft zoals het was")
	ks.werk_bij(Vector3(3, 0, 0), 10)
	_assert(klein.cast_shadow == aan and klein.layers == 1, "terug dichtbij: weer aan")
	_assert(zonder.cast_shadow != aan, "wat geen schaduw had krijgt er ook geen")
	klein.free()
	ks.werk_bij(Vector3.ZERO, 10)
	_assert(ks.aantal() == 1, "verdwenen dingen vallen uit de lijst")

	var romp := _doos(w, 6.0, 0.0)
	romp.name = "vhull"
	ks.erbij(w)
	var grof := romp.get_node("Schaduw") as MeshInstance3D
	ks.werk_bij(Vector3(5, 0, 0), 10)
	_assert(not grof.visible and romp.cast_shadow == aan, "andere boot dichtbij: eigen schaduw")
	ks.werk_bij(Vector3(60, 0, 0), 10)
	_assert(grof.visible and romp.cast_shadow != aan and romp.visible and grof.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "ver weg: schaduw van de grove romp")
	ks.werk_bij(Vector3(5, 0, 0), 10)
	_assert(not grof.visible and romp.cast_shadow == aan, "terug dichtbij: weer eigen schaduw")

	print("== water in beeld")
	var ws := WaterSystem.new()
	ws.lake = LakeData.new()
	ws.lake.load_from_file("res://data/plas.json")
	var cam := Camera3D.new()
	cam.fov = 55.0
	w.add_child(cam)
	# steeds dezelfde vraag, nagerekend met heel veel fijne stappen: zie je water, dan moet de spiegeling aan staan
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var gemist := 0
	var uit := 0
	var vs := cam.get_viewport().get_visible_rect().size
	var half := atan(tan(deg_to_rad(27.5)) * vs.x / vs.y)
	var west := ws.lake.sdf_min + WaterSystem.BIJ_ROUTE      # daar blijft de spiegeling altijd aan, door de vaarroute
	var gekeken := 0
	while gekeken < 250:
		var q: Vector2 = ws.lake.lake_shore[rng.randi() % ws.lake.lake_shore.size()]
		var p := q + ws.lake.land_grad(q.x, q.y) * rng.randf_range(5.0, 120.0)
		if p.x < west:
			cam.position = Vector3(p.x, 3.0, p.y)
			if not ws.ziet_water(cam):
				gemist += 1
			continue
		gekeken += 1
		var h := rng.randf() * TAU
		cam.position = Vector3(p.x, 3.0, p.y)
		cam.rotation = Vector3(rng.randf_range(-0.3, 0.3), h, 0)
		if ws.ziet_water(cam):
			continue
		uit += 1
		var voor := Vector2(-sin(h), -cos(h))
		for i in 61:
			var r := voor.rotated(lerpf(-half, half, i / 60.0))
			for s in 500:
				if ws.lake.land_sdf(p.x + r.x * s * 2.0, p.y + r.y * s * 2.0) < 0.0:
					gemist += 1
					break
	_assert(gemist == 0, "nooit uit als er binnen 1 km water in beeld is (%d gemist)" % gemist)
	# 22 op de plas alleen, 16 sinds de vaarroute: naar het westen ligt nu meer water in zicht
	_assert(uit > 10, "wel uit als je landinwaarts kijkt (%d van 250)" % uit)
	ws.free()
	print("DONE: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)
