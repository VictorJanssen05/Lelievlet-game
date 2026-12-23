extends SceneTree
## Maakt de proefbeelden (uitleg: LEESMIJ.md).
## godot --path . --resolution 1920x1080 --script res://tools/natuurproef/kiek.gd -- --uit=/tmp/proef
const MIDDEN := Vector3(384, 0, 440)
const PLEKKEN := {"molen": [Vector3(364, 2.0, 420), Vector3(396, 5.0, 446), 52.0], "oever": [Vector3(384, 1.9, 424), Vector3(418, 3.6, 420), 60.0]}
var _main: Node
var _uit := "user://natuurproef"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--uit="):
			_uit = a.get_slice("=", 1)
	_go.call_deferred()


func _go() -> void:
	DirAccess.make_dir_recursive_absolute(_uit)
	Grafisch.zet(3)
	Grafisch.zet_los("auto_schaal", false)
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	while current_scene == null or current_scene.process_mode == Node.PROCESS_MODE_DISABLED or current_scene.get("walker") == null:
		await process_frame
	_main = current_scene
	_main.set_process(false)
	_main.set_physics_process(false)
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var soort := GDScript.new()
	soort.source_code = FileAccess.get_file_as_string("res://tools/natuurproef/proef.gd")
	soort.reload()
	var proef: RefCounted = soort.new()
	proef.vorm()
	await proef.fotografeer(self)
	soort.licht_nu(_main)
	await _platen("0-nu")
	for s: String in ["1-zomer", "2-goud", "3-wild"]:
		proef.zet(_main, s.substr(2), MIDDEN)
		await _platen(s)
		proef.weg()
	quit()


func _platen(naam: String) -> void:
	for k: String in PLEKKEN:
		var v: Array = PLEKKEN[k]
		for i in 5:
			_main.camera.global_transform = Transform3D(Basis.IDENTITY, v[0]).looking_at(v[1], Vector3.UP)
			_main.camera.fov = v[2]
			_main.water_sys.update_water(v[0], v[0], Vector2(1, 0), 0.0, 0.0, 0.0, 0.0, _main.camera)
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s-%s.png" % [_uit, k, naam])
