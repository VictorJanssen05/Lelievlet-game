extends SceneTree
## Snelle beelden van alleen het terrein van Maasgroep 18 (zonder water, boten en fysica), vanaf de plekken van Caspers foto's.
## godot --path . --resolution 1280x960 --script res://tools/kiek_terrein.gd -- --uit=C:/map --naam=na [--alleen=welpen] [--niveau=1]

## naam -> [oog, kijkpunt, beeldhoek] in de assen van Terrein (X = richting water, Z = naar de RWV, y = 0 op de tegels)
const PLEKKEN := {
	"overkapping": [Vector3(-25.6, 1.7, 6.6), Vector3(-35.2, 1.1, 13.4), 62.0],
	"mast": [Vector3(-27.4, 1.7, 4.0), Vector3(-36.0, 3.6, 12.6), 78.0],
	"achttien": [Vector3(-28.9, 1.75, 8.55), Vector3(-29.2, 0.1, 10.3), 60.0],
	"rek": [Vector3(-27.2, 1.75, 9.4), Vector3(-36.2, 1.2, 13.8), 60.0],
	"welpen": [Vector3(-30.0, 1.7, 8.6), Vector3(-38.6, 1.9, -1.4), 66.0],
	"paaltjes": [Vector3(-34.6, 1.8, 2.6), Vector3(-40.4, 0.7, -1.8), 66.0],
	"deur": [Vector3(-39.9, 1.75, 3.4), Vector3(-37.4, 0.8, -3.4), 72.0],
	"boven": [Vector3(-30.0, 24.0, 5.0), Vector3(-36.0, 0.0, 4.0), 55.0],
	"loods": [Vector3(-38.0, 1.8, 4.2), Vector3(-41.0, 1.6, 10.5), 70.0],
}


func _initialize() -> void:
	_go.call_deferred()


func _optie(naam: String, anders: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % naam):
			return a.get_slice("=", 1)
	return anders


func _go() -> void:
	var uit := _optie("uit", "user://kiekjes")
	var alleen := _optie("alleen", "")
	DirAccess.make_dir_recursive_absolute(uit)
	Grafisch.zet(int(_optie("niveau", "1")))
	var lake := LakeData.new()
	lake.load_from_file()
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.72, 0.80, 0.88)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.80, 0.86, 0.95)
	we.environment.ambient_light_energy = 0.6
	we.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	root.add_child(we)
	var zon := DirectionalLight3D.new()
	zon.light_energy = 1.1
	zon.shadow_enabled = true
	zon.directional_shadow_max_distance = 60.0
	root.add_child(zon)
	var bouw := MaasgroepBuilder.new()
	root.add_child(bouw)
	var site := MaasgroepSite.new(lake)
	site.berths = []      # zonder boten: scheelt veel tijd
	bouw.build(site, lake, null)
	zon.look_at_from_position(Vector3.ZERO, bouw.terrein.global_basis * Vector3(-0.45, -0.75, 0.55))
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	for k: String in PLEKKEN:
		if alleen != "" and not k in alleen.split(","):
			continue
		var p: Array = PLEKKEN[k]
		cam.fov = p[2]
		cam.look_at_from_position(bouw.terrein.to_global(p[0]), bouw.terrein.to_global(p[1]))
		for i in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [uit, k, _optie("naam", "beeld")])
		print("klaar: ", k)
	quit()
