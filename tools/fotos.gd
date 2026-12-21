extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	create_timer(6.0).timeout.connect(func(): quit(2))
	root.msaa_3d=Viewport.MSAA_4X
	var world=Node3D.new()
	root.add_child(world)
	var cam=Camera3D.new()
	world.add_child(cam)
	var env=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.sky_material=ProceduralSkyMaterial.new()
	cam.environment=env
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-36,-30,0)
	sun.light_energy=1.5
	world.add_child(sun)
	var builder=BoatBuilder.new(null,Vector3.UP)
	var data=builder._build_wind_vane()
	world.add_child(data.root)
	var v=data.vane
	cam.near=0.02
	cam.fov=27
	for k in 3:
		var point=v.global_position-Vector3.UP*0.065
		var eye=point+Vector3([0.0,0.44,-0.6][k],-0.18,[0.95,0.98,1.3][k])
		cam.look_at_from_position(eye,point,Vector3.UP)
		for j in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://beelden/Van%d.jpg"%k,0.98)
	quit()
