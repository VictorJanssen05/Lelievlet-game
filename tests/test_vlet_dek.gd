extends SceneTree
## Headless test: op de vletten staan en lopen (VletDek): van de steiger aan boord, over de doften naar het voordek,
## om de mast heen, meedeinen, terug op de steiger, over de rand het water in, en Enter in de boot.
## Run: godot --headless --path . --script res://tests/test_vlet_dek.gd

const DT := 1.0 / 60.0
var _failures := 0
var m: Node
var w: Walker
var site: MaasgroepSite


func _check(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _zet(a: float, d: float) -> void:
	var q := site.to_world(a, d)
	w.swim = false
	w.air = false
	w.p = Vector3(q.x, Walker.PIER_DECK, q.y)
	w.speed = 0.0


## Loop met W naar (a, d); geeft terug of hij er kwam. laagste = laagste voethoogte onderweg.
var laagste := 0.0
func _loop(a: float, d: float, sec := 6.0) -> bool:
	laagste = INF
	_key(KEY_W, true)
	var q := site.to_world(a, d)
	var er := false
	for i in int(sec / DT):
		var r := Vector2(q.x - w.p.x, q.y - w.p.z)
		if r.length() < 0.12:
			er = true
			break
		m.cam_yaw = atan2(r.y, -r.x)
		m.env.sim_time += DT
		w.update(DT)
		m.haven.update(DT, 0.0)
		laagste = minf(laagste, w.p.y)
	_key(KEY_W, false)
	w.speed = 0.0
	for i in 20:
		w.update(DT)
	return er


func _run() -> void:
	print("=== Staan en lopen op de vletten ===")
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(8)
	m = current_scene
	w = m.walker
	site = m.world_builder.site
	# de reservevlet staat bij het begin in de botenloods: haal hem naar zijn box, dan liggen ze er alle negen
	m.haven.wissel(m.haven.liggers.find_custom(func(q: Dictionary) -> bool: return VlootHaven.in_loods(q)), w.moor)
	w.start_on_jetty()
	await _wait(3)
	m.process_mode = Node.PROCESS_MODE_DISABLED      # de test zet zelf de stappen
	w.process_mode = Node.PROCESS_MODE_DISABLED

	_check(VletDek.hoogte(-2.2, 0.3) > 0.35 and absf(VletDek.hoogte(-0.9, 0.3) + 0.1) < 0.06 and absf(VletDek.hoogte(0.38, 0.3) - 0.38) < 0.03 and VletDek.hoogte(1.7, 0.2) > 0.28, "achterdek, vlonder, doft en voordek op de juiste hoogte")
	_check(is_nan(VletDek.hoogte(0.0, 1.0)) and is_nan(VletDek.hoogte(3.0, 0.0)), "buiten de romp is geen dek")

	var fout := []
	for b: Dictionary in site.berths:
		if b["kind"] != "vlet":
			continue
		var d := float(b["d"]); var a := float(b["a"])
		var naam: String = Vloot.BOTEN[int(b["boot"])]["naam"]
		_zet(12.0, d)
		var aan := _loop(a + 2.1, d + 0.25) and not w.swim and not w.vletten.aan_boord.is_empty()
		var voor := _loop(a + 0.9, d + 0.3) and _loop(a - 0.4, d + 0.35) and _loop(a - 1.7, d + 0.1) and not w.swim and not w.vletten.aan_boord.is_empty()
		var terug := _loop(a - 0.4, d + 0.35) and _loop(a + 2.1, d + 0.25) and _loop(12.0, d) and not w.swim and w.on_pier(w.p.x, w.p.z) and absf(w.p.y - Walker.PIER_DECK) < 0.05
		if not (aan and voor and terug):
			fout.append("%s %s %s %s" % [naam, aan, voor, terug])
	_check(fout.is_empty(), "alle negen: van de steiger aan boord, tot op het voordek en weer terug %s" % str(fout))

	# de schouwen: van de steiger over de doften naar de voorplecht en terug
	fout = []
	for b: Dictionary in site.berths:
		if b["kind"] != "schouw":
			continue
		var d := float(b["d"]); var a := float(b["a"])
		var wal: Vector2 = b.get("wal", Vector2(12.0, d))
		_zet(wal.x, wal.y)
		var in_: Array = [[a + 0.5, d - 0.4]] if b.has("langszij") else [[a + 2.6, d + 0.25], [a + 1.0, d + 0.3]]
		var goed := true
		var voor := [[a - 0.6, d + 0.35], [a - 1.4, d + 0.35], [a - 2.2, d + 0.1], [a - 1.4, d + 0.35], [a - 0.6, d + 0.35]]
		var uit := in_.duplicate()
		uit.reverse()
		for q: Array in in_ + voor + uit:
			goed = goed and _loop(q[0], q[1]) and not w.swim and not w.vletten.aan_boord.is_empty()
			if not goed:
				fout.append("%s bij %s (%s, zwemt %s)" % [Vloot.BOTEN[int(b["boot"])]["naam"], q, site.to_local(w.p.x, w.p.z), w.swim])
				break
		if goed and not (_loop(wal.x, wal.y) and not w.swim and w.on_pier(w.p.x, w.p.z)):
			fout.append("%s: niet terug op de steiger" % Vloot.BOTEN[int(b["boot"])]["naam"])
	_check(fout.is_empty(), "de drie schouwen: aan boord, tot op de voorplecht en weer terug %s" % str(fout))

	var l: Dictionary = m.haven.liggers[0]
	var plek := site.to_local(float(l["x"]), float(l["z"]))
	_zet(12.0, plek.y)
	_loop(plek.x + 1.0, plek.y + 0.3)
	_check(absf(w.p.y - (l["group"] as Node3D).position.y + 0.10) < 0.06, "je staat op de vlonder, niet op het water (%.2f m)" % w.p.y)
	_check(m.water_sys != null and not w.swim and w.speed < 0.1, "en je blijft droog")

	# deinen
	(l["group"] as Node3D).position += Vector3(0.05, 0.08, 0.02)
	var y0 := w.p
	w.update(DT)
	_check((w.p - y0 - Vector3(0.05, 0.08, 0.02)).length() < 0.03, "je deint met de boot mee")
	m.haven.update(DT, 0.0)

	# mast
	var g: Node3D = l["group"]
	w.p = g.transform * Vector3(0.4, 0.38, 0.0)
	w.update(DT)
	var mast := g.transform * Vector3(0.895, 0.3, 0.0)
	var door := not w.vletten.mag(w.p, mast.x, mast.z, false)
	_check(door, "door de mast loop je niet")

	# Enter in de boot
	w.p = g.transform * Vector3(-1.0, -0.1, 0.3)
	w.update(DT)
	var s := w.instap()
	_check(int(s.get("k", -9)) == 0, "in de boot: Enter kiest deze vlet (%s)" % s.get("naam", "-"))
	m.tender.prompts.update(DT)
	_check(m.tender.prompts.current_text() == "Enter: Varen met de %s" % s.get("naam", "-"), "aanwijzing in de boot: '%s'" % m.tender.prompts.current_text())
	w.toggle_board()
	_check(not w.on_foot and m.haven.mijn == Vloot.BOTEN.map(func(q): return q["naam"]).find(s["naam"]), "Enter: aan het roer")
	w.toggle_board()
	_check(w.on_foot and w.on_pier(w.p.x, w.p.z), "uitstappen: je staat op de steiger, niet in de boot")

	# overboord
	var g2: Node3D = m.haven.liggers[3]["group"]
	w.p = g2.transform * Vector3(-0.8, 0.0, 0.6)
	w.air = false
	w.update(DT)
	w.jump()
	var zij := site.to_local(g2.position.x, g2.position.z)
	_loop(zij.x + 0.8, zij.y + 1.3, 3.0)
	for i in 60:
		w.update(DT)
	_check(w.swim, "over de rand gesprongen: zwemmen")

	# Stella Maris
	var sm: Node3D = m.world_builder.moored[0]
	var q3 := sm.transform * Vector3(-1.0, 0.0, 0.3)
	w.swim = false; w.air = false
	w.p = q3 + Vector3(0, 0.1, 0)
	for i in 10:
		w.update(DT)
	_check(not w.swim and not w.vletten.aan_boord.is_empty(), "ook op de blauwe vletten kun je staan")
	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)
