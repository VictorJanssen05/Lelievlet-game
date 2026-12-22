extends SceneTree
## Meet hoe vlot het spel echt draait: laadtijd, beeldtijden (gemiddeld, 99%, traagste) en tijd van processor en videokaart.
## Nodig: een computer met videokaart. Voorbeelden:
##   godot --path . --resolution 1920x1080 --script res://tools/meet_prestaties.gd -- --kwaliteit=hoog
##   ... -- --kwaliteit=hoog --wat=menu        (alleen het hoofdmenu)
## Schrijft één regel per meting: MEET {json}

const SECONDEN := 6.0


func _optie(naam: String, anders: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % naam):
			return a.get_slice("=", 1)
	return anders


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	if _optie("wat", "alles") != "varen":
		await _menu()
	if _optie("wat", "alles") != "menu":
		await _varen()
	quit()


## Wacht tot klaar.call() waar is en houd bij hoe lang elk beeld stilstond.
func _laad(klaar: Callable) -> Dictionary:
	var begin := Time.get_ticks_usec()
	var vorig := begin
	var traagst := 0
	while not klaar.call():
		await process_frame
		var nu := Time.get_ticks_usec()
		traagst = maxi(traagst, nu - vorig)
		vorig = nu
	return {"laden_s": snappedf((Time.get_ticks_usec() - begin) / 1e6, 0.01), "langste_stilstand_s": snappedf(traagst / 1e6, 0.01)}


func _meet(naam: String, vp: Viewport, extra: Dictionary) -> void:
	var rid := vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var tijden: Array[float] = []
	var gpu := 0.0
	var cpu := 0.0
	var spel := 0.0
	# de eerste seconde na het laden apart: daar zitten de haperingen
	var eerste: Array[float] = []
	var vorig := Time.get_ticks_usec()
	var t := 0.0
	while t < SECONDEN + 1.0:
		await process_frame
		var nu := Time.get_ticks_usec()
		var ms := (nu - vorig) / 1000.0
		vorig = nu
		t += ms / 1000.0
		if t < 1.0:
			eerste.append(ms)
			continue
		tijden.append(ms)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		spel += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	tijden.sort()
	eerste.sort()
	var som := 0.0
	for x in tijden:
		som += x
	var n := tijden.size()
	var uit := {"meting": naam, "niveau": Grafisch.naam(), "videokaart": RenderingServer.get_video_adapter_name(),
		"beeld": "%dx%d" % [vp.get_visible_rect().size.x, vp.get_visible_rect().size.y],
		"fps": roundi(1000.0 * n / som), "gem_ms": snappedf(som / n, 0.01), "p99_ms": snappedf(tijden[int(n * 0.99)], 0.01), "traagst_ms": snappedf(tijden[-1], 0.01),
		"eerste_seconde_traagst_ms": snappedf(eerste[-1] if not eerste.is_empty() else 0.0, 0.1),
		"gpu_ms": snappedf(gpu / n, 0.01), "tekenen_cpu_ms": snappedf(cpu / n, 0.01), "spel_cpu_ms": snappedf(spel / n, 0.01),
		"driehoeken": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), "tekenopdrachten": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"videogeheugen_mb": roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), "geheugen_mb": roundi(OS.get_static_memory_usage() / 1048576.0)}
	uit.merge(extra)
	print("MEET ", JSON.stringify(uit))


func _menu() -> void:
	change_scene_to_file("res://scenes/menus/main_menu.tscn")
	var laden := await _laad(func() -> bool: return current_scene != null and current_scene.get("_home") != null and current_scene.is_processing())
	await _meet("hoofdmenu", current_scene.get("_view"), laden)


func _varen() -> void:
	var gs: Node = root.get_node("GameState")
	gs.start(gs.Mode.VRIJ_VAREN)
	await process_frame
	var laden := await _laad(func() -> bool: return current_scene != null and current_scene.get("walker") != null and current_scene.is_processing())
	await _meet("haven te voet", root, laden)
	var m: Node = current_scene
	m.walker.enabled = false      # aan boord, midden op de plas
	m._reset_boat()
	for i in 60:
		await process_frame
	await _meet("varen", root, {})
