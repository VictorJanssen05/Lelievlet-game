extends SceneTree
## Wedstrijd in je eentje: de banen passen bij elke wind, de computerboten starten na de toeter, ronden alle boeien en
## finishen, en voorrang telt. Run: godot --headless --path . --script res://tests/test_wedstrijd.gd
## Een andere wedstrijd bekijken: -- --baan=R-PLAS --wind=225 --kracht=2 --boten=4 --spoor=1 (elke 15 s waar iedereen is)

const DT := 1.0 / 30.0
var _fout := 0


func _assert(ok: bool, t: String) -> void:
	print("  [PASS] " if ok else "  [FAIL] ", t)
	if not ok:
		_fout += 1


func _initialize() -> void:
	_run.call_deferred()


func _arg(naam: String, anders: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % naam):
			return a.get_slice("=", 1)
	return anders


func _run() -> void:
	var lake := LakeData.new()
	lake.load_from_file("res://data/plas.json")
	var alleen := _arg("wind", "")
	if alleen == "":
		for r in MenuCatalog.RACES:
			var past := 0
			for k in 8:
				var ruw := WedstrijdBaan.maak(r["id"], lake, k * PI * 0.25)
				var b := CourseLoader.parse(ruw, lake) if not ruw.is_empty() else {}
				if not b.is_empty() and b["valid"] and b["warnings"].is_empty():
					past += 1
			_assert(past == 8, "%s past bij alle 8 windrichtingen (%d)" % [r["naam"], past])
	var gs: Node = root.get_node("GameState")
	gs.wind_van = deg_to_rad(float(_arg("wind", "0")))
	gs.wind_level = int(_arg("kracht", "4"))
	var aantal := int(_arg("boten", "2"))
	gs.tegenstanders = aantal
	gs.start(gs.Mode.RACE, _arg("baan", "R-UPDOWN"), {"naam": "Proef", "aftellen": 30.0})
	await process_frame
	while current_scene == null or current_scene.get("vaarregels") == null or not current_scene.is_processing():
		await process_frame
	var m: Node = current_scene
	m.set_process(false)
	m.mode_banner.set_process(false)
	var w: WedstrijdMode = m.wedstrijd
	_assert(w != null and w.tegen.size() == aantal, "wedstrijd met %d computerboten" % aantal)
	if w == null:
		quit(1)
		return
	var klok: RaceClock = m.mode_banner.clock
	_assert(m.wind_op_slot() != "" and not m.env.gust_enabled, "de wind ligt vast")

	if alleen == "":
		_voorrang(m)

	# varen: alleen de computerboten en de regels, jouw vlet blijft ver weg liggen
	var t := 0.0
	var dichtst := INF
	var max_duur := float(_arg("duur", "1500"))
	while t < max_duur:
		klok.tick(DT)
		m.phys.pos.x = 5000.0      # uit de buurt
		m.vaarregels.update(DT)
		w.update(DT)
		var vloot: Array = m.world_builder.ai_fleet()
		for i in w.tegen.size():
			var sk: AISkipper = w.tegen[i]["sk"]
			var anderen := vloot.duplicate()
			anderen.remove_at(i)
			sk.step(m.env, m.lake, anderen, DT)
			for j in i:
				dichtst = minf(dichtst, sk.pos2().distance_to((w.tegen[j]["sk"] as AISkipper).pos2()))
		m.env.sim_time += DT
		t += DT
		if _arg("spoor", "") != "" and fmod(t, 15.0) < DT:
			print("  %4.0f " % t, w.tegen.map(func(a: Dictionary) -> String: return "p%d (%d,%d) %.1fm/s%s" % [a["runner"].next_index, a["sk"].pos2().x, a["sk"].pos2().y, a["sk"].velocity().length(), "!" if is_finite(a["sk"].wijk_koers) else ""]))
		if w.tegen.all(func(a: Dictionary) -> bool: return (a["runner"] as CourseRunner).is_done()):
			break
	print("  klaar na %.0f s, dichtste nadering computerboten %.1f m, loefboei op %.0f m" % [t, dichtst, w.baan["gates"][0]["center"].distance_to(w.baan["gates"][1]["center"])])
	for a in w.tegen:
		var r: CourseRunner = a["runner"]
		var p: Vector2 = (a["sk"] as AISkipper).pos2()
		_assert(r.state == CourseRunner.State.FINISHED, "%s finisht: %s, start +%.0f s, straf %d s, poort %d, tussen %s" % [a["naam"], Scoring.format_time(a["tijd"]), r.start_time, int(r.penalty_s), r.next_index, r.splits.map(func(x: float) -> int: return int(x))])
	if alleen == "":
		await _uitslag_en_opnieuw(m, w)
	print("Klaar, %d fout" % _fout)
	quit(1 if _fout > 0 else 0)


## Een computerboot recht voor je: je krijgt te zien wie wijkt, een aanvaring kost tijd, en je vaart er niet doorheen.
func _voorrang(m: Node) -> void:
	var v: Vaarregels = m.vaarregels
	var gezien := []
	v.beoordeeld.connect(func(e: Dictionary) -> void: gezien.append(e))
	v.rustig.clear()
	var ander: AISkipper = m.wedstrijd.tegen[0]["sk"]
	var hier := ander.pos2()
	for a: Dictionary in m.wedstrijd.tegen.slice(1):
		(a["sk"] as AISkipper).phys.pos.z += 300.0
	var hint := false
	for i in 200:      # recht op elkaar af, zonder uit te wijken
		var d := 45.0 - i * 0.25
		m.phys.pos = Vector3(hier.x - d, m.phys.pos.y, hier.y)
		m.phys.yaw = 0.0
		m.phys.u = 1.6
		v.update(0.1)
		hint = hint or v._kaart.visible
	_assert(hint, "je krijgt in beeld wie er moet wijken")
	_assert(not m.phys.obstacles.is_empty(), "de computerboot is een echte romp, je vaart er niet doorheen")
	var botsing := gezien.filter(func(e: Dictionary) -> bool: return e["soort"] == "aanvaring")
	_assert(botsing.size() == 1 and float(botsing[0]["straf"]) > 0.0, "een aanvaring telt een keer, met straf (%s)" % [botsing.map(func(e: Dictionary) -> String: return str(e.get("met")))])
	m.wedstrijd.leg_klaar()


func _uitslag_en_opnieuw(m: Node, w: WedstrijdMode) -> void:
	w.runner.state = CourseRunner.State.FINISHED
	w.runner.end_time = 5000.0
	var st := w.stand()
	_assert(st.size() == w.tegen.size() + 1 and st[-1]["jij"], "wie het laatst binnenkomt staat onderaan de stand")
	w._op_gebeurtenis("finish", "")
	_assert(w._uitslag.visible, "na de finish komt de uitslag")
	m.terug_naar_start()
	await process_frame
	_assert(not w._uitslag.visible and w.runner.next_index == 0 and m.mode_banner.clock.to_start() > 20.0, "opnieuw varen: aftellen en baan beginnen van voren af aan")
	w.stop()
	await process_frame
	_assert(m.wedstrijd == null and m.mode_banner == null, "stoppen: vrij verder zeilen")
	m.vaarregels.update(0.2)
	_assert(not m.vaarregels.streng, "bij vrij zeilen kost voorrang geen tijd")
