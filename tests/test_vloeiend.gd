extends SceneTree
## Vloeiend beeld (scripts/core/beeld_stand.gd): de RIB en de vlet schokken niet ten opzichte van de camera, ook als
## het beeld niet gelijk loopt met de rekenstappen (55 of 240 beelden per seconde), en de fysica merkt er niets van.
## Run: godot --headless --path . --script res://tests/test_vloeiend.gd

var _fouten := 0


func _check(ok: bool, wat: String) -> void:
	print(("  [PASS] " if ok else "  [FAIL] ") + wat)
	if not ok:
		_fouten += 1


func _initialize() -> void:
	_run.call_deferred()


func _los() -> void:
	var rib := RibPhysics.new()
	rib.reset_state(3.0, 4.0, 0.3)
	rib.vel = Vector3(12.0, 0.0, 0.0)
	var st := BeeldStand.new()
	st.bewaar(rib)
	rib.pos += Vector3(0.2, 0.0, 0.0)
	rib.basis = Basis(Vector3.UP, 0.1) * rib.basis
	var pos := rib.pos
	var draai := rib.basis
	st.toon(rib, 0.25)
	_check(absf(rib.pos.x - 3.05) < 1e-4, "getekend op een kwart van de stap (%.3f)" % rib.pos.x)
	st.terug()
	_check(rib.pos == pos and rib.basis == draai, "daarna heeft de fysica haar eigen stand terug, op de bit gelijk")
	st.toon(rib, 0.25)
	rib.pos.z += 0.01
	st.terug()
	_check(rib.pos.is_equal_approx(pos + Vector3(0.0, 0.0, 0.01)), "een duwtje van de landvasten telt mee")
	st.toon(rib, 0.25)
	rib.reset_state(50.0, 60.0, 0.0)
	st.terug()
	_check(rib.pos == Vector3(50.0, 0.0, 60.0), "neergezet in de box: daar blijft hij")
	st.toon(rib, 0.25)
	_check(rib.pos == Vector3(50.0, 0.0, 60.0), "en hij glijdt er niet heen")
	st.terug()


func _run() -> void:
	print("=== Vloeiend beeld ===")
	_los()
	var gs: Node = root.get_node("GameState")
	gs.start(gs.Mode.VRIJ_VAREN)
	await process_frame
	while current_scene == null or current_scene.get("walker") == null or not current_scene.is_processing():
		await process_frame
	var m: Node = current_scene
	m.set_process(false)
	m.walker.enabled = false
	m.walker.on_foot = false
	m.walker.moor = null
	m.phys.reset_state(60.0, 60.0, 1.0)
	m.cam_tgt = m.phys.pos + Vector3(0.0, 1.3, 0.0)      # de camera hoeft er niet eerst heen te vliegen
	for draad: bool in [false, true]:
		Rekendraad.gebruik = draad
		for fps: float in [55.0, 240.0]:
			var s := _schok(m, m.player_boat["group"], fps, 1.0, draad)
			_check(s < 0.01, "vlet, %d beelden per seconde%s: schok %.4f m" % [fps, ", eigen draad" if draad else "", s])
	Rekendraad.gebruik = false
	var t: TenderMode = m.tender
	t._spawn_and_board()
	for fps: float in [55.0, 240.0]:
		t.rib.reset_state(60.0, 60.0, 1.0)
		Pad.gas = 0.8
		var s := _schok(m, t.node, fps, 3.0, false)
		_check(t.rib.speed > 8.0 and s < 0.03, "RIB, %d km/u, %d beelden per seconde: schok %.4f m" % [t.rib.speed * 3.6, fps, s])
	Pad.gas = 0.0
	print("\n=== KLAAR: %d fout(en) ===" % _fouten)
	quit(1 if _fouten > 0 else 0)


## Grootste sprong van de boot in beeld (plek ten opzichte van de camera) in de laatste seconde van de proef.
func _schok(m: Node, boot: Node3D, fps: float, secs: float, draad: bool) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var t := 0.0
	var was := Vector3.ZERO
	var stap := Vector3.ZERO
	var n := 0
	var ergst := 0.0
	while t < secs + 1.0:
		var dt := rng.randf_range(0.9, 1.1) / fps
		t += dt
		m._process(dt)
		if draad:
			m.rekendraad._begin()
		var nu: Vector3 = boot.position - m.camera.position
		if t > secs:
			n += 1
			if n > 2:
				ergst = maxf(ergst, (nu - was - stap).length())
			stap = nu - was
		was = nu
	if draad:
		m.rekendraad.wacht()
	return ergst
