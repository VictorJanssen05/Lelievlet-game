extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	create_timer(8.0).timeout.connect(func(): quit(2))
	change_scene_to_file("res://scenes/menus/main_menu.tscn")
	for i in 36:
		await process_frame
		if i in [12,24,34]:
			await RenderingServer.frame_post_draw
			var v=current_scene._vaart
			print("MENU ",v.phys.pos," ",v.env.sim_time," ",v.light.period," ",v.phys.u," ",v.camera.global_basis.x.dot(v.phys.get_forward_xz()))
			root.get_texture().get_image().save_jpg("res://beelden/Live%d.jpg"%i,0.98)
	quit()
