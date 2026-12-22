extends SceneTree
func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_run.call_deferred()
func _t(naam: String, n: int, f: Callable) -> void:
	var a := Time.get_ticks_usec()
	for i in n: f.call()
	print("P %-28s %8.3f ms" % [naam, (Time.get_ticks_usec() - a) / 1000.0 / n])
func _run() -> void:
	var gs: Node = root.get_node("GameState"); gs.start(gs.Mode.VRIJ_VAREN)
	await process_frame
	while current_scene == null or current_scene.get("walker") == null: await process_frame
	var m: Node = current_scene
	for i in 5: await process_frame
	m.set_process(false)
	m.walker.enabled = false; m._reset_boat()
	var inp: Dictionary = m.input_state
	for i in 120:
		m.last_out = m.phys.step(inp, m.env, m.lake, 1.0/60.0); m.env.sim_time += 1.0/60.0
	_t("phys.step", 60, func(): m.phys.step(inp, m.env, m.lake, 1.0/60.0); m.env.sim_time += 1.0/60.0)
	_t("hydro", 60, func(): m.phys.hydro.integrate_hydrostatics(m.phys.pos, m.phys.get_boat_basis(), Vector3(2,0,0), Vector3.ZERO, m.env, 0.0))
	_t("water_height x100", 20, func(): 
		for k in 100: m.env.water_height(k, k*2.0, m.env.sim_time))
	_t("pose_fsi heat+stream", 40, func(): m.boat_builder.pose_boat_fsi(m.player_boat["parts"], m.phys, m.sim_t, true, true))
	_t("pose_fsi kaal", 40, func(): m.boat_builder.pose_boat_fsi(m.player_boat["parts"], m.phys, m.sim_t, false, false))
	_t("update_world", 30, func(): m.sim_t += 0.016; m.world_builder.update_world(m.sim_t, 0.016))
	_t("ai_fleet", 30, func(): m.world_builder.ai_fleet())
	_t("water_sys.update_water", 30, func(): m.water_sys.update_water(m.camera.position, m.phys.pos, Vector2(1,0), 2.0, 0.0, 0.0, 0.016, m.camera, null))
	_t("boat_waves", 30, func(): m.sim_t += 0.016; m._update_boat_waves(0.016, m.phys.pos, true, null))
	_t("daylight", 30, func(): m.daylight.update(0.016, m.env, m.water_sys))
	_t("effects", 30, func(): m.effects.update_effects(m.env, m.camera.position, m.phys.pos, Vector2(1,0), 2.0, 0.0, 1.0, 0.016))
	_t("hud", 30, func(): m.hud.update_hud(m.env, m.phys, m.last_out, inp))
	_t("compass", 30, func(): m.hud.compass.refresh("normal", 2.0))
	_t("minimap gust", 10, func(): m.hud.minimap.update_gust_map())
	for k in ["walker", "haven", "tender", "wachtschip", "thor", "helling"]:
		var o = m.get(k)
		if o == null: continue
		if o.has_method("physics"): _t(k + ".physics", 30, func(): o.physics(1.0/60.0))
		if o.has_method("update_visual"): _t(k + ".visual", 30, func(): o.update_visual(0.016))
	_t("walker.update", 30, func(): m.walker.update(0.016))
	if m.haven: _t("haven.update", 30, func(): m.haven.update(0.016, 0.0))
	_t("hele _process", 60, func(): m._process(1.0/60.0))
	await _beeld("alles uit", m)
	m.set_process(true)
	await _beeld("met _process", m)
	m.water_sys.boat_waves.on = false
	await _beeld("zonder bootgolven", m)
	m.water_sys.boat_waves.on = true
	m.set_process(false)
	for vp in m.find_children("*", "SubViewport", true, false):
		(vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	await _beeld("uit, zonder subviewports", m)
	quit()
func _beeld(naam: String, _m: Node) -> void:
	for i in 20: await process_frame
	var a := Time.get_ticks_usec()
	for i in 60: await process_frame
	print("P beeld %-22s %8.2f ms" % [naam, (Time.get_ticks_usec() - a) / 60000.0])
