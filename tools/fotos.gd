extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	create_timer(6.0).timeout.connect(func(): quit(2))
	change_scene_to_file("res://scenes/menus/main_menu.tscn")
	for i in 10: await process_frame
	var m=current_scene
	m.set_process(false)
	var v=m._vaart
	var bw=v.water.boat_waves
	m._frame.modulate.a=1
	for age in [0.9,8.0]:
		for n in roundi((age-v.env.sim_time)*60):
			v.advance(1.0/60)
		var pos=v.phys.pos
		var bow=v.phys.get_forward_xz()
		var port=Vector3.UP.cross(bow)
		print("METING ",v.phys.telemetry.get("R_golf_N")," ",v.env.sim_time," ",pos," ",bow," ",v.phys.get_world_velocity()," ",bw.domain()," ",bw.on," ",bw._slot_press[0])
		for k in ["Menu","Boven","Boeg","Hek","Lij"]:
			if k=="Hek":
				v.camera.look_at_from_position(pos-bow*14+Vector3.UP*6,pos-bow*3,Vector3.UP)
			if k=="Lij":
				v.camera.look_at_from_position(pos-bow*6+port*9+Vector3.UP*4,pos-bow*1.6,Vector3.UP)
			if k=="Boven":
				v.camera.look_at_from_position(pos-bow*6+port*3+Vector3.UP*15,pos-bow*4,port)
			if k=="Boeg":
				v.camera.look_at_from_position(pos+bow*4.8+port*5+Vector3.UP*1.6,pos+bow*1.2,Vector3.UP)
			v.water.update_water(v.camera.position,pos,Vector2(bow.x,bow.z),v.phys.u,0,0,0,v.camera)
			for on in [true]:
				v.water.mat_inner.set_shader_parameter("u_bw_on",on)
				for i in 3:
					v.schedule_water(true)
					m._view.render_target_update_mode=SubViewport.UPDATE_ONCE
					await process_frame
					await RenderingServer.frame_post_draw
				var nm="res://beelden/%d%s%s"%[roundi(age),k,"Aan" if on else "Uit"]
				m._view.get_texture().get_image().save_png(nm+".png")
				if k=="Menu" and on:
					var img=bw.texture().get_image()
					img.convert(Image.FORMAT_RF)
					var f=FileAccess.open(nm+".bin",FileAccess.WRITE)
					f.store_buffer(img.get_data())
					f.close()
		v.water.mat_inner.set_shader_parameter("u_bw_on",true)
	quit()
