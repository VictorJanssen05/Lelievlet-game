extends SceneTree
## Headless test: groene loods van Maasgroep 18 — schuifdeur (E), de Mariner op de motorbok (E =
## RIB te water laten in het insteekhaventje / ophalen), toets-aanwijzingen en instappen in de RIB.
## Run: godot --headless --path . --script res://tests/test_loods.gd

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


func _tap(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	var up := ev.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame


func _put(w: Walker, site: MaasgroepSite, a: float, d: float) -> void:
	var p := site.to_world(a, d)
	w.p = Vector3(p.x, MaasgroepSite.QUAY_H, p.y)
	w.speed = 0.0
	var m: Node = current_scene
	m.cam_tgt = w.focus_point()   # headless lopen frames snel: camera niet laten naijlen


func _run() -> void:
	print("=== Groene loods, Mariner en RIB in het haventje ===")
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(10)
	var m: Node = current_scene
	var site: MaasgroepSite = m.world_builder.site
	var sb: MaasgroepBuilder = m.world_builder.site_builder
	var w: Walker = m.walker
	var t: TenderMode = m.tender
	_assert(t != null and t.prompts != null, "toets-aanwijzingen aangemaakt")
	_assert(sb.shed_door != null and sb.motor_stand != null and sb.motor_stand.get_node_or_null("MarinerMotor") != null, "loods met schuifdeur en de Mariner op de motorbok")

	# Bij de deur: aanwijzing + E opent de deur
	var s := MaasgroepSite.SHED
	_put(w, site, float(s["a0"]) - 1.0, float(s["door_d"]))
	await _wait(30)
	_assert(t.prompts.current_text() == "E: Deur openen", "bij de deur: '%s'" % t.prompts.current_text())
	_assert(t.prompts._box.visible, "aanwijzing staat op het scherm")
	await _tap(KEY_E)
	_assert(site.shed_door_open, "E opent de schuifdeur")
	await _wait(90)
	_assert(absf(sb.shed_door.position.x - float(s["door_d"])) > 2.0, "deur is opzij geschoven")

	# Naar binnen lopen (W, camera kijkt naar de deur toe)
	var din := site.to_world(float(s["a0"]) + 1.5, float(s["door_d"]))
	m.cam_yaw = atan2(-(din.y - w.p.z), din.x - w.p.x) + PI
	var ev := InputEventKey.new(); ev.keycode = KEY_W; ev.physical_keycode = KEY_W; ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(150)
	var up := ev.duplicate(); up.pressed = false
	Input.parse_input_event(up)
	await _wait(3)
	_assert(site.in_shed(w.p.x, w.p.z), "door de open deur de loods in gelopen")
	# Camera gaat mee naar binnen, ook ver uitgezoomd en welke kant je ook op kijkt
	_put(w, site, float(s["a0"]) + 3.5, float(s["door_d"]) - 2.5)
	m.cam_dist = 12.0
	for hoek in 8:
		m.cam_yaw = hoek * TAU / 8.0
		m.cam_idle = 0.0
		await _wait(2)
		var c: Vector3 = m.camera.position
		_assert(site.in_shed(c.x, c.z) and c.y < MaasgroepSite.QUAY_H + float(s["h"]), "camera binnen bij kijkhoek %d" % (hoek * 45))
	_put(w, site, float(s["a0"]) - 1.5, float(s["d0"]) + 2.0)      # buiten, met de loods in de rug
	m.cam_yaw = atan2(-(site.to_world(float(s["a1"]), float(s["d0"]) + 2.0).y - w.p.z), site.to_world(float(s["a1"]), float(s["d0"]) + 2.0).x - w.p.x)
	m.cam_idle = 0.0
	await _wait(2)
	_assert(not site.in_shed(m.camera.position.x, m.camera.position.z), "buiten blijft de camera buiten")
	m.cam_dist = 5.5

	# Tegen de achtermuur lopen: je blijft binnen
	_put(w, site, float(s["a1"]) - 1.5, float(s["d0"]) + 1.5)
	var dback := site.to_world(float(s["a1"]) + 3.0, float(s["d0"]) + 1.5)
	m.cam_yaw = atan2(-(dback.y - w.p.z), dback.x - w.p.x) + PI
	Input.parse_input_event(ev)
	await _wait(90)
	Input.parse_input_event(up)
	await _wait(3)
	_assert(site.in_shed(w.p.x, w.p.z), "niet door de loodsmuur heen gelopen")

	# Bij de motorbok: E = RIB te water laten
	var ml := site.shed_motor_local()
	_put(w, site, ml.x + 1.0, ml.y)
	await _wait(3)
	_assert(t.prompts.current_text() == "E: RIB te water laten", "bij de Mariner: '%s'" % t.prompts.current_text())
	await _tap(KEY_E)
	_assert(t.active and not t.driving, "RIB ligt in het water (nog niet ingestapt)")
	_assert(site.near_inlet(t.rib.pos.x, t.rib.pos.z, 0.0), "RIB ligt in het insteekhaventje")
	await _wait(4)
	_assert(not sb.motor_stand.get_node("MarinerMotor").visible, "motor is van de bok (zit op de RIB)")
	var p0 := t.rib.pos
	await _wait(180)
	_assert(Vector2(t.rib.pos.x - p0.x, t.rib.pos.z - p0.z).length() < 0.6 and not t.rib.on_land, "RIB blijft rustig in het haventje liggen (%.2f m)" % Vector2(t.rib.pos.x - p0.x, t.rib.pos.z - p0.z).length())
	_assert(t.prompts.current_text() == "E: RIB ophalen", "bij de bok nu: '%s'" % t.prompts.current_text())

	# Naar de kade langs het haventje en instappen
	_put(w, site, float(MaasgroepSite.INLET[1]) + 0.4, -4.2)
	await _wait(3)
	_assert(t.prompts.current_text() == "Enter: In de RIB stappen", "op de kade langs het haventje: '%s'" % t.prompts.current_text())
	await _tap(KEY_ENTER)
	_assert(t.driving and not t.prompts._box.visible, "ingestapt, geen aanwijzing meer")
	# Het haventje uit varen
	var kw := InputEventKey.new(); kw.keycode = KEY_W; kw.physical_keycode = KEY_W; kw.pressed = true
	Input.parse_input_event(kw)
	await _wait(235)
	var kwu := kw.duplicate(); kwu.pressed = false
	Input.parse_input_event(kwu)
	var lr := site.to_local(t.rib.pos.x, t.rib.pos.z)
	_assert(lr.y > 0.8 and not site.near_inlet(t.rib.pos.x, t.rib.pos.z, 0.0), "RIB het haventje uit gevaren (d = %.1f m)" % lr.y)
	_assert(not is_nan(t.rib.pos.x), "geen NaN")

	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)
