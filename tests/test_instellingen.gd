extends SceneTree
## Headless test voor toetsen, instellingen, Esc-menu, boordpaneel en de rustige HUD.
## Run: godot --headless --path . --script res://tests/test_instellingen.gd

const PROEF := "user://test_instellingen.cfg"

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


func _ev(code: int, neer := true, apparaat := -1) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code as Key
	e.physical_keycode = code as Key
	e.pressed = neer
	if apparaat >= 0:
		e.device = apparaat
	return e


func _tik(code: int) -> void:
	Input.parse_input_event(_ev(code))
	await _wait(2)
	Input.parse_input_event(_ev(code, false))
	await _wait(2)


func _knop(n: Node, t: String) -> Button:
	for b: Button in n.find_children("*", "Button", true, false):
		if b.text.begins_with(t) and b.is_visible_in_tree():
			return b
	return null


func _run() -> void:
	root.size = Vector2i(1280, 720)
	if FileAccess.file_exists(PROEF):
		DirAccess.remove_absolute(PROEF)
	Voorkeuren.bestand = PROEF
	Voorkeuren.herlaad()
	_toetsen()
	_bewaren()
	await _spel()
	DirAccess.remove_absolute(PROEF)
	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)


func _toetsen() -> void:
	print("-- toetsen")
	# Standaard mag geen enkele toets dubbel zijn op dezelfde plek
	var dubbel := []
	for a: String in Toetsen.ACTIES:
		for b: String in Toetsen.ACTIES:
			if a < b and Toetsen._botst(a, b) and Toetsen.standaard(a) == Toetsen.standaard(b):
				dubbel.append([a, b])
	_assert(dubbel.is_empty(), "geen dubbele standaardtoetsen %s" % [dubbel])
	Toetsen.waar = "zeilen"
	_assert(Toetsen.code(_ev(KEY_Z)) == KEY_Z and Toetsen.code(_ev(KEY_KP_ENTER)) == KEY_ENTER, "standaard: toets is zichzelf, Num Enter = Enter")
	_assert(Toetsen.code(_ev(KEY_LEFT)) == KEY_LEFT, "pijltje blijft pijltje voor losse tikken (stappen in het lab)")

	var anders := Toetsen.zet("zwaard", KEY_F)
	_assert(anders == ["fok_stand"] and Toetsen.toets("zwaard") == KEY_F and Toetsen.toets("fok_stand") == KEY_Z, "F was bezet: fok en zwaard ruilen")
	_assert(Toetsen.code(_ev(KEY_F)) == KEY_Z and Toetsen.code(_ev(KEY_Z)) == KEY_F, "het spel ziet de geruilde acties")
	_assert(Toetsen.code(_ev(KEY_Z, true, PadController.APPARAAT)) == KEY_Z, "de controller merkt niets van eigen toetsen")
	_assert(Toetsen.tekst("Haal het zwaard op (Z)") == "Haal het zwaard op (F)", "tips tonen de eigen toets")
	Toetsen.zet("zwaard", KEY_BACKSPACE)
	_assert(Toetsen.toets("fok_stand") == KEY_Z, "vrije toets: niets anders verandert")
	_assert(Toetsen.code(_ev(KEY_BACKSPACE)) == KEY_Z, "Backspace = zwaard")
	_assert(Toetsen.zet("zwaard", KEY_ESCAPE).is_empty() and Toetsen.toets("zwaard") == KEY_BACKSPACE, "Esc kun je niet weggeven")

	# A op land en in de boot mogen los van elkaar veranderen; een algemene toets botst met beide
	Toetsen.herstel()
	Toetsen.zet("loop_links", KEY_X)
	_assert(Toetsen.toets("roer_bb") == KEY_A and Toetsen.toets("pijlen") == KEY_X, "lopen en zeilen zitten elkaar niet in de weg")
	Toetsen.herstel()
	var d := Toetsen.zet("boordpaneel", KEY_W)
	_assert(d.has("groot_aan") and d.has("loop_voor") and d.has("rib_gas") and Toetsen.toets("groot_aan") == KEY_TAB, "algemene toets op W: alle drie de W-acties verhuizen naar Tab")
	for a: String in Toetsen.ACTIES:
		for b: String in Toetsen.ACTIES:
			if a < b and Toetsen._botst(a, b) and Toetsen.toets(a) == Toetsen.toets(b) and Toetsen.toets(a) != 0:
				_assert(false, "dubbel na ruilen: %s en %s" % [a, b])
	Toetsen.herstel()


func _bewaren() -> void:
	print("-- bewaren")
	Toetsen.zet("camera", KEY_KP_5)
	Voorkeuren.zet("vol_alles", 0.4)
	Voorkeuren.zet("hud", 2)
	Voorkeuren.herlaad()
	_assert(Toetsen.toets("camera") == KEY_KP_5 and is_equal_approx(Voorkeuren.wil("vol_alles"), 0.4) and Voorkeuren.wil("hud") == 2, "keuzes staan er na opnieuw starten nog")
	var f := FileAccess.open(PROEF, FileAccess.WRITE)
	f.store_string("[los]\nvol_alles=\"hard\"\nhud=99\nbestaat_niet=3\n[toetsen]\nzwaard=\"Z\"\nonzin=5\n")
	f.close()
	Voorkeuren.herlaad()
	_assert(Voorkeuren.wil("vol_alles") == 1.0 and Voorkeuren.wil("hud") == 1 and Toetsen.toets("zwaard") == KEY_Z, "kapot bestand: gewoon de standaard")
	Voorkeuren.zet("hud", 1)


## Echte muisklik midden op een element.
func _klik(c: Control) -> void:
	var p: Vector2 = root.get_screen_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5))
	for neer: bool in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = neer
		b.button_mask = MOUSE_BUTTON_MASK_LEFT if neer else 0 as MouseButtonMask
		b.position = p
		b.global_position = p
		Input.parse_input_event(b)
		await _wait(4)


func _spel() -> void:
	print("-- in het spel")
	var gs: Node = root.get_node("GameState")
	gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(10)
	var m: Node = current_scene
	_assert(m.hud._welkom != null, "eerste tocht: welkomstkaartje")
	m.walker._board()
	await _wait(5)
	_assert(m.hud._welkom == null and Voorkeuren.welkom_gezien(), "instappen haalt het kaartje weg, en het komt niet terug")
	_assert(m.hud._hud_panel.visible and not m.hud._schuiven[0].visible and not m.hud._lbl_heel.visible, "normaal: geen schuiven en geen helling in beeld")
	Voorkeuren.zet("hud", 2)
	Voorkeuren.zet("muis_sturen", true)
	_assert(m.hud._schuiven[1].visible and m.hud._lbl_heel.visible, "schuiven en alle meters aan te zetten")
	Voorkeuren.zet("muis_sturen", false)
	Voorkeuren.zet("hud", 0)
	_assert(not m.hud._lbl_wind.visible, "rustig: alleen snelheid en koers")
	Voorkeuren.zet("hud", 1)

	# eigen toets in het spel: zwaard op G
	Toetsen.zet("zwaard", KEY_G)
	var bord: float = m.input_state["board"]
	await _tik(KEY_G)
	_assert(m.input_state["board"] != bord and m.hud.meetpaneel == 0, "eigen toets G bedient het zwaard (en niet meer de grafieken)")
	await _wait(5)
	# afgemeerd liggen de zeilen gestreken (vloot in de haven), dus de HUD noemt die ook
	_assert(m.hud._lbl_stand.text.begins_with("zwaard omhoog"), "HUD zegt dat het zwaard omhoog staat")
	await _tik(KEY_Z)
	_assert(m.hud.meetpaneel == 2, "de grafieken zitten nu onder Z")
	Toetsen.herstel()
	await _tik(KEY_T)
	_assert(m.hud.meetpaneel == 1 and not m.hud._graphs_panel.visible, "meetgegevens in plaats van grafieken, op dezelfde plek")
	await _tik(KEY_T)

	# eigen toets om te sturen; A doet dan niets meer
	Toetsen.zet("roer_bb", KEY_COMMA)
	Input.parse_input_event(_ev(KEY_A))
	await _wait(20)
	var zonder: float = m.input_state["player"]
	Input.parse_input_event(_ev(KEY_A, false))
	Input.parse_input_event(_ev(KEY_COMMA))
	await _wait(20)
	_assert(absf(zonder) < 0.02 and float(m.input_state["player"]) < -0.1, "sturen met eigen toets, oude toets doet niets")
	Input.parse_input_event(_ev(KEY_COMMA, false))
	Toetsen.herstel()

	# boordpaneel: spel loopt door, pijltjes blijven voor de boot
	var t0: float = m.sim_t
	await _tik(KEY_TAB)
	_assert(m.paneel.is_open(), "Tab opent het boordpaneel")
	await _wait(20)
	_assert(m.sim_t > t0 and root.gui_get_focus_owner() == null, "het spel loopt door en het paneel pakt geen toetsen af")
	for tab in 3:
		m.paneel.toon(tab)
		await _wait(2)
	var w: int = m.wind_level
	m._set_wind(w + 1)
	_assert(m.wind_level == w + 1, "wind mag bij vrij zeilen")
	await _tik(KEY_TAB)
	_assert(not m.paneel.is_open(), "Tab sluit het weer")

	# na gebruik van de controller moet de muis het paneel nog steeds kunnen bedienen
	var pc: PadController = root.get_node("PadController")
	m.paneel.open(0)
	pc._zet_actief(0)
	await _wait(5)
	await _klik(_knop(m.paneel, "Boot en trim"))
	_assert(m.paneel._tab == Boordpaneel.Tab.BOOT and not Pad.actief, "na de controller: muisklik op een tabblad van het boordpaneel werkt")
	await _wait(2)
	_assert(root.gui_get_focus_owner() == null, "na de klik zijn de pijltjes weer voor de boot")
	await _klik(_knop(m.paneel, "Sluiten"))
	_assert(not m.paneel.is_open(), "muisklik op Sluiten werkt")

	# ontwikkelmodus: alle trim vast in beeld
	_assert(not m.ontwikkel.visible, "ontwikkelmodus staat standaard uit")
	Voorkeuren.zet("ontwikkel", true)
	await _wait(3)
	_assert(m.ontwikkel.visible and m.ontwikkel._trim.visible and m.hud._schuiven[0].visible and m.hud._schuiven[1].visible, "ontwikkelmodus: trimpaneel en schuiven in beeld")
	for s: String in ["crew_count", "crew_trim_x", "crew_hike_z", "piekeval", "outhaul", "jib_lead"]:
		var sl: HSlider = m.ontwikkel._trim.find_child(s, true, false)
		sl.value = sl.max_value
		_assert(is_equal_approx(float(m.input_state[s]), sl.max_value), "trimschuif %s werkt" % s)
	_assert(not m.input_state["auto_hike"], "zelf uitzitten zet vanzelf uitzitten uit")
	bord = m.input_state["board"]
	await _klik(_knop(m.ontwikkel, "Zwaard"))
	_assert(m.input_state["board"] != bord, "muisklik op de zwaardknop werkt")
	m._toggle_board()
	for t: String in ["Wind −", "Wind:", "Camera", "Fok", "Druk", "Stroom", "Pijlen", "Trim", "Hozen", "Grafiek", "Cijfers"]:
		_assert(_knop(m.ontwikkel, t) != null, "ontwikkelmodus heeft de knop %s" % t)
	await _klik(_knop(m.ontwikkel, "Pijlen"))
	_assert(m.explain.active, "knop Pijlen zet de pijlen aan")
	m.explain.toggle()
	await _tik(KEY_B)
	_assert(not m.ontwikkel._trim.visible and not m.paneel.is_open(), "B verbergt het trimpaneel")
	await _tik(KEY_TAB)
	_assert(m.paneel.is_open() and not m.ontwikkel.visible, "het boordpaneel gaat voor")
	await _tik(KEY_TAB)
	Voorkeuren.zet("ontwikkel", false)
	await _wait(3)
	_assert(not m.ontwikkel.visible and not m.hud._schuiven[0].visible, "ontwikkelmodus uit: alles weer weg")
	m.input_state["crew_count"] = 2
	m.input_state["auto_hike"] = true

	# R alleen na vasthouden
	# terugzetten = naar het vertrekpunt (LakeData.start_point); zet de boot eerst ver daarvandaan
	var st := Vector2(float(m.lake.start_point["x"]), float(m.lake.start_point["z"]))
	m.walker.moor = null      # anders trekken de landvasten hem terug naar de steiger
	m.phys.pos.x = st.x + 40.0
	m.phys.pos.z = st.y + 40.0
	var x: float = m.phys.pos.x
	await _tik(KEY_R)
	_assert(absf(m.phys.pos.x - x) < 5.0, "tikje op R doet niets")
	var bij_start := func() -> bool: return Vector2(m.phys.pos.x, m.phys.pos.z).distance_to(st) < 5.0
	Input.parse_input_event(_ev(KEY_R))
	for i in 400:
		await process_frame
		if bij_start.call():
			break
	Input.parse_input_event(_ev(KEY_R, false))
	_assert(bij_start.call(), "R vasthouden zet je terug")

	print("-- Esc-menu en instellingen")
	await _tik(KEY_ESCAPE)
	var pm := PauzeMenu.huidig(self)
	_assert(pm.is_open() and paused and current_scene == m, "Esc opent het menu, het spel staat stil")
	_knop(pm, "Instellingen").pressed.emit()
	await _wait(2)
	var inst := pm.instellingen
	_assert(inst.is_open() and not pm._kaart.is_visible_in_tree(), "instellingen in plaats van het menu")
	inst.toon(InstellingenUi.Tab.SCHERM)
	var turbo: Array = inst._lijst.get_children().filter(func(r: Node) -> bool: return r.get_meta("alleen_bij", "") == "ontwikkel")
	_assert(turbo.size() == 1 and not turbo[0].visible, "turbo voor de RIB staat niet in de lijst zonder ontwikkelmodus")
	Voorkeuren.zet("ontwikkel", true)
	inst._toon_afhankelijk()
	_assert(turbo[0].visible, "met de ontwikkelmodus aan wel")
	Voorkeuren.zet("ontwikkel", false)
	inst.toon(InstellingenUi.Tab.BESTURING)
	for tab in 4:
		inst.toon(tab)
		await _wait(2)
		_assert(inst._lijst.get_child_count() > 1, "tabblad %s heeft inhoud" % InstellingenUi.TABS[tab])
	inst.toon(InstellingenUi.Tab.BEELD)
	_knop(inst, "Alle beeldinstellingen").pressed.emit()
	await _wait(2)
	_assert(inst._lijst.get_child_count() > 30, "alle beeldinstellingen (%d regels)" % inst._lijst.get_child_count())
	inst.toon(InstellingenUi.Tab.BESTURING)
	inst._vraag_toets("zwaard")
	await _tik(KEY_F)
	_assert(Toetsen.toets("zwaard") == KEY_F and inst._toetsknoppen["fok_stand"].text == "Z", "klik + F: zwaard op F, de knop van de fok toont Z")
	inst._vraag_toets("camera")
	await _tik(KEY_ESCAPE)
	_assert(inst.is_open() and Toetsen.toets("camera") == KEY_C, "Esc tijdens het kiezen: laat maar")
	inst._herstel()
	_assert(Toetsen.toets("zwaard") == KEY_Z, "standaard terugzetten")
	await _tik(KEY_ESCAPE)
	_assert(not inst.is_open() and pm.is_open() and pm._kaart.is_visible_in_tree(), "Esc: terug naar het menu")
	await _tik(KEY_ESCAPE)
	_assert(not pm.is_open() and not paused and not Toetsen.blok, "nog een keer Esc: verder zeilen")

	print("-- parkoers")
	m.course_mode.start_course_by_id("T0-01")
	await _wait(3)
	w = m.wind_level
	m._set_wind(w + 1)
	_assert(m.wind_level == w and m.wind_op_slot() != "", "wind op slot tijdens een parkoers")
	await _tik(KEY_ESCAPE)
	_assert(pm.is_open() and m.course_mode.is_active() and _knop(pm, "Parkoers opnieuw") != null, "Esc in een parkoers opent het menu en stopt het parkoers niet")
	_knop(pm, "Parkoers stoppen").pressed.emit()
	await _wait(2)
	_assert(not m.course_mode.is_active() and not pm.is_open(), "parkoers stoppen via het menu")
