extends Node
## Meet beelden per seconde met de nieuwe en de oude omgeving: godot --path . res://tools/meting/start.tscn -- --stop
## Zet in project.godot eerst een andere config/name, anders verandert dit de beeldinstellingen van je eigen spel.
const PLEKKEN := [["open water", Vector3(-100, 2.4, 60), Vector3(-560, 6, 420)], ["molens", Vector3(330, 2.4, 330), Vector3(440, 5, 400)], ["haven", Vector3(-480, 2.4, -40), Vector3(-580, 2, -60)]]
const WARM := 2.5
const DUUR := 4.0
var regels: Array[String] = []
var tekst := Label.new()
var vlak := ColorRect.new()
var knop := Button.new()
var _xf := Transform3D()
var _stuur := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100000
	var laag := CanvasLayer.new()
	laag.layer = 127
	add_child(laag)
	vlak.color = Color(0.03, 0.08, 0.12, 0.92)
	laag.add_child(vlak)
	vlak.set_anchors_preset(Control.PRESET_FULL_RECT)
	tekst.position = Vector2(30, 24)
	tekst.add_theme_font_size_override("font_size", 17)
	laag.add_child(tekst)
	knop.text = "Sluiten"
	knop.visible = false
	knop.position = Vector2(1090, 24)
	knop.custom_minimum_size = Vector2(150, 50)
	knop.pressed.connect(func() -> void: get_tree().quit())
	laag.add_child(knop)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_meet.call_deferred()


func _process(_d: float) -> void:
	var m := get_tree().current_scene
	if _stuur and m != null and m.get("camera") != null:
		m.camera.global_transform = _xf
		# het spel heeft water en spiegeling al voor zijn eigen camera gezet (op de steiger): opnieuw, voor deze plek
		m.water_sys.update_water(_xf.origin, m.phys.pos, Vector2(1, 0), 0.0, 0.0, 0.0, 0.0, m.camera)


func _balk(s: String) -> void:
	vlak.visible = false
	tekst.add_theme_constant_override("outline_size", 6)
	tekst.add_theme_color_override("font_outline_color", Color.BLACK)
	tekst.text = "Meten: %s\nNiets aanraken, dit duurt een paar minuten." % s


func _meet() -> void:
	await get_tree().create_timer(1.0).timeout
	regels.append(Hardware.tekst())
	var rid := get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for s: String in ["auto_schaal"]:
		Grafisch.zet_los(s, false)
	var klaar := false
	Engine.max_fps = 60
	var niveaus := [1, 2, 3, 4]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--niveau="):      # één niveau tegelijk: 0 (Zeer laag) t/m 4 (Ultra)
			niveaus = [int(a.trim_prefix("--niveau="))]
	for niv: int in niveaus:
		if klaar:
			regels.append("%s overgeslagen: het vorige niveau was al te zwaar" % Grafisch.NAMEN[niv])
			continue
		for oud: bool in [false, true]:
			var naam := "%s, %s omgeving" % [Grafisch.NAMEN[niv], "oude" if oud else "nieuwe"]
			_balk(naam)
			OmgevingData.oud = oud
			OmgevingData.fijn = PackedFloat32Array()
			OmgevingData.grof = PackedFloat32Array()
			Grafisch.zet(niv)
			Grafisch.zet_los("auto_schaal", false)
			var t0 := Time.get_ticks_msec()
			_stuur = false
			get_tree().change_scene_to_file("res://scenes/main.tscn")
			await get_tree().process_frame
			await get_tree().process_frame
			while get_tree().current_scene == null or get_tree().current_scene.process_mode == Node.PROCESS_MODE_DISABLED or get_tree().current_scene.get("walker") == null:
				await get_tree().process_frame
			regels.append("")
			regels.append("%s   (laden %.1f s)" % [naam, (Time.get_ticks_msec() - t0) / 1000.0])
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = 60      # niet op volle kracht: de tijd per beeld zegt genoeg, en de computer blijft koel
			var slechtst := INF
			for c in get_tree().current_scene.find_children("*", "CanvasLayer", true, false):
				c.visible = false
			for p: Array in PLEKKEN:
				_xf = Transform3D(Basis.IDENTITY, p[1]).looking_at(p[2], Vector3.UP)
				_stuur = true
				_balk(naam + ", " + p[0])
				await get_tree().create_timer(WARM).timeout
				var tijden: Array[float] = []
				var gpu: Array[float] = []
				var t := Time.get_ticks_usec()
				var begin := t
				while t - begin < DUUR * 1.0e6 or tijden.size() < 5:
					await get_tree().process_frame
					var nu := Time.get_ticks_usec()
					tijden.append((nu - t) / 1000.0)
					gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
					t = nu
				var fps := tijden.size() * 1.0e6 / (t - begin)
				var cpu := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
				slechtst = minf(slechtst, fps)
				tijden.sort()
				gpu.sort()
				regels.append("  %-11s %4d fps   gewoon %.1f ms, traagste 5%% %.1f ms   videokaart %.1f ms, processor %.1f ms   %.1f milj. driehoeken" % [p[0], roundi(fps), tijden[tijden.size() / 2],
					tijden[int(tijden.size() * 0.95)], gpu[gpu.size() / 2], cpu, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6])
			regels.append("  geheugen %d MB, videogeheugen %d MB, onderdelen %d" % [OS.get_static_memory_usage() / 1048576, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT)])
			_bewaar()      # ook als de meting halverwege stopt
			if not oud and slechtst < 20.0:
				klaar = true
	_stuur = false
	get_tree().current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().root.disable_3d = true
	for c in get_tree().current_scene.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var uit := "\n".join(regels)
	DisplayServer.clipboard_set(uit)
	print(uit)
	_bewaar()
	vlak.visible = true
	tekst.add_theme_font_size_override("font_size", 14)
	tekst.text = "KLAAR. De uitslag staat al op je klembord: plak hem in de chat met Ctrl+V.\n\n" + uit
	knop.visible = true
	if "--stop" in OS.get_cmdline_user_args():
		get_tree().quit()


func _bewaar() -> void:
	var f := FileAccess.open(OS.get_executable_path().get_base_dir().path_join("meting.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(regels))
		f.close()
