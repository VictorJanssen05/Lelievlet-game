extends SceneTree
## Headless test voor lopen, in- en uitstappen (scripts/player/walker.gd) in "Vrij rondzeilen":
## start op de steiger, lopen met W, instappen, uitstappen, van de steiger het water in (zwemmen), aangemeerde boot blijft liggen.
## Run: godot --headless --path . --script res://tests/test_walker.gd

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


func _run() -> void:
	print("=== Lopen, in- en uitstappen (Walker) ===")
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(8)
	var m: Node = current_scene
	var w: Walker = m.walker
	_assert(w != null and w.enabled and w.on_foot, "start te voet (vrij rondzeilen)")
	_assert(not m.hud._sheet_slider.is_visible_in_tree() and not m.hud.compass.is_visible_in_tree() and not m.hud._hud_panel.is_visible_in_tree(), "te voet: geen zeilmeters in beeld")
	_assert(m.hud.minimap.is_visible_in_tree(), "te voet: kaartje wel in beeld")
	var bord0 := float(m.input_state["board"])
	var fok0 := float(m.input_state["jib_lead"])
	_key(KEY_Z, true); _key(KEY_6, true); _key(KEY_T, true); _key(KEY_X, true)
	await _wait(10)
	_key(KEY_Z, false); _key(KEY_6, false); _key(KEY_T, false); _key(KEY_X, false)
	await _wait(2)
	_assert(float(m.input_state["board"]) == bord0 and float(m.input_state["jib_lead"]) == fok0 and not m.hud._telemetry_panel.visible and not m.explain.active, "te voet: zeiltoetsen doen niets")
	_key(KEY_H, true); _key(KEY_H, false)
	await _wait(2)
	var pm := PauzeMenu.huidig(self)
	_assert(pm.instellingen.is_open() and paused, "H opent de toetsenlijst")
	_key(KEY_ESCAPE, true); _key(KEY_ESCAPE, false)
	await _wait(2)
	_assert(not pm.is_open() and not paused and current_scene == m, "Esc: meteen terug in het spel")
	_assert(absf(w.p.y - Walker.PIER_DECK) < 0.05, "staat op het steigerdek (y = %.2f)" % w.p.y)
	var moor0 := Vector2(m.phys.pos.x, m.phys.pos.z)
	# walk forward: W moves away from the camera
	var p0 := w.p
	_key(KEY_W, true)
	await _wait(150)
	_key(KEY_W, false)
	_assert(Vector2(w.p.x - p0.x, w.p.z - p0.z).length() > 0.3, "lopen met W verplaatst de zeiler (%.2f m)" % Vector2(w.p.x - p0.x, w.p.z - p0.z).length())
	# bukken met Ctrl: lager, langzamer, en weer omhoog als je loslaat
	await _wait(60)
	var hoog: float = w.focus_point().y
	_key(KEY_CTRL, true)
	_key(KEY_SHIFT, true)
	_key(KEY_S, true)
	await _wait(60)
	_assert(w.buk == 1.0 and w.houding == "buk" and w.focus_point().y < hoog - 0.3, "Ctrl vasthouden: gebukt (%s)" % w.houding)
	_assert(w.speed > 0.1 and w.speed <= Walker.WALK_V * Walker.BUK_V + 0.05, "gebukt schuifel je, ook met Shift (%.2f m/s)" % w.speed)
	_key(KEY_S, false)
	_key(KEY_SHIFT, false)
	_key(KEY_CTRL, false)
	await _wait(60)
	_assert(w.buk == 0.0 and w.houding == "stand", "los: weer rechtop")
	# opzij of achteruit lopen: je draait één keer om en loopt dan rechtdoor, je blijft niet tollen
	for toets: Key in [KEY_A, KEY_S]:
		w.p = Vector3(p0.x, Walker.PIER_DECK, p0.z)
		m.cam_idle = 5.0
		var gedraaid := 0.0
		var snelst := 0.0
		var vorig: float = w.hdg
		var tijd: float = w.t
		_key(toets, true)
		for k in 400:
			await process_frame
			var d := absf(angle_difference(vorig, w.hdg))
			gedraaid += d
			if w.t > tijd:
				snelst = maxf(snelst, d / (w.t - tijd))
			vorig = w.hdg
			tijd = w.t
			w.p = Vector3(p0.x, Walker.PIER_DECK, p0.z)
		_key(toets, false)
		await _wait(30)
		_assert(gedraaid < 3.6 and snelst < Walker.DRAAI_V + 0.5, "%s vasthouden: niet tollen (%.1f rad gedraaid, hoogstens %.1f rad/s)" % [OS.get_keycode_string(toets), gedraaid, snelst])
	await _wait(60)
	_assert(Vector2(m.phys.pos.x, m.phys.pos.z).distance_to(moor0) < 1.0, "aangemeerde boot blijft liggen")
	var helm: Node3D = m.player_boat["parts"]["crew"][0]["node"]
	_assert(not helm.visible, "stuurman niet in de boot zolang je loopt")
	# board: stand next to the boat
	var b: Vector3 = m.phys.pos
	w.p = Vector3(b.x + 1.2, Walker.PIER_DECK, b.z)
	await _wait(3)
	w.p = Vector3(w.jetty["end"].x - w.jetty["u"].x * 0.5, Walker.PIER_DECK, w.jetty["end"].y - w.jetty["u"].y * 0.5)
	await _wait(3)
	_assert(w.near, "naast de boot: instappen kan")
	w.toggle_board()
	await _wait(5)
	_assert(not w.on_foot and helm.visible, "ingestapt: stuurman weer in de boot")
	# leave: the boat lies still next to the jetty
	w.toggle_board()
	await _wait(5)
	_assert(w.on_foot and w.on_pier(w.p.x, w.p.z), "uitgestapt op de steiger")
	# walk off the end of the jetty into the water
	var e: Vector2 = w.jetty["end"]
	var u: Vector2 = w.jetty["u"]
	var v: Vector2 = w.jetty["v"]
	w.p = Vector3(e.x - u.x * 0.6 - v.x * 0.5, Walker.PIER_DECK, e.y - u.y * 0.6 - v.y * 0.5)
	w.hdg = atan2(-v.x, v.y)   # facing away from the boat side, over the edge
	m.cam_yaw = atan2(cos(w.hdg), sin(w.hdg)) + PI
	_key(KEY_W, true)
	await _wait(90)
	_key(KEY_W, false)
	await _wait(60)
	_assert(w.swim, "van de steiger gestapt: zwemmen")
	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)
