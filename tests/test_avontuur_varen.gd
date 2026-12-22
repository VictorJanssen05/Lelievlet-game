extends SceneTree
## Headless test: de Avontuur varen in "Vrij rondzeilen" (scripts/gameplay/wachtschip_mode.gd).
## Naar het wachtschip lopen, instappen, motor starten, trossen los, handel en stuurwiel, meters,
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

	# naar het schip lopen en instappen
	var s := a.ship.starboard()
	var spot := a.ship.pos + s * (WachtschipPhysics.BEAM * 0.5 + 0.6) - a.ship.forward() * 6.0
	var su: Dictionary = w.surface_at(spot.x, spot.z)
	_assert(not bool(su["water"]), "naast de stuurhut (stuurboord) ligt de steiger")
	w._to_foot(Vector3(spot.x, float(su["h"]), spot.z), 0.0)
	await _wait(3)
	var tip: String = m.tender.prompts.current_text()
	_assert(tip == "Enter: Aan boord van de Avontuur", "aanwijzing bij het schip: %s" % tip)
	await _tap(KEY_ENTER)
	_assert(m.tender.prompts.current_text() == "", "aanwijzing weg zodra je aan boord bent")
	_assert(a.driving and not w.on_foot, "Enter bij de Avontuur: je staat in de stuurhut")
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
	await _tap(KEY_L)
	_assert(not a.moored, "L: trossen los")
	_spoel(m, 1.0)
	_assert(not m.world_builder.site_builder.details.wacht_lijnen.visible, "stootkussens en trossen weg")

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

	# uitstappen midden op het water kan niet
	_spoel(m, 1.0)
	await _tap(KEY_ENTER)
	_assert(a.driving, "midden op de plas / met vaart kun je niet uitstappen")
	print("Resultaat: %s (%d fout)" % ["GROEN" if _failures == 0 else "ROOD", _failures])
	quit(1 if _failures > 0 else 0)
