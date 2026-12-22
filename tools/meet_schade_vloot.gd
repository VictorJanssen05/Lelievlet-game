extends SceneTree
## Wat kost een haven vol gebutste vletten? Bouwt 20 vletten, eerst gaaf en dan elk met eigen schade, en telt de rekentijd,
## de tekenopdrachten en de driehoeken.
## Run: godot --path . --resolution 800x450 --script res://tools/meet_schade_vloot.gd     (-- --n=10 voor tien)

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var n := 20
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.get_slice("=", 1))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var b := BoatBuilder.new(model, Vector3(0.4, 0.5, 0.6).normalized())
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.look_at_from_position(Vector3(-9, 6, 14), Vector3(8, 0, -6))
	var zon := DirectionalLight3D.new()
	zon.rotation = Vector3(-0.8, 0.6, 0.0)
	root.add_child(zon)
	var boten: Array[Node3D] = []
	for i in n:
		var g: Node3D = b.build_lelievlet({"logo": true, "crew": false, "opgedoekt": true, "low_detail": true})["group"]
		g.position = Vector3((i % 5) * 4.5, 0.0, -(i / 5) * 7.0)
		root.add_child(g)
		boten.append(g)
	var gaaf := await _meet()
	var staten := []
	for i in n:
		var st := {"plekken": [], "deuken": []}
		for k in 14 + i:
			var e := 60.0 + 190.0 * ((k * 7 + i) % 11)
			SchadeSysteem.verwerk(st, {"soort": "klap", "mat": "staal", "e": e, "imp": 900.0, "v": 1.5, "vt": 0.4, "x": -2.2 + fmod(k * 0.73 + i * 0.31, 4.4), "z": 0.9 if (k + i) % 2 == 0 else -0.9, "nx": 0.0, "nz": 1.0}, k)
		staten.append(st)
	var t0 := Time.get_ticks_usec()
	for i in n:
		SchadeVel.zet(boten[i], staten[i])
	var zet := (Time.get_ticks_usec() - t0) / 1000.0
	var traagst := 0.0
	var stil := 0
	var totaal := Time.get_ticks_usec()
	while stil < 12:
		var t := Time.get_ticks_usec()
		var bezig := false
		for g in boten:
			var v: SchadeVel = g.get_node("vhull_vel")
			v._process(0.0)
			bezig = bezig or v._taak >= 0
		traagst = maxf(traagst, (Time.get_ticks_usec() - t) / 1000.0)
		stil = 0 if bezig else stil + 1
		await process_frame
	totaal = (Time.get_ticks_usec() - totaal) / 1000
	var stuk := await _meet()
	print("MEET ", JSON.stringify({"vletten": n, "plekken": staten.map(func(s: Dictionary) -> int: return s["plekken"].size()).reduce(func(a: int, c: int) -> int: return a + c),
		"deuken": staten.map(func(s: Dictionary) -> int: return s["deuken"].size()).reduce(func(a: int, c: int) -> int: return a + c),
		"zet_ms": zet, "opbouwen_achtergrond_ms": totaal, "traagste_hap_hoofdlijn_ms": snappedf(traagst, 0.01), "gaaf": gaaf, "beschadigd": stuk}))
	quit()


func _meet() -> Dictionary:
	for i in 5:
		await process_frame
	var t := Time.get_ticks_usec()
	for i in 12:
		await process_frame
	return {"beeld_ms": snappedf((Time.get_ticks_usec() - t) / 12000.0, 0.1), "tekenopdrachten": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"driehoeken": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), "textuur_MB": snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, 0.1)}
