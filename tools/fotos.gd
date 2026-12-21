extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	create_timer(8.0).timeout.connect(func(): quit(2))
	change_scene_to_file("res://scenes/menus/main_menu.tscn")
	for i in 9:
		await process_frame
	var m=current_scene
	m.set_process(false)
	var v=m._vaart
	for i in 50:
		v.advance(1.0/60)
	m._frame.modulate.a=1
	var e=m._view.world_3d.environment
	for k in ["Helder","Minder","Voor"]:
		if k=="Minder":
			e.fog_density=0.000055
		if k=="Voor":
			e.fog_density=0.00094
			e.fog_light_energy=1.0
			e.fog_sun_scatter=0.30
		for j in 4:
			v.schedule_water(true)
			m._view.render_target_update_mode=SubViewport.UPDATE_ONCE
			await process_frame
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://beelden/"+k+".jpg",0.98)
	quit()
