extends SceneTree
## Headless test: de Avontuur varen in "Vrij rondzeilen" (scripts/gameplay/wachtschip_mode.gd).
## Over de loopplank aan boord lopen, deur van de stuurhut open, naar binnen, stuurwiel pakken, motor starten, trossen los, handel en stuurwiel, meters,
## stuurhut omlaag en weer omhoog, first person vanuit de stuurhut, botsing van de vlet met de Avontuur.
## Run: godot --headless --path . --script res://tests/test_avontuur_varen.gd

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)


func _tap(code: Key) -> void:
	_key(code, true)
	await _wait(2)
	_key(code, false)
	await _wait(2)


const DT := 1.0 / 60.0


## Loop met W in een rechte lijn naar scheeps-lokaal (x, z); true = aangekomen.
func _loop(m: Node, x: float, z: float, sec := 8.0) -> bool:
	var w: Walker = m.walker
	var a: WachtschipMode = m.wachtschip
	_key(KEY_W, true)
	await _wait(1)
	var t := 0.0
	var ok := false
	while t < sec:
		var doel := a.ship.get_transform() * Vector3(x, 0.0, z)
		var naar := Vector2(doel.x - w.p.x, doel.z - w.p.z)
		if naar.length() < 0.10:
			ok = true
			break
		m.cam_yaw = atan2(naar.y, -naar.x)
		if naar.length() < 0.4:
			w.hdg = atan2(naar.x, -naar.y)
		a.physics(DT)
		w.update(DT)
		t += DT
	_key(KEY_W, false)
	await _wait(1)
	w.speed = 0.0
	return ok


func _lok(m: Node) -> Vector3:
	return m.wachtschip.ship.get_transform().affine_inverse() * m.walker.p


## physics vooruitspoelen zonder te renderen
func _spoel(m: Node, sec: float) -> void:
	for i in int(sec * 60.0):
		m.wachtschip.physics(1.0 / 60.0)
		m.env.sim_time += 1.0 / 60.0
	m.wachtschip.update_visual(1.0 / 60.0)


func _run() -> void:
	print("=== Avontuur varen ===")
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(8)
	var m: Node = current_scene
	var w: Walker = m.walker
	var a: WachtschipMode = m.wachtschip
	_assert(a != null, "wachtschip-modus bestaat in Vrij rondzeilen")
	if a == null:
		quit(1)
		return
	var hut := a.bouw.hut
	_assert(hut != null and hut.dak != null and hut.voor.size() == 3 and hut.achter.size() == 3 and hut.zijen.size() == 2, "stuurhut heeft een los dak, 3 voorramen, 3 achterramen en 2 zijwanden")
	_assert(hut.naalden.has("toeren") and hut.naalden.has("olie") and hut.naalden.has("temp") and hut.naalden.has("amp"), "meterpaneel: toeren, olie, temperatuur en ampère")
	_assert(a.bouw.g.find_child("Stuurwiel", true, false) != null and a.bouw.g.find_child("Handel", true, false) != null, "stuurwiel en handel zijn losse onderdelen")
	var start := a.ship.pos
	_assert(a._obst_i >= 0, "de Avontuur staat in de vaste botsing (vlet botst ermee)")

	# zwemmen kan niet door de romp heen
	var nat := a.ship.get_transform() * Vector3(-1.0, 0.0, -4.2)
	w._to_foot(Vector3(nat.x, -0.3, nat.z), 0.0)
	w.swim = true
	w.p.y = -0.3
	_assert(not await _loop(m, -1.0, 0.0, 3.0) and _lok(m).z < -AvontuurBuilder.breed(AvontuurBuilder.s_van(-1.0)), "zwemmend kom je niet door de romp (%.2f)" % _lok(m).z)

	# van de steiger over de loopplank aan boord
	var br := AvontuurBuilder.breed(AvontuurBuilder.s_van(-6.3))
	var spot := a.ship.get_transform() * Vector3(-6.33, 0.0, br + AvontuurLopen.PLANK_L + 0.05)
	var su: Dictionary = w.surface_at(spot.x, spot.z)
	_assert(not bool(su["water"]), "naast de stuurhut (stuurboord) ligt de steiger")
	w._to_foot(Vector3(spot.x, float(su["h"]), spot.z), 0.0)
	await _wait(3)
	var tip: String = m.tender.prompts.current_text()
	_assert(not tip.contains("loopplank") and a.lopen.plank.visible, "loopplank ligt er, zonder aanwijzing: '%s'" % tip)
	_assert(await _loop(m, -6.33, br - 0.4), "over de loopplank op het gangboord (%.2f boven water)" % _lok(m).y)
	_assert(a.lopen.aan_boord and absf(_lok(m).y - AvontuurBuilder.dek(AvontuurBuilder.s_van(-6.33))) < 0.1, "je staat op het dek van de Avontuur")
	await _loop(m, -6.33, 1.62)
	await _wait(3)
	_assert(m.tender.prompts.current_text() == "E: Deur openen", "aanwijzing bij de deur: %s" % m.tender.prompts.current_text())
	_assert(not await _loop(m, -6.33, 0.7, 2.0) and not a.lopen.binnen(), "dichte deur: je blijft buiten")
	await _tap(KEY_E)
	_assert(a.lopen.deur_open[1], "E: deur open")
	for i in 70:
		a.physics(DT)
	a.update_visual(DT)
	_assert(absf(hut.deuren[1][0].rotation.y) > 1.5 and absf(hut.deuren[1][1].rotation.y) > 1.5, "deur zwaait open (onder- en bovenhelft)")
	await _loop(m, -6.33, 1.62)
	_assert(await _loop(m, -6.33, 0.7) and a.lopen.binnen(), "door de deur naar binnen (vloer %.2f)" % _lok(m).y)
	_assert(absf(_lok(m).y - AvontuurStuurhut.VLOER) < 0.05, "op de vloer van de stuurhut")
	_assert(not await _loop(m, -7.3, 1.6, 2.0) and a.lopen.binnen(), "niet door de zijwand")
	_assert(not await _loop(m, -5.5, 0.0, 2.0), "niet door de stuurstand")
	_assert(await _loop(m, AvontuurLopen.STUURPLEK.x, 0.0), "naar het stuurwiel")
	await _wait(3)
	_assert(m.tender.prompts.current_text() == "Enter: Stuurwiel pakken", "aanwijzing: %s" % m.tender.prompts.current_text())
	_assert(not w.sailor.visible, "binnen kijk je door je eigen ogen")
	await _tap(KEY_ENTER)
	_assert(m.tender.prompts.current_text() == "", "aanwijzing weg zodra je stuurt")
	_assert(a.driving and not w.on_foot, "Enter bij het stuurwiel: je stuurt de Avontuur")
	_assert(Toetsen.waar == "schip", "toetsen van het schip gelden")
	_assert(not m.in_vlet(), "zeiltoetsen doen niets")

	# motor starten met de handel in neutraal
	await _tap(KEY_E)
	_assert(a.ship.running, "E start de motor")
	_spoel(m, 5.0)
	_assert(absf(a.ship.rpm - 575.0) < 60.0, "stationair %.0f tpm" % a.ship.rpm)
	_assert(a.olie > 1.0, "oliedruk komt op (%.1f bar)" % a.olie)
	var naald: Node3D = hut.naalden["toeren"]["node"]
	_assert(absf(naald.rotation.z) > 0.1, "toerentellernaald staat niet op nul")

	# vast aan de steiger: gas geven doet niets
	a.ship.lever = 0.6
	_spoel(m, 5.0)
	_assert(a.ship.pos.distance_to(start) < 0.05, "met de trossen vast blijft hij liggen")
	a.ship.lever = 0.0

	# vier losse landvasten; afvaren op de voorspring
	var lj: AvontuurLijnen = a.lijnen
	_assert(lj.alles_vast(), "koplijn, voorspring, achterspring en achterlandvast zitten vast")
	var op_steiger := true
	for i in AvontuurLijnen.LIJNEN.size():
		var q: Vector3 = lj._wal[i]
		op_steiger = op_steiger and w.site.on_jetty(q.x, q.z)
	_assert(op_steiger, "alle vier de bolders aan de wal staan op de steiger")
	var thuis := a.ship.get_transform()
	var kont0 := thuis * Vector3(-12.0, 0.0, 0.0)
	var boeg0 := thuis * Vector3(12.0, 0.0, 0.0)
	await _tap(KEY_1)
	await _tap(KEY_3)
	await _tap(KEY_4)
	_assert(lj.aantal_vast() == 1 and lj.vast[1] and not a.moored, "1, 3, 4: koplijn, achterspring en achterlandvast los, alleen de voorspring zit nog vast")
	_spoel(m, 3.0)
	_assert(a.ship.pos.distance_to(start) < 0.5, "op één spring blijft hij liggen zonder gas (%.2f m)" % a.ship.pos.distance_to(start))
	a.ship.rudder_cmd = 1.0          # roer naar de steiger (stuurboord)
	a.ship.lever = 0.44            # ongeveer 1060 tpm
	_spoel(m, 30.0)
	var kont := a.ship.get_transform() * Vector3(-12.0, 0.0, 0.0)
	var boeg := a.ship.get_transform() * Vector3(12.0, 0.0, 0.0)
	var weg := thuis.affine_inverse() * kont
	_assert(weg.z < -1.5, "vooruit op de voorspring met roer naar de steiger: de kont draait van de steiger af (%.1f m)" % -weg.z)
	_assert(boeg.distance_to(boeg0) < 2.0 and lj.spanning[1] > 1000.0, "de voorspring houdt de kop vast (%.1f m, %.0f N)" % [boeg.distance_to(boeg0), lj.spanning[1]])
	print("    kont %.1f m van zijn plek, boeg %.1f m, koers %.0f°" % [kont.distance_to(kont0), boeg.distance_to(boeg0), rad_to_deg(a.ship.yaw - thuis.basis.get_euler().y)])
	a.ship.lever = 0.0
	a.ship.rudder_cmd = 0.0
	_spoel(m, 3.0)

	# weer aanleggen: L geeft alle lijnen over, de bemanning haalt ze in tot hij op zijn plek ligt
	await _tap(KEY_2)
	_assert(lj.aantal_vast() == 0, "2: voorspring los")
	a.ship.reset_state(start.x - thuis.basis.z.x * 1.0, start.z - thuis.basis.z.z * 1.0, a._thuis.y + 0.03)
	await _tap(KEY_L)
	_assert(lj.alles_vast(), "L bij de ligplaats: alle vier vast")
	_spoel(m, 30.0)
	_assert(a.moored and a.ship.pos.distance_to(start) < 0.01, "ingehaald: hij ligt weer vast op zijn plek (%.2f m)" % a.ship.pos.distance_to(start))

	await _tap(KEY_L)
	_assert(not a.moored and lj.aantal_vast() == 0, "L: alle landvasten los")
	_spoel(m, 1.0)
	_assert(not m.world_builder.site_builder.details.wacht_lijnen.visible, "stootkussens weg")

	# hij ligt met de kop naar de wal: eerst met S achteruit van de steiger weg
	_key(KEY_S, true)
	await _wait(1)
	for i in 90:
		a.physics(1.0 / 60.0)
	_key(KEY_S, false)
	await _wait(1)
	_spoel(m, 25.0)
	_assert(a.ship.lever < -0.3 and a.ship.u < -0.3, "S: achteruit van de wal weg (%.2f m/s)" % a.ship.u)
	_assert(a.ship.pos.distance_to(start) > 5.0, "weg van de steiger (%.1f m)" % a.ship.pos.distance_to(start))
	await _tap(KEY_Q)
	var ruim: Dictionary = m.lake.start_point          # verder op open water
	a.ship.reset_state(float(ruim["x"]), float(ruim["z"]), atan2(float(ruim["gz"]), -float(ruim["gx"])))
	start = a.ship.pos

	# vooruit met W (handel), sturen met D
	_key(KEY_W, true)
	await _wait(1)
	for i in 90:
		a.physics(1.0 / 60.0)
	_key(KEY_W, false)
	await _wait(1)
	_assert(a.ship.lever > 0.3, "W zet de handel naar voren (%.2f)" % a.ship.lever)
	_spoel(m, 20.0)
	_assert(a.ship.u > 0.6, "de Avontuur vaart vooruit (%.2f m/s)" % a.ship.u)
	var cap: Dictionary = m.phys.static_obstacles[a._obst_i]
	_assert(((cap["a"] + cap["b"]) * 0.5).distance_to(Vector2(a.ship.pos.x, a.ship.pos.z)) < 0.1, "botsing van de Avontuur gaat mee")
	_assert(absf(a.bouw.g.position.x - a.ship.pos.x) < 0.01, "model volgt het schip")
	a.ship.rudder_cmd = 1.0
	_spoel(m, 6.0)
	var achterlijk: Vector3 = a.bouw.roer.transform * Vector3(-1.0, 0.0, 0.0)
	_assert(a.ship.rudder > 0.5 and absf(a.bouw.roer.rotation.y - a.ship.rudder) < 1e-4 and achterlijk.z > 0.5, "roerblad draait mee: roer stuurboord = achterkant naar stuurboord (%.0f°)" % rad_to_deg(a.ship.rudder))
	a.ship.rudder_cmd = 0.0

	# stuurhut omlaag
	await _tap(KEY_U)
	_spoel(m, WachtschipMode.HUT_TIJD + 0.5)
	_assert(hut.stand > 0.99, "U: stuurhut omlaag")
	_assert(hut.voor[0].rotation.z < -1.4, "voorste ramen klappen naar voren")
	_assert(hut.achter[0].rotation.z > 1.2, "achterste ramen klappen naar achteren")
	_assert(hut.dak.position.x < AvontuurStuurhut.X0, "dak ligt achterop")
	_assert(not hut.zijen[0].visible, "zijwanden zijn gezakt")
	await _tap(KEY_U)
	_spoel(m, WachtschipMode.HUT_TIJD + 0.5)
	_assert(hut.stand < 0.01 and absf(hut.voor[0].rotation.z) < 0.01 and hut.zijen[1].visible, "U: stuurhut weer omhoog")

	# midden op het water: terug naar de box, aan het stuurwiel (R vasthouden of het menu)
	a.ship.lever = 0.6
	a.ship.u = 1.5
	_assert(str(m.menu_regels()[0][0]) == "Boot terug naar de box", "Esc-menu: '%s'" % m.menu_regels()[0][0])
	_key(KEY_R, true)
	for i in 200:
		await _wait(1)
		if a.in_box():
			break
	_key(KEY_R, false)
	_spoel(m, 2.0)
	_assert(a.driving and a.moored and lj.alles_vast() and a.in_box() and not a.ship.running and a.ship.lever == 0.0, "R vasthouden: de Avontuur ligt vast op zijn ligplaats, motor uit, jij nog aan het stuurwiel")
	# en als je er los op rondloopt: eerst het schip terug, daarna jij naar de steiger
	a._trossen()
	a.ship.reset_state(start.x, start.z, 0.4)
	await _tap(KEY_ENTER)
	_assert(w.on_foot and a.lopen.aan_boord and not a.in_box(), "stuurwiel los, midden op het water")
	m.terug_naar_start()
	a.physics(DT)
	w.update(DT)
	_assert(a.in_box() and a.moored and a.lopen.aan_boord and w.p.distance_to(a.ship.pos) < 12.0, "terug: het schip ligt in de box en jij staat er nog op")
	m.terug_naar_start()
	for i in 5:
		w.update(DT)
	_assert(w.on_foot and not a.lopen.aan_boord and w.site.on_jetty(w.p.x, w.p.z), "nog een keer: jij staat op de steiger")
	w._to_foot(a.ship.get_transform() * AvontuurLopen.STUURPLEK, 0.0)
	w.p = a.ship.get_transform() * AvontuurLopen.STUURPLEK
	w.swim = false
	a.lopen.op_stuurplek()
	await _tap(KEY_ENTER)
	_assert(a.driving, "en weer aan het stuurwiel")
	a._trossen()
	a.ship.reset_state(start.x, start.z, 0.4)
	a.ship.start_engine()
	a.ship.lever = 0.6
	_spoel(m, 20.0)

	# first person vanuit de stuurhut
	while m.cam_mode != 2:
		await _tap(KEY_C)
	await _wait(3)
	var eye: Vector3 = a.cam_eye()
	_assert(m.camera.global_position.distance_to(eye) < 0.05, "Aan boord: camera op de ogen van de stuurman")
	var lokaal: Vector3 = a.bouw.g.global_transform.affine_inverse() * m.camera.global_position
	_assert(lokaal.x > AvontuurStuurhut.X0 and lokaal.x < AvontuurStuurhut.X1 and absf(lokaal.z) < AvontuurStuurhut.B, "camera staat in de stuurhut")
	_assert(not a.driver.visible, "eigen poppetje verborgen in first person")
	while m.cam_mode != 0:
		await _tap(KEY_C)
	await _wait(3)
	_assert(m.camera.global_position.distance_to(a.ship.pos) > 10.0 and a.driver.visible, "Volgen: third person, stuurman zichtbaar aan het wiel")

	# neutraal en hoorn
	await _tap(KEY_Q)
	_assert(absf(a.ship.lever) < 0.01, "Q: handel in neutraal")
	_key(KEY_SPACE, true)
	await _wait(2)
	a.physics(1.0 / 60.0)
	_assert(a._hoorn, "spatie = scheepshoorn")
	_key(KEY_SPACE, false)
	await _wait(2)

	# midden op de plas het stuurwiel loslaten en naar buiten lopen terwijl hij nog vaart
	a.ship.lever = 0.7
	_spoel(m, 20.0)
	await _tap(KEY_ENTER)
	_assert(not a.driving and w.on_foot and a.lopen.binnen(), "Enter: stuurwiel los, je staat in de stuurhut")
	_assert(a.ship.speed > 1.0, "de Avontuur loopt nog uit (%.1f km/u)" % (a.ship.speed * 3.6))
	var l0 := _lok(m)
	for i in 60:
		a.physics(DT)
		w.update(DT)
	_assert(l0.distance_to(_lok(m)) < 0.05, "je vaart mee als je stilstaat")
	await _loop(m, -6.33, 0.7)
	_assert(await _loop(m, -6.33, 1.7) and not a.lopen.binnen() and a.lopen.aan_boord and not w.swim, "door de deur naar het gangboord, varend")
	_assert(not await _loop(m, -6.33, 3.5, 2.0) and a.lopen.aan_boord, "de reling houdt je aan boord")
	print("Resultaat: %s (%d fout)" % ["GROEN" if _failures == 0 else "ROOD", _failures])
	quit(1 if _failures > 0 else 0)
