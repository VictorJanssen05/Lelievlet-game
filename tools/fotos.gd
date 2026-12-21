extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var gs=root.get_node("GameState")
	gs.mode=1
	gs.scouts=3
	gs.wind_van=deg_to_rad(294.0)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 3:
		await process_frame
	var main=current_scene
	main.set_process(false)
	main.set_physics_process(false)
	for c in root.find_children("*","CanvasLayer",true,false):
		c.visible=false
	var cam=main.camera
	var phys=main.phys
	var course=deg_to_rad(-12.0)
	phys.reset_state(235,0,course)
	phys.u=2.5
	main.input_state.sheet=0.16
	main.input_state.jib_sheet=0.21
	main.cam_mode=1
	for i in 68:
		phys.yaw=PI/2-course
		phys.r=0
		main._process(1.0/24)
	var grp=main.player_boat["group"]
	var p=grp.global_transform
	var h=main.player_boat["parts"]["crew"][0]["node"].global_transform
	for i in 6:
		var period=i if i<4 else 0
		Grafisch.zet_los("tijdstip",period)
		main.daylight.update(0.1,main.env,main.water_sys)
		var d=main.daylight.direction
		main.sun.look_at_from_position(phys.pos+d*40.0,phys.pos,Vector3.UP)
		main.boat_builder.set_sun_direction(d)
		main.boat_builder.pose_boat_fsi(main.player_boat.parts,phys,main.sim_t,false,false)
		var b=deg_to_rad(54.0)
		var pos=Vector3(phys.pos.x,0,phys.pos.z)
		var eye=pos + Vector3(sin(b)*11.25,1.14,-cos(b)*11.25)
		var aim=pos+Vector3(0,2.77,0)
		cam.fov=42
		if i==4:
			eye=h*Vector3(1.3,1.1,0.22)
			aim=h*Vector3(0,1.09,0)
		if i==5:
			eye=p*Vector3(-3.3,1.9,1.4)
			aim=p*Vector3(0.1,0.84,0)
			cam.fov=53
		for j in 3:
			cam.look_at_from_position(eye,aim,Vector3.UP)
			main.water_sys.update_water(eye,phys.pos,phys.get_forward_xz(),phys.u,0,0,0,cam)
			await process_frame
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		img.save_jpg("res://beelden/"+["Overdag","Golden-hour","Schemering","Donker","Schipper","Grootzeil"][i]+".jpg",0.95)
		print("FOTO ",i," ",main.daylight.period)
	quit()
