extends SceneTree
## Snelle beelden van alleen het terrein van Maasgroep 18 (zonder water, boten en fysica), vanaf de plekken van Caspers foto's.
## godot --path . --resolution 1280x960 --script res://tools/kiek_terrein.gd -- --uit=C:/map --naam=na [--alleen=welpen] [--niveau=1]
## Met --boten=1: de havens, met alle afgemeerde boten en een vlak water (PLEKKEN_HAVEN).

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
	"arm24": [Vector3(3.5, 5.0, 8.5), Vector3(-8.0, 0.0, -2.0), 65.0],
	"steigertak": [Vector3(30.0, 6.5, -14.5), Vector3(36.0, 0.0, -2.0), 70.0],
	"loods": [Vector3(-38.0, 1.8, 4.2), Vector3(-41.0, 1.6, 10.5), 70.0],
}

## Zelfde assen, met de boten erbij
const PLEKKEN_HAVEN := {
	"foto_zuid": [Vector3(-3.0, 2.6, 15.0), Vector3(14.0, 1.0, 40.0), 72.0],
	"foto_noord": [Vector3(2.0, 2.4, -3.0), Vector3(13.0, 0.6, -24.0), 72.0],
	"stella": [Vector3(26.0, 5.0, -8.0), Vector3(12.0, 0.5, -23.0), 66.0],
	"steiger": [Vector3(22.0, 2.4, 24.6), Vector3(40.0, 0.8, 30.0), 72.0],
	"schouwen": [Vector3(44.0, 5.5, -13.0), Vector3(33.0, 0.4, -3.0), 62.0],
	"schouwen_boven": [Vector3(27.0, 34.0, -4.0), Vector3(27.1, 0.0, -4.0), 62.0],
	"lucht": [Vector3(75.0, 55.0, -45.0), Vector3(15.0, 0.0, 60.0), 62.0],
	"lucht2": [Vector3(60.0, 90.0, 130.0), Vector3(-40.0, 0.0, 230.0), 70.0],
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
	var boten := _optie("boten", "") != ""
	var maker: BoatBuilder = null
	if boten:
		var model := ModelData.new()
		model.load_from_file("res://data/lelievlet.json")
		maker = BoatBuilder.new(model, Vector3(0.45, 0.75, -0.55).normalized())
		var vlak := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(1600, 1600)
		vlak.mesh = pm
		vlak.material_override = TerreinMaterialen.std(Color(0.10, 0.16, 0.17), 0.12)
		vlak.position = Vector3(site.origin.x, 0.0, site.origin.y)
		root.add_child(vlak)
		var g := GrondMesh.bouw(lake, site)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g["verts"]
		arr[Mesh.ARRAY_INDEX] = g["indices"]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var grond := MeshInstance3D.new()
		grond.mesh = am
		grond.material_override = TerreinMaterialen.std(Color(0.25, 0.33, 0.14), 0.95)
		root.add_child(grond)
	else:
		site.berths = []      # zonder boten: scheelt veel tijd
	bouw.build(site, lake, maker)
	if boten:      # de vloot, die in het spel door VlootHaven gebouwd wordt
		var bouwers := {BootType.VLET: maker, BootType.SCHOUW: BootType.bouwer(BootType.SCHOUW, Vector3(0.45, 0.75, -0.55).normalized())}
		for b: Dictionary in site.berths:
			if b.has("boot"):
				var opts := {"crew": false, "opgedoekt": true}
				opts.merge(Vloot.opties(b["boot"]))
				var g2: Node3D = bouwers[Vloot.soort(b["boot"])].build_lelievlet(opts)["group"]
				var w := site.to_world(b["a"], b["d"])
				g2.position = Vector3(w.x, BootType.van(Vloot.soort(b["boot"]))["hart"], w.y)
				g2.rotation.y = site.yaw_of(b["dir"])
				root.add_child(g2)
	zon.look_at_from_position(Vector3.ZERO, bouw.terrein.global_basis * Vector3(-0.45, -0.75, 0.55))
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var plekken: Dictionary = PLEKKEN_HAVEN if boten else PLEKKEN
	for k: String in plekken:
		if alleen != "" and not k in alleen.split(","):
			continue
		var p: Array = plekken[k]
		cam.fov = p[2]
		cam.look_at_from_position(bouw.terrein.to_global(p[0]), bouw.terrein.to_global(p[1]))
		for i in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [uit, k, _optie("naam", "beeld")])
		print("klaar: ", k)
	quit()
