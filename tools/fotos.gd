extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var gs=root.get_node("GameState")
	gs.mode=1
	gs.scouts=3
	gs.wind_level=2
	gs.wind_van=deg_to_rad(294.0)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 4:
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
	main.env.wind_base_from=gs.wind_van
	main.env.wind_from=gs.wind_van
	for i in 48:
		phys.yaw=PI/2-course
		phys.r=0
		main._process(1.0/24)
	var v=main.player_boat.parts.vane.vane
	cam.near=0.02
	cam.fov=27
	for k in 3:
		if k==1:
			Grafisch.zet_los("tijdstip",0)
			main._process(1.0/24)
		var b=v.global_basis
		var point=v.global_position+b.x*0.065-Vector3.UP*0.05
		var eye=point + b.z*0.91-b.x*0.30-Vector3.UP*0.16
		if k==2:
			eye=point-b.z*1.35-b.x*0.48-Vector3.UP*0.43
		cam.look_at_from_position(eye,point,Vector3.UP)
		for j in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://beelden/Van%d.jpg"%k,0.98)
	quit()
