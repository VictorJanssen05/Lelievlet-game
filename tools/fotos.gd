extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var gs=root.get_node("GameState")
	gs.mode=1
	gs.scouts=3
	change_scene_to_file("res://scenes/main.tscn")
	for i in 4:
		await process_frame
	var main=current_scene
	main.set_process(false)
	main.set_physics_process(false)
	for c in root.find_children("*","CanvasLayer",true,false):
		c.visible=false
	var cam=main.camera
	var start=cam.global_transform
	for i in 55:
		main._process(0.033)
	var grp=main.player_boat["group"]
	var p=grp.global_transform
	var poses={
		"haven":[p*Vector3(-6,4.2,6),p*Vector3(0,1.35,0),55],
		"steiger":[start.origin,start.origin-start.basis.z,58]}
	main.phys.reset_state(250,0,deg_to_rad(126))
	if main.phys4!=null:
		main.phys4.reset_state(250,0,deg_to_rad(126))
	for i in 130:
		main._process(0.033)
	p=grp.global_transform
	var helm=main.player_boat["parts"]["crew"][0]["node"]
	var side=sign(helm.position.z)
	poses["vlet"]=[p*Vector3(5,2.1,10),p*Vector3(0,2.7,0),42]
	poses["zeilen"]=[p*Vector3(-4.3,1.8,-9.6),p*Vector3(0,2.8,0),44]
	poses["kuip"]=[p*Vector3(0.7,1.55,-side*1.1),p*(helm.position+Vector3(0,1.07,0)),36]
	poses["dek"]=[p*Vector3(-3.3,1.9,1.4),p*Vector3(0.1,0.84,0),53]
	poses["licht"]=[p.origin+Vector3(0,1.2,0),p.origin+Vector3(main.sun_dir.x*10,3.8,main.sun_dir.z*10),52]
	for k in poses:
		var pose=poses[k]
		for i in 4:
			cam.fov=pose[2]
			cam.look_at_from_position(pose[0],pose[1],Vector3.UP)
			main.water_sys.update_water(cam.global_position,grp.global_position,Vector2(1,0),0.0,0.0,0.0,0.0,cam)
			await process_frame
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		img.save_jpg("res://beelden/"+k+".jpg",0.94)
		print("FOTO ",k," ",img.get_size())
	quit()
