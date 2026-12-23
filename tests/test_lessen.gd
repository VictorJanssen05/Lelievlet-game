extends SceneTree
## De theorie en extra oefeningen onder Leren: elke voorbeeldvaart loopt goed af, en de lessen met vragen kun je halen.
## Run: godot --headless --path . --script res://tests/test_lessen.gd

const DT := 1.0 / 60.0
var _fout := 0


func _assert(ok: bool, t: String) -> void:
	print("  [PASS] " if ok else "  [FAIL] ", t)
	if not ok:
		_fout += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for les in MenuCatalog.extra_lessen():
		_vaar_voor(les["id"], les["naam"])
	var met_vragen := MenuCatalog.extra_lessen().filter(func(l: Dictionary) -> bool: return QuizPaneel.past_bij(DemoAutopilot.load_manoeuvre(l["id"])))
	_assert(met_vragen.size() == 3, "drie lessen hebben vragen")
	for les: Dictionary in met_vragen:
		await _doe_vragen(les["id"])
	print("Klaar, %d fout" % _fout)
	quit(1 if _fout > 0 else 0)


func _vaar_voor(id: String, naam: String) -> void:
	var ap := DemoAutopilot.new(DemoAutopilot.load_manoeuvre(id))
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	var env := EnvState.new()
	ap.apply_start_setup(phys, env, null)
	var t := 0.0
	var goed := ap.step_count() > 0
	while t < ap.total_duration() and goed:
		phys.step(ap.compute_input(phys, env, t, DT), env, null, DT)
		env.sim_time += DT
		t += DT
		goed = phys.pos.is_finite() and is_finite(phys.yaw) and phys.pos.y > -2.0
	_assert(goed, "%s %s: voorbeeld loopt goed af (%.0f s)" % [id, naam, t])


func _doe_vragen(id: String) -> void:
	var gs: Node = root.get_node("GameState")
	gs.start(gs.Mode.MANOEUVRE_LAB, id, {})
	await process_frame
	while not (current_scene is ManoeuvreLab):
		await process_frame
	await process_frame
	var lab: ManoeuvreLab = current_scene
	lab.start_practice()
	_assert(lab.quiz != null and lab.quiz.vragen.size() > 1, "%s: Nu jij! opent de vragen" % id)
	if lab.quiz == null:
		return
	var q := lab.quiz
	var aantal := q.vragen.size()
	q.antwoord((int(q.nu["juist"]) + 1) % (q.nu["opties"] as Array).size())
	_assert(q.fouten == 1 and q._rij.size() == aantal, "%s: een foute vraag komt terug" % id)
	await process_frame
	q.verder()
	await process_frame
	var n := 0
	while lab.quiz != null and n < 50:
		q.antwoord(int(q.nu["juist"]))
		await process_frame
		q.verder()
		await process_frame
		n += 1
	_assert(n == aantal and lab.coach.badge_earned, "%s: alles goed geeft de badge" % id)
