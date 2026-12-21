extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	create_timer(12.0).timeout.connect(func(): quit(2))
	change_scene_to_file("res://scenes/menus/main_menu.tscn")
	for i in 12:
		await process_frame
	var main=current_scene
	for k in range(0,156):
		await process_frame
		await RenderingServer.frame_post_draw
		if k in [10,65,146]:
			print("MENU ",main._home.size, " ",main._film.size, " time ",main._film.stream_position," playing ",main._film.is_playing())
			root.get_texture().get_image().save_jpg("res://beelden/Start%d.jpg"%k,0.96)
	main._voor_vrij()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://beelden/Vertrek.jpg",0.95)
	quit()
