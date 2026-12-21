extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var gs=root.get_node("GameState")
	gs.mode=1
	gs.scouts=3
	change_scene_to_file("res://scenes/main.tscn")
	for i in 3:
		await process_frame
	var main=current_scene
	main.set_process(false)
	main.set_physics_process(false)
	for c in root.find_children("*","CanvasLayer",true,false):
		c.visible=false
	var cam=main.camera
	for i in 26:
		main._process(0.033)
	var grp=main.player_boat["group"]
	var p=grp.global_transform
	var site=main.world_builder.site.site_xform()
	var helm=main.player_boat["parts"]["crew"][0]["node"]
	var h=helm.global_transform
	var poses={
		"maasgroep":[site*Vector3(40,8,-2),site*Vector3(7,2.1,10),37],
		"steigers":[site*Vector3(24,2.4,12),site*Vector3(-1,1.9,10),58],
		"kade":[site*Vector3(14,2,-1),site*Vector3(-4,2.2,9),44],
		"stuurman":[h*Vector3(1.1,1.17,0.22),h*Vector3(0,1.18,0),42],
		"bemanning":[h*Vector3(1.34,1.12,-0.41),h*Vector3(0,1.09,0),41]}
	for k in poses:
		var pose=poses[k]
		for i in 3:
			cam.fov=pose[2]
			cam.look_at_from_position(pose[0],pose[1],Vector3.UP)
			main.water_sys.update_water(cam.global_position,grp.global_position,Vector2(1,0),0.0,0.0,0.0,0.0,cam)
			await process_frame
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		img.save_jpg("res://beelden/"+k+".jpg",0.94)
		print("FOTO ",k," ",img.get_size())
	quit()
