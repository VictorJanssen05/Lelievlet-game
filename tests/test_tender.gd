extends SceneTree
## Headless test: RIB-tender in "Vrij rondzeilen" (scripts/gameplay/tender_mode.gd).
## Oproepen vanaf de steiger, vrij water, gas geven, sturen, vlet blijft liggen, terug naar waar je was.
## Run: godot --headless --path . --script res://tests/test_tender.gd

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


func _press(m: Node, code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	m._unhandled_input(ev)


## via de echte invoerweg (Input → _input → _unhandled_input), zoals een toetsaanslag in het spel
func _tap(code: Key) -> void:
	_key(code, true)
	await _wait(2)
	_key(code, false)
	await _wait(2)


func _run() -> void:
	print("=== RIB-tender oproepen en varen ===")
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(8)
	var m: Node = current_scene
	var w: Walker = m.walker
	var t: TenderMode = m.tender
	_assert(t != null and not t.active, "tender bestaat, ligt nog niet in het water")
	var start := w.p
	var moor0 := Vector2(m.phys.pos.x, m.phys.pos.z)

	await _tap(KEY_F6)
	_assert(t.active and t.driving, "oproepen: RIB ligt in het water en jij zit erin")
	_assert(not w.on_foot and w.away and not w.sailor.visible, "zeiler niet meer te voet")
	var rp := Vector2(t.rib.pos.x, t.rib.pos.z)
	_assert(m.lake.land_sdf(rp.x, rp.y) < -2.5, "op open water gespawnd (sdf %.1f)" % m.lake.land_sdf(rp.x, rp.y))
	_assert(rp.distance_to(Vector2(start.x, start.z)) < 65.0, "dicht bij waar je stond (%.0f m)" % rp.distance_to(Vector2(start.x, start.z)))
	_assert(t._clear(rp, 1.0), "vrij van kade, steigers en boten")
	_assert(not m.hud.visible and t._hud.visible, "RIB-HUD in plaats van de zeil-HUD")

	# gas: hij gaat varen en blijft drijven, ook tussen de steigers door botst hij hooguit
	_key(KEY_W, true)
	await _wait(240)
	_key(KEY_W, false)
	var bw: BoatWaves = m.water_sys.boat_waves
	# getekend tussen twee rekenstappen in (BeeldStand): zelfde druk, plek hooguit één stap terug
	var bron: Array = BoatWaves._hoger({"press": t.rib.golfbronnen(), "vel": Vector2(t.rib.vel.x, t.rib.vel.z), "rib": true})
	var getekend: Array = bw._slot_press[0]
	var gelijk: bool = bw._slot_id[0] == "self" and getekend.size() == bron.size()
	for i in mini(getekend.size(), bron.size()):
		gelijk = gelijk and (getekend[i] as Vector3).distance_to(bron[i]) < 0.35 and is_equal_approx(getekend[i].z, bron[i].z)
	_assert(gelijk, "Veld gebruikt de actuele bodembelasting van de RIB")
	_assert(m.water_sys.mat_inner.get_shader_parameter("u_boat").z == 1.0, "RIB-schroefspoor actief")
	var v := t.rib.speed
	_assert(v > 6.0, "vol gas: %.0f km/u" % (v * 3.6))
	_assert(not is_nan(t.rib.pos.x) and t.rib.pos.y > -1.0, "drijft nog (y = %.2f)" % t.rib.pos.y)
	_assert(Vector2(m.phys.pos.x, m.phys.pos.z).distance_to(moor0) < 1.5, "je vlet blijft aan de steiger liggen")
	var helm: Node3D = m.player_boat["parts"]["crew"][0]["node"]
	_assert(not helm.visible and t.driver.visible, "stuurman zit in de RIB, niet in de vlet")
	# sturen
	var h0 := t.rib.get_compass_heading()
	_key(KEY_W, true)
	_key(KEY_D, true)
	await _wait(60)
	_key(KEY_D, false)
	_key(KEY_W, false)
	var dh := atan2(sin(t.rib.get_compass_heading() - h0), cos(t.rib.get_compass_heading() - h0))
	_assert(absf(dh) > 0.15, "D stuurt (%.0f°)" % rad_to_deg(dh))
	_assert(t._speed_lbl.text.ends_with("km/u"), "HUD toont snelheid (%s)" % t._speed_lbl.text)
	# zeiltoetsen doen niets
	var sheet0: float = m.input_state["jib_mode"] == "normal"
	_press(m, KEY_F)
	_assert((m.input_state["jib_mode"] == "normal") == bool(sheet0), "F (fok bak) doet niets in de RIB")

	# turbo (100 pk): alleen met de ontwikkelmodus aan, en nooit bij samen zeilen
	Voorkeuren.zet("rib_turbo", true)
	t.physics(1.0 / 60.0)
	_assert(not t.rib.turbo, "turbo doet niets zonder ontwikkelmodus")
	Voorkeuren.zet("ontwikkel", true)
	t.physics(1.0 / 60.0)
	t._update_hud()
	_assert(t.rib.turbo and t._info_lbl.text.begins_with("TURBO"), "turbo aan: %s" % t._info_lbl.text)
	var nc := NetClient.new()
	t.net = nc
	t.physics(1.0 / 60.0)
	_assert(not t.rib.turbo, "bij samen zeilen de gewone motor")
	t.net = null
	nc.free()
	Voorkeuren.zet("rib_turbo", false)
	Voorkeuren.zet("ontwikkel", false)
	t.physics(1.0 / 60.0)
	_assert(not t.rib.turbo, "turbo weer uit")

	# terug naar de box: de RIB met jou erin in het haventje
	var haven: Vector2 = w.site.rib_launch()["p"]
	_assert(str(m.menu_regels()[0][0]) == "Boot terug naar de box", "Esc-menu: '%s'" % m.menu_regels()[0][0])
	await _wait(30)
	m.terug_naar_start()
	for i in 120:
		t.physics(1.0 / 60.0)
	_assert(t.driving and Vector2(t.rib.pos.x, t.rib.pos.z).distance_to(haven) < 1.0 and t.rib.speed < 0.5, "terug: de RIB ligt stil in het haventje (%.2f m)" % Vector2(t.rib.pos.x, t.rib.pos.z).distance_to(haven))

	# F6 nogmaals: RIB weg, terug op de steiger
	await _tap(KEY_F6)
	_assert(not t.active and not t.driving and not t.node.visible, "nogmaals: RIB weg")
	_assert(w.on_foot and not w.away and Vector2(w.p.x, w.p.z).distance_to(Vector2(start.x, start.z)) < 0.5, "terug te voet op je plek")
	_assert(m.hud.visible, "zeil-HUD weer zichtbaar")
	_assert(not m.explain.active, "de uitlegpijlen zijn niet aangesprongen")

	# vanuit de vlet oproepen en weer terug in de vlet
	w.on_foot = false
	w.moor = null
	w.sailor.visible = false
	await _wait(3)
	await _tap(KEY_F6)
	_assert(t.driving and w.moor != null, "vanuit de vlet: vlet wordt vastgelegd")
	await _tap(KEY_F6)
	_assert(not w.on_foot and w.moor == null and helm.visible, "terug aan het roer van de vlet")

	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)
