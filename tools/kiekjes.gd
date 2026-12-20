extends SceneTree
## Beelden vanaf vier vaste plekken, om voor en na een grafische wijziging te vergelijken.
## godot --path . --resolution 1600x900 --script res://tools/kiekjes.gd -- --kwaliteit=ultra --uit=C:/map --naam=voor
## Drukt per plek ook de tijd op de videokaart en het aantal driehoeken af. --kwaliteit houdt de instellingen van de speler erbuiten.

var _main: Node
var _uit := "user://kiekjes"
var _naam := "beeld"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--uit="):
			_uit = a.get_slice("=", 1)
		elif a.begins_with("--naam="):
			_naam = a.get_slice("=", 1)
	_go.call_deferred()


func _go() -> void:
	DirAccess.make_dir_recursive_absolute(_uit)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 60:
		await process_frame
	_main = current_scene
	_main.set_process(false)
	_main.set_physics_process(false)
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var plekken := _plekken()
	for k: String in plekken:
		await _plaat(k, plekken[k])
	quit()


func _plekken() -> Dictionary:
	var lake: LakeData = _main.lake
	var p := {"steiger": _main.camera.global_transform}
	var midden := Vector3(250, 2.4, 0)
	p["midden"] = Transform3D(Basis.from_euler(Vector3(0.015, -PI / 2, 0)), midden)
	var zon: Vector3 = _main.sun_dir
	p["tegenlicht"] = Transform3D(Basis.IDENTITY, midden).looking_at(midden + Vector3(zon.x, 0.03, zon.z), Vector3.UP)
	# 75 m uit een stuk oever zonder terrein
	var best: Vector2 = lake.lake_shore[0]
	for q: Vector2 in lake.lake_shore:
		if q.distance_to(Vector2(450, -150)) < best.distance_to(Vector2(450, -150)):
			best = q
	var gr: Vector2 = lake.land_grad(best.x, best.y).normalized()
	var oog := Vector3(best.x - gr.x * 75.0, 2.2, best.y - gr.y * 75.0)
	p["oever"] = Transform3D(Basis.IDENTITY, oog).looking_at(Vector3(best.x - gr.y * 45.0, 6.0, best.y + gr.x * 45.0), Vector3.UP)
	return p


func _plaat(plek: String, xf: Transform3D) -> void:
	var tijden: Array[float] = []
	for f in 90:
		_main.camera.global_transform = xf
		_main.water_sys.update_water(xf.origin, _main.cam_tgt, Vector2(1, 0), 0.0, 0.0, 0.0, 0.0, _main.camera)
		await process_frame
		if f >= 30:
			tijden.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_uit, plek, _naam])
	tijden.sort()
	print("%s_%s  videokaart %.2f ms (middelste van %d)  driehoeken %d" % [plek, _naam, tijden[tijden.size() / 2], tijden.size(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
