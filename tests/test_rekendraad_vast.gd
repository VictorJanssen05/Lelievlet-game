extends SceneTree
## Het rekenwerk op een andere kern mag nooit op de hoofddraad wachten: die wacht zelf op het rekenwerk, en dan staat het
## spel voorgoed stil (Rekendraad). Hier doet de hoofddraad niets tot het werk af is. Ook: de Waakhond schrijft op waar
## het beeld stilstond. Run: godot --headless --path . --script res://tests/test_rekendraad_vast.gd
const GRENS := 20000      # ms
var _fout := 0


func _ok(goed: bool, t: String) -> void:
	print("  [PASS] " if goed else "  [FAIL] ", t)
	_fout += 0 if goed else 1


func _initialize() -> void:
	_run.call_deferred()


func _los(naam: String, werk: Callable) -> void:
	var id := WorkerThreadPool.add_task(werk, true)
	var t0 := Time.get_ticks_msec()
	while not WorkerThreadPool.is_task_completed(id) and Time.get_ticks_msec() - t0 < GRENS:
		OS.delay_msec(1)
	_ok(WorkerThreadPool.is_task_completed(id), "%s wacht niet op de hoofddraad (%d ms)" % [naam, Time.get_ticks_msec() - t0])
	while not WorkerThreadPool.is_task_completed(id):      # fout: geef hem alsnog antwoord, anders stopt de test nooit
		RenderingServer.force_sync()
		OS.delay_msec(1)
	WorkerThreadPool.wait_for_task_completion(id)


func _run() -> void:
	var lake := LakeData.new()
	lake.load_from_file()
	var env := EnvState.new()
	env.shelter_cb = Callable(lake, "shelter_at")
	env.golf_map_cb = Callable(lake, "update_golfgroei")
	env.golf_at_cb = Callable(lake, "golf_at")
	NetWereld.zet_wind(env, lake, 2, 1.0)
	_los("samen zeilen: de wind verandert", func() -> void: NetWereld.zet_wind(env, lake, 3, 2.5))
	await process_frame
	var na := lake.amp_tex.get_image()
	if DisplayServer.get_name() != "headless":      # zonder beeld onthoudt Godot alleen het eerste plaatje
		var c := na.get_pixel(LakeData.AMP_N / 2, LakeData.AMP_N / 2)
		var k := LakeData.AMP_N / 2 * LakeData.AMP_N + LakeData.AMP_N / 2
		_ok(c.is_equal_approx(Color(lake.amp_grid[k * 2], lake.amp_grid[k * 2 + 1], lake.hs_grid[k], lake.tp_grid[k])), "het plaatje voor het water klopt met de rekenwaarden")

	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var p := BoatPhysics.new()
	p.load_config()
	p.init_geometry(model)
	p.reset_state(60.0, 60.0, 1.0)
	var inv := {"rudder": 0.2, "sheet": 0.4, "jib_sheet": 0.4, "board": 1.0}
	_los("varen met de vlet", func() -> void:
		for i in 30:
			p.step(inv, env, lake, 1.0 / 60.0))

	await _waakhond()
	print("DONE: %d fout" % _fout)
	quit(1 if _fout > 0 else 0)


func _waakhond() -> void:
	Waakhond.max_stil = 500
	Waakhond.bestand = "user://test_vastlopers.txt"
	DirAccess.remove_absolute(Waakhond.bestand)
	var w := Waakhond.new(func() -> String: return "proefplek")
	root.add_child(w)
	for i in 5:
		await process_frame
	_ok(w.gemeld == 0, "loopt het beeld door, dan schrijft de waakhond niets op")
	Waakhond.deel = "proef"
	OS.delay_msec(1500)
	await process_frame
	await process_frame
	OS.delay_msec(400)
	var s := FileAccess.get_file_as_string(Waakhond.bestand)
	print("    ", s.strip_edges())
	_ok(w.gemeld == 1 and s.contains("proefplek") and s.contains("proef") and s.contains("toch weer verder"), "staat het beeld stil, dan staat in het bestand waar en hoe lang")
	w.queue_free()
	await process_frame
	await process_frame
	DirAccess.remove_absolute(Waakhond.bestand)
