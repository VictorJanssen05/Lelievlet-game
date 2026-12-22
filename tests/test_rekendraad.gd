extends SceneTree
## Rekendraad: de fysica op een andere processorkern geeft exact dezelfde vaart als op de hoofddraad, in elk
## beeldtempo, en de AI-boten varen mee. Run: godot --headless --path . --script res://tests/test_rekendraad.gd
var _fout := 0


func _assert(ok: bool, t: String) -> void:
	print("  [PASS] " if ok else "  [FAIL] ", t)
	if not ok:
		_fout += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs: Node = root.get_node("GameState")
	gs.start(gs.Mode.VRIJ_VAREN)
	await process_frame
	while current_scene == null or current_scene.get("walker") == null or not current_scene.is_processing():
		await process_frame
	var m: Node = current_scene
	m.set_process(false)
	_assert(m.rekendraad != null, "het spel heeft een rekendraad")
	var t0 := Time.get_ticks_usec()
	AISkipper.loop_in(m.env, m.lake)
	_assert(AISkipper._ingelopen, "de AI-fysica is op de hoofddraad ingelopen: %d ms" % ((Time.get_ticks_usec() - t0) / 1000))
	var a := await _vaar(m, false, [1.0 / 60.0])
	var b := await _vaar(m, true, [1.0 / 60.0])
	_assert(a["stappen"] > 200 and absi(a["stappen"] - b["stappen"]) <= 1, "evenveel stappen: %d en %d" % [a["stappen"], b["stappen"]])
	_assert(a["spoor"].slice(0, 200) == b["spoor"].slice(0, 200), "200 stappen tot op de laatste bit gelijk op een andere kern")
	var c := await _vaar(m, true, [1.0 / 30.0, 1.0 / 144.0, 0.045])
	_assert(a["spoor"].slice(0, 200) == c["spoor"].slice(0, 200), "ook bij een haperend beeld dezelfde vaart")
	_assert(b["ai"] > 1.0, "AI-boten varen op de andere kernen: %.1f m" % b["ai"])
	var keren := [0]
	m.phys.impact.connect(func(_v: float, _k: String, _p: Vector2) -> void: keren[0] += 1 if OS.get_thread_caller_id() == OS.get_main_thread_id() else 100)
	var id := WorkerThreadPool.add_task(func() -> void: m.phys._register_impact(1.0, "wal", Vector2.ZERO))
	WorkerThreadPool.wait_for_task_completion(id)
	var eerst: int = keren[0]
	m.phys.meld_stoten()
	_assert(eerst == 0 and keren[0] == 1, "een stoot komt pas op de hoofddraad binnen")
	Rekendraad.gebruik = false
	print("DONE: %d failure(s)" % _fout)
	quit(1 if _fout > 0 else 0)


## Vier seconden varen vanaf dezelfde stand, met vaste bediening.
func _vaar(m: Node, draad: bool, tempo: Array) -> Dictionary:
	Rekendraad.gebruik = draad
	m.rekendraad.wacht()
	m.walker.enabled = false
	m.walker.on_foot = false
	m.walker.moor = null
	m.world_builder.ai_boats.map(func(x: Dictionary) -> void: x["rekent"] = false)
	var ai: Array = m.world_builder.ai_boats
	m.world_builder.ai_boats = []      # de AI-boten varen door tussen de proeven: hun vuile wind zou verschil geven
	m.env.sim_time = 100.0
	m.acc = 0.0
	m._stappen_af = 0
	m.phys = _verse_boot(m)
	m.last_out = m.phys.step(m.input_state, m.env, m.lake, 1.0 / 60.0)
	var spoor := []
	var n := 0
	var t := 0.0
	var i := 0
	while t < 4.0:
		var dt: float = tempo[i % tempo.size()]
		i += 1
		t += dt
		if draad:
			m.rekendraad.wacht()
		var voor: float = m.env.sim_time
		m._vaar_verder(dt)
		m.rekendraad._begin()
		m.rekendraad.wacht()
		n += roundi((m.env.sim_time - voor) * 60.0)
		while spoor.size() <= n:
			spoor.append(null)
		spoor[n] = [m.phys.pos, m.phys.yaw, m.phys.phi, m.phys.u, m.phys.v]
	# bij een haperend beeld zien we niet elke tussenstap: alleen vergelijken wat we zagen
	if tempo.size() > 1:
		for k in spoor.size():
			if spoor[k] == null and _vast.size() > k:
				spoor[k] = _vast[k]
	else:
		_vast = spoor
	m.world_builder.ai_boats = ai
	var ver := 0.0
	if draad and not ai.is_empty():
		var p0: Vector2 = ai[0]["sk"].pos2()
		for k in 180:
			m.world_builder.update_world(m.sim_t + k / 60.0, 1.0 / 60.0)
			m.rekendraad._begin()
			m.rekendraad.wacht()
		ver = p0.distance_to(ai[0]["sk"].pos2())
	return {"spoor": spoor, "stappen": n, "ai": ver}


var _vast := []


func _verse_boot(m: Node) -> BoatPhysics:
	var p := BoatPhysics.new()
	p.load_config()
	p.init_geometry(m.model)
	p.static_obstacles = m.phys.static_obstacles
	p.havens = m.phys.havens
	p.reset_state(60.0, 60.0, 1.0)
	return p
