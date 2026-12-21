extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	create_timer(50.0).timeout.connect(func(): quit(2))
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
	var shot=int(OS.get_environment("SHOT"))
	phys.reset_state(235+shot*16,-shot*4,course)
	phys.u=2.5
	main.input_state.sheet=0.16
	main.input_state.jib_sheet=0.21
	main.cam_mode=1
	main.env.wind_base_from=gs.wind_van
	main.env.wind_from=gs.wind_van
	cam.fov=42
	for i in range(-65,204):
		var t=float(i)/24.0
		phys.yaw=PI/2-course+0.009*sin(t*TAU/6)
		phys.r=0
		main._process(1.0/24)
		if i<0:continue
		var u=t/8.5
		var b=deg_to_rad([49.0+15*u,76.0-20*u,34.0+10*u,68.0-19*u][shot])
		var dist=[13.1-2*u,7.7+1.4*u,13.2-1.6*u,10.8+2.3*u][shot]
		var h=[1.0+0.9*u,1.3-0.65*u,0.65+0.35*u,3.8-2.8*u][shot]
		var target=[2.76,1.26+0.4*u,2.7,2.76][shot]
		var pos=Vector3(phys.pos.x,0,phys.pos.z)
		var eye=pos + Vector3(sin(b)*dist,h+0.07*sin(t*TAU/3.3),-cos(b)*dist)
		cam.look_at_from_position(eye,pos+Vector3(0,target,0),Vector3.UP)
		main.water_sys.update_water(eye,phys.pos,Vector2(phys.get_forward_xz().x,phys.get_forward_xz().z),phys.u,0,0,0,cam)
		await process_frame
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		img.save_jpg("res://beelden/%03d.jpg"%i,0.97)
		if i%12==0:print("frame ",i," speed ",phys.u," heel ",phys.heel," wind ",main.env.wind_from)
	quit()
