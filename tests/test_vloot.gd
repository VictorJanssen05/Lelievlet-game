extends SceneTree
## Headless test: in elke vlet aan onze steiger kun je stappen, losgooien en wegvaren (VlootHaven, Walker.instap).
## Run: godot --headless --path . --script res://tests/test_vloot.gd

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


func _enter() -> void:
	for neer: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_ENTER
		ev.physical_keycode = KEY_ENTER
		ev.pressed = neer
		Input.parse_input_event(ev)
		await _wait(2)


## Zet de zeiler midden op de steiger, recht achter ligplaats d.
func _naar(d: float, a := 12.0) -> void:
	var q := site.to_world(a, d)
	w.p = Vector3(q.x, Walker.PIER_DECK, q.y)
	w.swim = false
	w.air = false
	await _wait(2)


func _overlap() -> String:
	var caps: Array = m.haven.obstakels() + [MaasgroepSite.vlet_cap(m.phys.pos.x, m.phys.pos.z, m.phys.get_compass_heading(), m.phys.soort)]
	for i in caps.size():
		for j in i:
			var q := Geometry2D.get_closest_points_between_segments(caps[i]["a"], caps[i]["b"], caps[j]["a"], caps[j]["b"])
			if q[0].distance_to(q[1]) < 1.8:
				return "%d en %d" % [j, i]
	return ""


func _run() -> void:
	print("=== Elke vlet aan de steiger is instapbaar ===")
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(8)
	m = current_scene
	w = m.walker
	site = m.world_builder.site
	var haven: VlootHaven = m.haven
	var boxen: Array = site.berths.filter(func(b: Dictionary) -> bool: return b["kind"] in ["vlet", "schouw"])
	_check(boxen.size() == Vloot.BOTEN.size() and boxen.all(func(b: Dictionary) -> bool: return b.has("boot")), "alle %d vletten en schouwen aan onze steiger horen bij de vloot" % boxen.size())
	_check(_overlap() == "", "geen vlet door een andere %s" % _overlap())

	# de reservevlet uit de loods is naar buiten gehaald (LoodsMode.haal) en ligt nu in zijn eigen box
	var in_loods := haven.liggers.find_custom(func(l: Dictionary) -> bool: return VlootHaven.in_loods(l))
	_check(in_loods >= 0 and int(haven.liggers[in_loods]["i"]) == Vloot.IN_LOODS and haven.liggers.filter(VlootHaven.in_loods).size() == 1, "bij het begin staat alleen de reservevlet binnen")
	haven.wissel(in_loods, w.moor)
	w.start_on_jetty()
	await _wait(2)
	_check(haven.liggers.filter(VlootHaven.in_loods).is_empty() and _overlap() == "", "naar buiten gehaald, in een vrije box %s" % _overlap())

	var gehad := {}
	for b: Dictionary in boxen:
		var i := int(b["boot"])
		var naam: String = Vloot.BOTEN[i]["naam"]
		var wal: Vector2 = b.get("wal", Vector2(12.0, float(b["d"])))
		await _naar(wal.y, wal.x)
		var tekst: String = m.tender.prompts.current_text()
		await _enter()
		var l := site.to_local(m.phys.pos.x, m.phys.pos.z)
		var goed: bool = m.in_vlet() and haven.mijn == i and l.distance_to(Vector2(b["a"], b["d"])) < 0.6
		var stijl: Dictionary = m.player_boat["parts"]["stijl"]
		goed = goed and (stijl["bak"] as Color).is_equal_approx(Color.html(Vloot.BOTEN[i]["beslag"])) and str(stijl["nummer"]) == str(Vloot.BOTEN[i]["nummer"])
		_check(goed and tekst == "Enter: In de %s stappen" % naam, "%s: ingestapt ('%s')" % [naam, tekst])
		gehad[haven.mijn] = true
		_check(m.phys.soort == Vloot.soort(i) and m.player_boat["parts"]["soort"] == Vloot.soort(i), "%s: fysica en model van een %s" % [naam, Vloot.soort(i)])
		if i in [Vloot.KEUS, Vloot.KEUS + 2, 0, Vloot.KEUS + 3, Vloot.KEUS + 5]:
			await _wegvaren(naam, b)
		w.toggle_board()
		await _wait(2)
		_check(w.on_foot, "%s: weer uitgestapt" % naam)
	_check(gehad.size() == Vloot.BOTEN.size() and _overlap() == "", "in alle %d vletten gezeten, en ze liggen los van elkaar %s" % [gehad.size(), _overlap()])
	var soorten := {}
	for l: Dictionary in haven.liggers:
		soorten[int(l["i"])] = true
	_check(soorten.size() == haven.liggers.size() and not soorten.has(haven.mijn), "elke vlet ligt er precies één keer")


	# schade hoort bij de vlet, ook bij de reservevletten
	var sch: BootSchade = m.klus.schade
	await _naar(float(boxen[0]["d"]))
	w.toggle_board()
	await _wait(2)
	_check(sch.maak_schade(0.5, 1.0, 1.2, "geel") != null, "schram in %s" % Vloot.BOTEN[haven.mijn]["naam"])
	w.toggle_board()
	await _naar(float(boxen[1]["d"]))
	w.toggle_board()
	await _wait(2)
	_check(sch.plekken.is_empty(), "%s heeft die schram niet" % Vloot.BOTEN[haven.mijn]["naam"])
	w.toggle_board()

	# terug naar de steiger: nooit boven op een andere vlet
	for l: Dictionary in haven.liggers.duplicate():
		haven.wissel(haven.liggers.find(l), w.moor)
		w.start_on_jetty()
		if _overlap() != "":
			break
	_check(_overlap() == "", "terug naar de steiger met een andere vlet: eigen of vrije box")
	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)


## Losgooien en wrikken: de vlet komt vooruit uit zijn box. Daarna weer netjes terug.
## Windstil, roer recht en koershouden zodat de brede schouw niet blind tegen de boxpaal van de Orion drukt.
func _wegvaren(naam: String, b: Dictionary) -> void:
	w.losgooien()
	var ws: float = m.env.wind_speed
	m.env.wind_speed = 0.0
	m.phys.rudder = 0.0
	var h0: float = m.phys.get_compass_heading()
	var n: int = m.phys.impact_count
	for s in 60 * 6:
		var err := angle_difference(m.phys.get_compass_heading(), h0)
		var stuur := clampf(err * 3.0, -0.4, 0.4)
		m.phys.step({"rudder": stuur, "sheet": 1.0, "jib_sheet": 1.0, "main_hoist": 0.0, "jib_hoist": 0.0, "wrik": 1.0, "wrikstand": true, "board": 1.0}, m.env, m.lake, DT)
	m.env.wind_speed = ws
	var l := site.to_local(m.phys.pos.x, m.phys.pos.z)
	_check(w.moor == null and float(b["a"]) - l.x > 1.0 and m.phys.impact_count == n, "%s: los en %.1f m de box uit gewrikt, zonder botsing" % [naam, float(b["a"]) - l.x])
	var q := site.to_world(float(b["a"]), float(b["d"]))
	var r: Vector2 = -site.v
	m.phys.reset_state(q.x, q.y, atan2(r.x, -r.y))
	w.losgooien()
	await _wait(2)
	_check(w.moor != null, "%s: weer vastgemaakt" % naam)
