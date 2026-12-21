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
	main.env.wind_base_from=gs.wind_van
	main.env.wind_from=gs.wind_van
	cam.fov=42
	for i in range(-65,168):
		var t=float(i)/24.0
		phys.yaw=PI/2-course+0.009*sin(t*TAU/6)
		phys.r=0
		main._process(1.0/24)
		if i<0:continue
		var b=deg_to_rad(54.0+4.0*sin(t*TAU/6.0))
		var pos=Vector3(phys.pos.x,0,phys.pos.z)
		var eye=pos + Vector3(sin(b)*11.25,1.14+0.095*sin(t*TAU/3.0),-cos(b)*11.25)
		cam.look_at_from_position(eye,pos+Vector3(0,2.77,0),Vector3.UP)
		main.water_sys.update_water(eye,phys.pos,phys.get_forward_xz(),phys.u,0,0,0,cam)
		await process_frame
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		img.save_jpg("res://beelden/%03d.jpg"%i,0.97)
		if i%12==0:print("frame ",i," speed ",phys.u," heel ",phys.heel," wind ",main.env.wind_from)
	quit()
