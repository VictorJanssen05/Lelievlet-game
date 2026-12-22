extends SceneTree
## Beelden van de kaart (oevers, Maasgroep 18, sluis, skyline) om de echte Kralingse Plas te controleren.
## godot --path . --resolution 1600x900 --script res://tools/kaart/kiek_kaart.gd -- --uit=C:/map --naam=na [--alleen=sluis]

var _main: Node
var _uit := "user://kiekjes"
var _naam := "kaart"
var _alleen := ""
var _n := 40
var _tijd := -1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--uit="):
			_uit = a.get_slice("=", 1)
		elif a.begins_with("--naam="):
			_naam = a.get_slice("=", 1)
		elif a.begins_with("--tijd="):
			_tijd = int(a.get_slice("=", 1))
		elif a.begins_with("--beeldjes="):
			_n = int(a.get_slice("=", 1))
		elif a.begins_with("--alleen="):
			_alleen = a.get_slice("=", 1)
	_go.call_deferred()


func _go() -> void:
	DirAccess.make_dir_recursive_absolute(_uit)
	change_scene_to_file("res://scenes/main.tscn")
	for i in int(_n * 2.5):
		await process_frame
	_main = current_scene
	while _main.process_mode == Node.PROCESS_MODE_DISABLED:      # het laadscherm is nog bezig
		await process_frame
	for i in 4:
		await process_frame
	_main.set_process(false)
	_main.set_physics_process(false)
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	if _tijd >= 0:      # vast tijdstip (0 dag, 1 golden hour, 2 schemering, 3 nacht)
		for i in 3:
			_main.daylight.sky_tick = 1.0
			_main.daylight.update(0.1, _main.env, _main.water_sys, _tijd)
	_main.camera.far = maxf(_main.camera.far, 9000.0)
	var plekken := _plekken()
	for k: String in plekken:
		if _alleen == "" or k in _alleen.split(","):
			await _plaat(k, plekken[k])
	quit()


func _kijk(oog: Vector3, doel: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, oog).looking_at(doel, Vector3.UP)


func _plekken() -> Dictionary:
	var lake: LakeData = _main.lake
	var p := {}
	p["overzicht"] = _kijk(Vector3(250, 900, 1100), Vector3(-80, 0, -60))
	var k: Array = lake.poi.get("kade", [-566.6, -68.4])
	p["maasgroep"] = _kijk(Vector3(k[0] + 110, 9, k[1] + 30), Vector3(k[0], 2, k[1]))
	p["maasgroep_boven"] = _kijk(Vector3(k[0] + 90, 120, k[1] + 70), Vector3(k[0] - 10, 0, k[1] + 10))
	var sl: Dictionary = lake.poi.get("sluis", {})
	if not sl.is_empty():
		var bi := Vector2(sl["as"][1][0], sl["as"][1][1])
		var bu := Vector2(sl["as"][0][0], sl["as"][0][1])
		var r := (bi - bu).normalized()
		var oog := bi + r * 90.0
		p["sluis"] = _kijk(Vector3(oog.x, 3.0, oog.y), Vector3(bu.x, 1.0, bu.y))
		p["sluis_boven"] = _kijk(Vector3(bi.x + r.x * 50 + 20, 70, bi.y + r.y * 50 + 40), Vector3(bu.x + 8, 0, bu.y))
	p["zuidwest"] = _kijk(Vector3(-100, 2.0, 60), Vector3(-560, 6, 420))
	p["zuid"] = _kijk(Vector3(-150, 2.0, 330), Vector3(-230, 8, 700))
	p["noord"] = _kijk(Vector3(0, 2.0, -250), Vector3(60, 8, -700))
	p["wijk"] = _kijk(Vector3(-430, 70, 330), Vector3(-650, 0, 620))
	p["huis0"] = _kijk(Vector3(-1079, lake.ground_h(-1079, 565, 30.0) + 2.2, 565), Vector3(-1055, 5.5, 576))
	p["huis1"] = _kijk(Vector3(-1074, lake.ground_h(-1074, 618, 30.0) + 2.2, 618), Vector3(-1051, 5.5, 630))
	p["gevels"] = _kijk(Vector3(-395, 3.0, 268), Vector3(-560, 6, 380))
	p["plaszoom"] = _kijk(Vector3(330, 2.0, 330), Vector3(440, 5, 400))
	p["molens1"] = _kijk(Vector3(352, 2.2, 385), Vector3(402, 5, 401))
	p["molens2"] = _kijk(Vector3(338, 2.2, 455), Vector3(388, 5, 476))
	p["molens3"] = _kijk(Vector3(368, 2.2, 340), Vector3(412, 4, 371))
	p["molens4"] = _kijk(Vector3(374, 2.4, 402), Vector3(402, 3.5, 392))
	p["weg"] = _kijk(Vector3(-315.5, 3.6, 501.1), Vector3(-341.8, 1.3, 486.6))
	p["straat"] = _kijk(Vector3(-470, 4.4, 300), Vector3(-560, 5, 380))
	p["skyline"] = _kijk(Vector3(150, 2.4, 300), Vector3(-1700, 30, 2600))
	p["oostoever"] = _kijk(Vector3(-200, 2.4, 0), Vector3(800, 15, -100))
	return p


func _plaat(plek: String, xf: Transform3D) -> void:
	for f in _n:
		_main.camera.global_transform = xf
		_main.water_sys.update_water(xf.origin, _main.cam_tgt, Vector2(1, 0), 0.0, 0.0, 0.0, 0.0, _main.camera)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_uit, plek, _naam])
	print("%s_%s klaar" % [plek, _naam])
